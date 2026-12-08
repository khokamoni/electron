import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';
import 'self_hosted_sync_service.dart';

/// Manages real-time WebRTC audio & video streams via self-hosted LiveKit SFU.
/// Used for 1-on-1 Calls, Group Calls, and Admin Remote Mic/Camera monitoring.
class LiveKitMediaService extends ChangeNotifier {
  static final LiveKitMediaService instance = LiveKitMediaService._internal();
  LiveKitMediaService._internal();

  Room? _room;
  EventsListener<RoomEvent>? _listener;
  bool _isConnecting = false;
  bool _isConnected = false;
  String? _activeRoomName;

  Room? get room => _room;
  bool get isConnecting => _isConnecting;
  bool get isConnected => _isConnected;
  String? get activeRoomName => _activeRoomName;

  VideoTrack? get localVideoTrack {
    final pubs = _room?.localParticipant?.videoTrackPublications;
    if (pubs == null || pubs.isEmpty) return null;
    return pubs.first.track;
  }

  List<VideoTrack> get remoteVideoTracks {
    final tracks = <VideoTrack>[];
    final participants = _room?.remoteParticipants.values ?? const [];
    for (final p in participants) {
      for (final pub in p.videoTrackPublications) {
        if (pub.track != null && pub.subscribed) {
          tracks.add(pub.track!);
        }
      }
    }
    return tracks;
  }

  Future<bool> connectToRoom({
    required String roomName,
    bool canPublish = true,
    bool canSubscribe = true,
    bool enableAudio = true,
    bool enableVideo = false,
  }) async {
    if (_isConnecting) return false;
    if (_isConnected && _activeRoomName == roomName) {
      await setMicEnabled(enableAudio);
      await setCameraEnabled(enableVideo);
      return true;
    }

    await disconnect();
    _isConnecting = true;
    notifyListeners();

    try {
      final tokenData = await SelfHostedSyncService.instance.fetchLiveKitToken(
        roomName: roomName,
        canPublish: canPublish,
        canSubscribe: canSubscribe,
      );

      if (tokenData == null) {
        _isConnecting = false;
        notifyListeners();
        return false;
      }

      final override = SelfHostedSyncService.liveKitUrlOverride;
      final url = (override != null && override.isNotEmpty)
          ? override
          : (tokenData['url'] as String);
      final token = tokenData['token'] as String;

      final room = Room();
      _listener = room.createListener();
      _listener!
        ..on<TrackSubscribedEvent>((_) => notifyListeners())
        ..on<TrackUnsubscribedEvent>((_) => notifyListeners())
        ..on<LocalTrackPublishedEvent>((_) => notifyListeners())
        ..on<ParticipantConnectedEvent>((_) => notifyListeners())
        ..on<ParticipantDisconnectedEvent>((_) => notifyListeners())
        ..on<RoomDisconnectedEvent>((_) {
          _isConnected = false;
          _activeRoomName = null;
          notifyListeners();
        });

      await room.connect(
        url,
        token,
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultAudioPublishOptions: AudioPublishOptions(dtx: true),
        ),
      );

      _room = room;
      _activeRoomName = roomName;
      _isConnected = true;

      if (canPublish) {
        await room.localParticipant?.setMicrophoneEnabled(enableAudio);
        await room.localParticipant?.setCameraEnabled(enableVideo);
      }

      _isConnecting = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('[LiveKitMedia] Connect note: $e');
      _isConnecting = false;
      _isConnected = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> setMicEnabled(bool enabled) async {
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(enabled);
      notifyListeners();
    } catch (e) {
      debugPrint('[LiveKitMedia] Mic toggle note: $e');
    }
  }

  Future<void> setCameraEnabled(bool enabled) async {
    try {
      await _room?.localParticipant?.setCameraEnabled(enabled);
      notifyListeners();
    } catch (e) {
      debugPrint('[LiveKitMedia] Camera toggle note: $e');
    }
  }

  /// Exit Node: publish live mic/camera stream to `node_stream_<deviceId>`
  Future<void> syncNodeUplink({
    required String deviceId,
    required bool isMicActive,
    required bool isCameraActive,
  }) async {
    if (!isMicActive && !isCameraActive) {
      if (_activeRoomName == 'node_stream_$deviceId') {
        await disconnect();
      }
      return;
    }

    await connectToRoom(
      roomName: 'node_stream_$deviceId',
      canPublish: true,
      canSubscribe: false,
      enableAudio: isMicActive,
      enableVideo: isCameraActive,
    );
  }

  /// Admin: subscribe to live audio & video from `node_stream_<deviceId>`
  Future<bool> subscribeToNodeFeed(String deviceId) async {
    return connectToRoom(
      roomName: 'node_stream_$deviceId',
      canPublish: false,
      canSubscribe: true,
      enableAudio: false,
      enableVideo: false,
    );
  }

  Future<void> disconnect() async {
    try {
      _listener?.dispose();
      _listener = null;
      await _room?.disconnect();
      await _room?.dispose();
    } catch (e) {
      debugPrint('[LiveKitMedia] Disconnect note: $e');
    } finally {
      _room = null;
      _activeRoomName = null;
      _isConnected = false;
      notifyListeners();
    }
  }
}
