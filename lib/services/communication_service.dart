import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/user_profile.dart';
import '../models/chat_message.dart';
import '../models/chat_room.dart';
import '../models/call_session.dart';
import '../models/incident_report.dart';
import 'mock_data_service.dart';
import 'firebase_sync_service.dart';
import 'self_hosted_sync_service.dart';
import 'livekit_media_service.dart';

class IncomingCallInvite {
  final String callId;
  final String roomName;
  final CallType callType;
  final String title;
  final bool isGroup;
  final String callerId;
  final String callerName;
  final String callerEntity;

  IncomingCallInvite({
    required this.callId,
    required this.roomName,
    required this.callType,
    required this.title,
    required this.isGroup,
    required this.callerId,
    required this.callerName,
    required this.callerEntity,
  });
}

class CommunicationService extends ChangeNotifier {
  final Uuid _uuid = const Uuid();
  List<ChatRoom> _rooms = [];
  List<IncidentReport> _incidents = [];
  final List<CallSession> _callHistory = [];
  CallSession? _activeCall;
  IncomingCallInvite? _incomingCall;
  String? _activeCallRoomName;
  List<String> _activeCallTargets = const [];
  Timer? _shredderTimer;
  Timer? _callDurationTimer;
  UserProfile _activeUser = MockDataService.currentUser;

  // Tracks room ids that already have a live Self-Hosted WebSocket listener so
  // re-subscribing (e.g. after an auth/session change) never duplicates them.
  final Set<String> _roomsWithWsListeners = {};
  // Firebase room snapshot subscriptions, tracked so they can be cancelled and
  // re-established when the active user or room list changes.
  final Set<StreamSubscription> _firebaseRoomSubs = {};

  void setActiveUser(UserProfile? user) {
    if (user != null) {
      _activeUser = user;
      // Re-establish real-time listeners bound to the new active user id.
      _restartSelfHostedRoomListeners();
      _restartFirebaseRoomListeners();
    }
  }

  UserProfile get activeUser => _activeUser;

  CommunicationService() {
    _initializeData();
    _startMessageShredder();
    _startFirebaseRoomListeners();
  }

  /// (Re)connects Self-Hosted WebSocket listeners for every known room, exactly
  /// once per room, bound to the current active user.
  void _restartSelfHostedRoomListeners() {
    for (final roomId in _roomsWithWsListeners.toList()) {
      SelfHostedSyncService.instance.disconnectRoom(roomId);
    }
    _roomsWithWsListeners.clear();
    for (final room in _rooms) {
      _connectRoomWs(room);
    }
  }

  void _connectRoomWs(ChatRoom room) {
    if (_roomsWithWsListeners.contains(room.id)) return;
    SelfHostedSyncService.instance.connectRoomWebSocket(
      roomId: room.id,
      currentUserId: _activeUser.id,
      onRemoteMessage: (remoteMsg) {
        final idx = _rooms.indexWhere((r) => r.id == room.id);
        if (idx == -1) return;
        if (_rooms[idx].messages.any((m) => m.id == remoteMsg.id)) return;

        final updated = List<ChatMessage>.from(_rooms[idx].messages)..add(remoteMsg);
        _rooms[idx] = _rooms[idx].copyWith(
          messages: updated,
          updatedAt: remoteMsg.timestamp,
        );
        notifyListeners();
      },
    );
    _roomsWithWsListeners.add(room.id);
  }

  /// (Re)subscribes to Firebase room message streams for every known room.
  void _restartFirebaseRoomListeners() {
    for (final sub in _firebaseRoomSubs) {
      sub.cancel();
    }
    _firebaseRoomSubs.clear();
    for (final room in _rooms) {
      final sub = FirebaseSyncService.instance.subscribeToRoomMessages(
        roomId: room.id,
        currentUserId: _activeUser.id,
        onNewRemoteMessage: (remoteMsg) {
          final idx = _rooms.indexWhere((r) => r.id == room.id);
          if (idx == -1) return;

          // Check if message already exists
          if (_rooms[idx].messages.any((m) => m.id == remoteMsg.id)) return;

          final updated = List<ChatMessage>.from(_rooms[idx].messages)..add(remoteMsg);
          _rooms[idx] = _rooms[idx].copyWith(
            messages: updated,
            updatedAt: remoteMsg.timestamp,
          );
          notifyListeners();
        },
      );
      if (sub != null) {
        _firebaseRoomSubs.add(sub);
      }
    }
  }

  void _initializeData() {
    _rooms = [
      ChatRoom(
        id: 'room_hq_command',
        name: '🛡️ HQ Command Broadcast',
        type: RoomType.group,
        description: 'Official encrypted command & emergency broadcast channel.',
        participants: [_activeUser],
        unreadCount: 0,
        disappearingMessagesTtl: 3600,
        updatedAt: DateTime.now(),
        messages: const [],
      ),
    ];
    _incidents = [];
    notifyListeners();
  }

  /// Subscribe to real-time incoming messages across internet from Firebase,
  /// tracked so subscriptions can be cancelled on dispose or user change.
  void _startFirebaseRoomListeners() => _restartFirebaseRoomListeners();

  List<ChatRoom> get rooms => List.unmodifiable(_rooms);
  List<IncidentReport> get incidents => List.unmodifiable(_incidents);
  List<CallSession> get callHistory => List.unmodifiable(_callHistory);
  CallSession? get activeCall => _activeCall;
  IncomingCallInvite? get incomingCall => _incomingCall;
  bool get isInCall => _activeCall != null && _activeCall!.state != CallState.ended;

  ChatRoom? getRoomById(String id) {
    try {
      return _rooms.firstWhere((r) => r.id == id);
    } catch (_) {
      return null;
    }
  }

  // Auto-expiring / Disappearing messages shredder
  void _startMessageShredder() {
    _shredderTimer?.cancel();
    _shredderTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      bool changed = false;
      final now = DateTime.now();

      for (int i = 0; i < _rooms.length; i++) {
        final room = _rooms[i];
        final remaining = room.messages.where((m) {
          if (m.expiresAt != null && now.isAfter(m.expiresAt!)) {
            changed = true;
            return false; // SHRED MESSAGE
          }
          return true;
        }).toList();

        if (remaining.length != room.messages.length) {
          _rooms[i] = room.copyWith(messages: remaining);
        }
      }

      if (changed) {
        notifyListeners();
      }
    });
  }

  // Send Text Message — returns true if message was synced to at least one backend
  Future<bool> sendTextMessage({
    required String roomId,
    required String text,
    int? ttlSeconds,
  }) async {
    final roomIndex = _rooms.indexWhere((r) => r.id == roomId);
    if (roomIndex == -1) return false;

    final room = _rooms[roomIndex];
    final effectiveTtl = ttlSeconds ?? (room.disappearingMessagesTtl > 0 ? room.disappearingMessagesTtl : null);
    final now = DateTime.now();

    final msg = ChatMessage(
      id: _uuid.v4(),
      senderId: _activeUser.id,
      senderName: _activeUser.name,
      type: MessageType.text,
      content: text,
      timestamp: now,
      status: MessageStatus.sent,
      isMe: true,
      ttlSeconds: effectiveTtl,
      expiresAt: effectiveTtl != null ? now.add(Duration(seconds: effectiveTtl)) : null,
    );

    final updatedMessages = List<ChatMessage>.from(room.messages)..add(msg);
    _rooms[roomIndex] = room.copyWith(
      messages: updatedMessages,
      updatedAt: now,
    );
    notifyListeners();

    // Broadcast across internet to Firebase & Self-Hosted FastAPI backend
    bool firebaseOk = false;
    bool selfHostedOk = false;

    try {
      await FirebaseSyncService.instance.syncSendMessage(roomId: roomId, message: msg);
      firebaseOk = true;
    } catch (e) {
      debugPrint('[Communication] Firebase sync failed: $e');
    }

    try {
      selfHostedOk = await SelfHostedSyncService.instance.sendMessage(roomId: roomId, message: msg);
    } catch (e) {
      debugPrint('[Communication] Self-hosted sync failed: $e');
    }

    final synced = firebaseOk || selfHostedOk;

    if (synced) {
      final idx = _rooms.indexWhere((r) => r.id == roomId);
      if (idx != -1) {
        final msgs = _rooms[idx].messages.map((m) {
          if (m.id == msg.id) {
            return m.copyWith(status: MessageStatus.delivered);
          }
          return m;
        }).toList();
        _rooms[idx] = _rooms[idx].copyWith(messages: msgs);
        notifyListeners();
      }
    }

    return synced;
  }

  // Send Voice Message
  void sendVoiceMessage({
    required String roomId,
    required int durationSeconds,
    required List<double> waveform,
    int? ttlSeconds,
  }) {
    final roomIndex = _rooms.indexWhere((r) => r.id == roomId);
    if (roomIndex == -1) return;

    final room = _rooms[roomIndex];
    final effectiveTtl = ttlSeconds ?? (room.disappearingMessagesTtl > 0 ? room.disappearingMessagesTtl : null);
    final now = DateTime.now();

    final msg = ChatMessage(
      id: _uuid.v4(),
      senderId: _activeUser.id,
      senderName: _activeUser.name,
      type: MessageType.voice,
      content: 'Encrypted voice memo (${durationSeconds}s)',
      timestamp: now,
      status: MessageStatus.delivered,
      isMe: true,
      voiceDurationSeconds: durationSeconds,
      waveformAmplitudes: waveform,
      ttlSeconds: effectiveTtl,
      expiresAt: effectiveTtl != null ? now.add(Duration(seconds: effectiveTtl)) : null,
    );

    final updatedMessages = List<ChatMessage>.from(room.messages)..add(msg);
    _rooms[roomIndex] = room.copyWith(
      messages: updatedMessages,
      updatedAt: now,
    );
    notifyListeners();

    // Broadcast across internet to Firebase & Self-Hosted FastAPI backend
    FirebaseSyncService.instance.syncSendMessage(roomId: roomId, message: msg);
    SelfHostedSyncService.instance.sendMessage(roomId: roomId, message: msg);
  }

  // Send Photo / Video Evidence with SHA-256 Tamper Hash & Watermark
  void sendPhotoEvidence({
    required String roomId,
    required String caption,
    required String tamperSha256,
    required String watermarkMeta,
    int? ttlSeconds,
  }) {
    final roomIndex = _rooms.indexWhere((r) => r.id == roomId);
    if (roomIndex == -1) return;

    final room = _rooms[roomIndex];
    final effectiveTtl = ttlSeconds ?? (room.disappearingMessagesTtl > 0 ? room.disappearingMessagesTtl : null);
    final now = DateTime.now();

    final msg = ChatMessage(
      id: _uuid.v4(),
      senderId: _activeUser.id,
      senderName: _activeUser.name,
      type: MessageType.image,
      content: caption.isNotEmpty ? caption : 'Verified Polling Station Photo Evidence',
      timestamp: now,
      status: MessageStatus.delivered,
      isMe: true,
      tamperSha256: tamperSha256,
      watermarkMeta: watermarkMeta,
      ttlSeconds: effectiveTtl,
      expiresAt: effectiveTtl != null ? now.add(Duration(seconds: effectiveTtl)) : null,
    );

    final updatedMessages = List<ChatMessage>.from(room.messages)..add(msg);
    _rooms[roomIndex] = room.copyWith(
      messages: updatedMessages,
      updatedAt: now,
    );
    notifyListeners();

    // Broadcast across internet to Firebase & Self-Hosted FastAPI backend
    FirebaseSyncService.instance.syncSendMessage(roomId: roomId, message: msg);
    SelfHostedSyncService.instance.sendMessage(roomId: roomId, message: msg);
  }

  // Share Live Location Beacon
  void shareLocationBeacon({
    required String roomId,
    required double latitude,
    required double longitude,
    required String label,
  }) {
    final roomIndex = _rooms.indexWhere((r) => r.id == roomId);
    if (roomIndex == -1) return;

    final room = _rooms[roomIndex];
    final now = DateTime.now();

    final msg = ChatMessage(
      id: _uuid.v4(),
      senderId: _activeUser.id,
      senderName: _activeUser.name,
      type: MessageType.location,
      content: 'Live Location Pin: $label',
      timestamp: now,
      status: MessageStatus.delivered,
      isMe: true,
      latitude: latitude,
      longitude: longitude,
      locationLabel: label,
    );

    final updatedMessages = List<ChatMessage>.from(room.messages)..add(msg);
    _rooms[roomIndex] = room.copyWith(
      messages: updatedMessages,
      updatedAt: now,
    );
    notifyListeners();

    // Broadcast across internet to Firebase & Self-Hosted FastAPI backend
    FirebaseSyncService.instance.syncSendMessage(roomId: roomId, message: msg);
    SelfHostedSyncService.instance.sendMessage(roomId: roomId, message: msg);
  }

  // Broadcast Emergency SOS Alert to all operational groups
  void broadcastEmergencySos({
    required double lat,
    required double lng,
    required String currentStation,
    required String reason,
  }) {
    final now = DateTime.now();
    final sosContent = '🚨 EMERGENCY SOS BROADCAST: Observer in distress at $currentStation! Coord: ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}. Reason: $reason';

    for (int i = 0; i < _rooms.length; i++) {
      final room = _rooms[i];
      final alertMsg = ChatMessage(
        id: _uuid.v4(),
        senderId: _activeUser.id,
        senderName: _activeUser.name,
        type: MessageType.incidentAlert,
        content: sosContent,
        timestamp: now,
        isMe: true,
        status: MessageStatus.delivered,
        latitude: lat,
        longitude: lng,
        locationLabel: currentStation,
      );

      _rooms[i] = room.copyWith(
        messages: List<ChatMessage>.from(room.messages)..add(alertMsg),
        updatedAt: now,
      );
    }

    // Also record as Critical Incident
    final incident = IncidentReport(
      id: 'SOS-${now.millisecondsSinceEpoch.toString().substring(7)}',
      title: 'EMERGENCY SOS: $currentStation',
      category: IncidentCategory.voterIntimidation,
      severity: IncidentSeverity.critical,
      description: reason,
      pollingStation: currentStation,
      latitude: lat,
      longitude: lng,
      reporterId: _activeUser.id,
      reporterName: _activeUser.name,
      timestamp: now,
      tamperSha256: 'SOS_VERIFIED_SIGNATURE_${now.millisecondsSinceEpoch}',
      hasPhotoEvidence: false,
      isDispatched: true,
    );
    _incidents.insert(0, incident);
    FirebaseSyncService.instance.syncIncidentReport(incident);
    SelfHostedSyncService.instance.syncIncidentReport(incident);
    notifyListeners();
  }

  // Submit Incident Report
  void addIncidentReport(IncidentReport incident) {
    _incidents.insert(0, incident);
    FirebaseSyncService.instance.syncIncidentReport(incident);
    SelfHostedSyncService.instance.syncIncidentReport(incident);
    notifyListeners();
  }

  // Update Disappearing Messages timer for a specific room
  void updateRoomDisappearingTimer(String roomId, int ttlSeconds) {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index != -1) {
      _rooms[index] = _rooms[index].copyWith(disappearingMessagesTtl: ttlSeconds);
      notifyListeners();
    }
  }

  // Mark all messages as read
  void markRoomAsRead(String roomId) {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index != -1) {
      _rooms[index] = _rooms[index].copyWith(unreadCount: 0);
      notifyListeners();
    }
  }

  /// Open or create a 1:1 Direct Chat room with a registered node/user.
  ChatRoom startDirectChat(UserProfile peer) {
    final ids = [_activeUser.id, peer.id]..sort();
    final roomId = 'dm_${ids[0]}_${ids[1]}';
    final existingIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (existingIdx != -1) {
      return _rooms[existingIdx];
    }

    final room = ChatRoom(
      id: roomId,
      name: '${peer.name} (${peer.entity})',
      type: RoomType.direct,
      description: 'Encrypted 1:1 direct channel with ${peer.name}.',
      participants: [_activeUser, peer],
      unreadCount: 0,
      disappearingMessagesTtl: 300,
      updatedAt: DateTime.now(),
      messages: const [],
    );
    _rooms.insert(0, room);
    _connectRoomWs(room);
    SelfHostedSyncService.instance.createRoom(
      id: room.id,
      name: room.name,
      roomType: 'direct',
      description: room.description,
      disappearingTtl: room.disappearingMessagesTtl,
      participantIds: [_activeUser.id, peer.id],
    );
    notifyListeners();
    return room;
  }

  /// Create a new encrypted Group Chat with selected nodes/users.
  ChatRoom createGroupChat({
    required String name,
    required List<UserProfile> members,
  }) {
    final roomId = 'grp_${_uuid.v4().substring(0, 8)}';
    final room = ChatRoom(
      id: roomId,
      name: name.trim(),
      type: RoomType.group,
      description: 'Encrypted group with ${members.length + 1} participants.',
      participants: [_activeUser, ...members],
      unreadCount: 0,
      disappearingMessagesTtl: 300,
      updatedAt: DateTime.now(),
      messages: const [],
    );
    _rooms.insert(0, room);
    _connectRoomWs(room);
    SelfHostedSyncService.instance.createRoom(
      id: room.id,
      name: room.name,
      roomType: 'group',
      description: room.description,
      disappearingTtl: room.disappearingMessagesTtl,
      participantIds: [_activeUser.id, ...members.map((m) => m.id)],
    );
    notifyListeners();
    return room;
  }

  /// Sync rooms and message history from the self-hosted backend.
  Future<void> syncRoomsFromServer(List<UserProfile> knownUsers) async {
    final remoteRooms = await SelfHostedSyncService.instance.fetchRooms();
    for (final raw in remoteRooms) {
      final id = raw['id'] as String? ?? '';
      if (id.isEmpty) continue;
      final name = raw['name'] as String? ?? id;
      final roomTypeStr = raw['room_type'] as String? ?? 'group';
      final type = roomTypeStr == 'direct' ? RoomType.direct : RoomType.group;
      final desc = raw['description'] as String? ?? '';
      final ttl = raw['disappearing_ttl'] as int? ?? 300;
      final memberIds = (raw['participant_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const <String>[];
      final updatedAt = DateTime.tryParse(raw['updated_at'] as String? ?? '') ?? DateTime.now();

      final participants = <UserProfile>[_activeUser];
      for (final uid in memberIds) {
        if (uid == _activeUser.id) continue;
        final match = knownUsers.where((u) => u.id == uid).firstOrNull;
        if (match != null) participants.add(match);
      }

      // Display peer's name for 1:1 chats when viewed by the other participant
      var displayName = name;
      if (type == RoomType.direct && participants.length > 1) {
        final peer = participants.firstWhere((p) => p.id != _activeUser.id, orElse: () => participants.first);
        displayName = '${peer.name} (${peer.entity})';
      }

      final history = await SelfHostedSyncService.instance.fetchRoomMessages(
        roomId: id,
        currentUserId: _activeUser.id,
      );

      final idx = _rooms.indexWhere((r) => r.id == id);
      if (idx == -1) {
        final room = ChatRoom(
          id: id,
          name: displayName,
          type: type,
          description: desc,
          participants: participants,
          unreadCount: 0,
          disappearingMessagesTtl: ttl,
          updatedAt: updatedAt,
          messages: history,
        );
        _rooms.add(room);
        _connectRoomWs(room);
      } else {
        final existing = _rooms[idx];
        final merged = List<ChatMessage>.from(existing.messages);
        for (final msg in history) {
          if (!merged.any((m) => m.id == msg.id)) {
            merged.add(msg);
          }
        }
        merged.sort((a, b) => a.timestamp.compareTo(b.timestamp));
        _rooms[idx] = existing.copyWith(
          name: displayName,
          participants: participants.length > 1 ? participants : existing.participants,
          messages: merged,
          updatedAt: updatedAt,
        );
        _connectRoomWs(_rooms[idx]);
      }
    }
    _rooms.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    notifyListeners();
  }

  void _connectRoomWs(ChatRoom room) {
    SelfHostedSyncService.instance.connectRoomWebSocket(
      roomId: room.id,
      currentUserId: _activeUser.id,
      onRemoteMessage: (remoteMsg) {
        final idx = _rooms.indexWhere((r) => r.id == room.id);
        if (idx == -1) return;
        if (_rooms[idx].messages.any((m) => m.id == remoteMsg.id)) return;
        final updated = List<ChatMessage>.from(_rooms[idx].messages)..add(remoteMsg);
        _rooms[idx] = _rooms[idx].copyWith(
          messages: updated,
          updatedAt: remoteMsg.timestamp,
        );
        notifyListeners();
      },
    );
  }

  // ===================== CALLING LOGIC (1-on-1 & Group) =====================

  // Start 1-on-1 Call (Voice or Video)
  void startOneOnOneCall({
    required UserProfile recipient,
    required CallType type,
  }) {
    _activeCall = CallSession(
      id: _uuid.v4(),
      title: recipient.name,
      type: type,
      isGroup: false,
      state: CallState.dialing,
      startTime: DateTime.now(),
      participants: [
        CallParticipant(profile: recipient, isVideoEnabled: type == CallType.video),
      ],
      encryptionSasCode: '8491 2048 5591',
      isLocalVideoEnabled: type == CallType.video,
    );
    _callHistory.insert(0, _activeCall!);
    notifyListeners();

    final ids = [_activeUser.id, recipient.id]..sort();
    final lkRoom = 'dm_${ids[0]}_${ids[1]}';
    _activeCallRoomName = lkRoom;
    _activeCallTargets = [recipient.id];

    SelfHostedSyncService.instance.sendCallSignal(
      callId: _activeCall!.id,
      event: 'INCOMING_CALL',
      roomName: lkRoom,
      callType: type == CallType.video ? 'video' : 'voice',
      title: '${_activeUser.name} (${_activeUser.entity})',
      isGroup: false,
      targetUserIds: [recipient.id],
    );

    LiveKitMediaService.instance.connectToRoom(
      roomName: lkRoom,
      enableAudio: true,
      enableVideo: type == CallType.video,
    );

    // NOTE: Call stays in dialing state until remote accepts via CALL_ACCEPTED signal.
    // No auto-connect timer — real WebRTC call flow requires explicit acceptance.
  }

  // Start Multi-Party Group Call (Voice or Video conference)
  void startGroupCall({
    required ChatRoom room,
    required CallType type,
  }) {
    final participants = room.participants
        .where((p) => p.id != _activeUser.id)
        .map((p) => CallParticipant(
              profile: p,
              isVideoEnabled: type == CallType.video,
              isSpeaking: false,
            ))
        .toList();

    _activeCall = CallSession(
      id: _uuid.v4(),
      title: '${room.name} (${participants.length + 1} Encrypted)',
      type: type,
      isGroup: true,
      state: CallState.connected,
      startTime: DateTime.now(),
      participants: participants,
      encryptionSasCode: '6102 7748 9912',
      isLocalVideoEnabled: type == CallType.video,
    );
    _callHistory.insert(0, _activeCall!);
    _startCallTimer();
    notifyListeners();

    final lkRoom = 'room_${room.id}';
    final targets = room.participants.where((p) => p.id != _activeUser.id).map((p) => p.id).toList();
    _activeCallRoomName = lkRoom;
    _activeCallTargets = targets;

    SelfHostedSyncService.instance.sendCallSignal(
      callId: _activeCall!.id,
      event: 'INCOMING_CALL',
      roomName: lkRoom,
      callType: type == CallType.video ? 'video' : 'voice',
      title: room.name,
      isGroup: true,
      targetUserIds: targets,
    );

    LiveKitMediaService.instance.connectToRoom(
      roomName: lkRoom,
      enableAudio: true,
      enableVideo: type == CallType.video,
    );
  }

  /// Handle real-time call signaling events arriving over WebSocket.
  void handleCallSignal(Map<String, dynamic> data) {
    final event = data['event'] as String? ?? '';
    final callerId = data['caller_id'] as String? ?? '';
    final callId = data['call_id'] as String? ?? '';
    if (callerId == _activeUser.id) return;

    final targets = (data['target_user_ids'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    if (targets.isNotEmpty && !targets.contains(_activeUser.id)) return;

    if (event == 'INCOMING_CALL') {
      final typeStr = data['call_type'] as String? ?? 'voice';
      _incomingCall = IncomingCallInvite(
        callId: callId,
        roomName: data['room_name'] as String? ?? '',
        callType: typeStr == 'video' ? CallType.video : CallType.voice,
        title: data['title'] as String? ?? 'Encrypted Call',
        isGroup: data['is_group'] as bool? ?? false,
        callerId: callerId,
        callerName: data['caller_name'] as String? ?? 'Observer',
        callerEntity: data['caller_entity'] as String? ?? 'Field',
      );
      notifyListeners();
    } else if (event == 'CALL_ENDED' || event == 'CALL_DECLINED') {
      if (_incomingCall?.callId == callId) {
        _incomingCall = null;
        notifyListeners();
      }
      if (_activeCall?.id == callId && !(_activeCall?.isGroup ?? true)) {
        endCall();
      }
    } else if (event == 'CALL_ACCEPTED') {
      // Remote side accepted our call — transition to connected
      if (_activeCall?.id == callId && !(_activeCall?.isGroup ?? true)) {
        _activeCall = _activeCall!.copyWith(state: CallState.connected);
        _startCallTimer();
        notifyListeners();
      }
    }
  }

  Future<void> acceptIncomingCall() async {
    final invite = _incomingCall;
    if (invite == null) return;
    _incomingCall = null;
    _activeCallRoomName = invite.roomName;
    _activeCallTargets = [invite.callerId];

    final callerProfile = UserProfile(
      id: invite.callerId,
      name: invite.callerName,
      role: invite.callerEntity,
      entity: invite.callerEntity,
      stationId: invite.callerEntity,
      avatarInitials: invite.callerName.isNotEmpty ? invite.callerName[0].toUpperCase() : 'O',
      safetyNumber: 'VERIFIED',
      isOnline: true,
      lastSeen: DateTime.now(),
    );

    _activeCall = CallSession(
      id: invite.callId,
      title: invite.title,
      type: invite.callType,
      isGroup: invite.isGroup,
      state: CallState.connected,
      startTime: DateTime.now(),
      participants: [
        CallParticipant(
          profile: callerProfile,
          isVideoEnabled: invite.callType == CallType.video,
          isSpeaking: true,
        ),
      ],
      encryptionSasCode: '8491 2048 5591',
      isLocalVideoEnabled: invite.callType == CallType.video,
    );
    _callHistory.insert(0, _activeCall!);
    _startCallTimer();
    notifyListeners();

    await SelfHostedSyncService.instance.sendCallSignal(
      callId: invite.callId,
      event: 'CALL_ACCEPTED',
      roomName: invite.roomName,
      callType: invite.callType == CallType.video ? 'video' : 'voice',
      title: invite.title,
      isGroup: invite.isGroup,
      targetUserIds: [invite.callerId],
    );

    await LiveKitMediaService.instance.connectToRoom(
      roomName: invite.roomName,
      enableAudio: true,
      enableVideo: invite.callType == CallType.video,
    );
  }

  void declineIncomingCall() {
    final invite = _incomingCall;
    if (invite == null) return;
    _incomingCall = null;
    notifyListeners();
    SelfHostedSyncService.instance.sendCallSignal(
      callId: invite.callId,
      event: 'CALL_DECLINED',
      roomName: invite.roomName,
      callType: invite.callType == CallType.video ? 'video' : 'voice',
      title: invite.title,
      isGroup: invite.isGroup,
      targetUserIds: [invite.callerId],
    );
  }

  void _startCallTimer() {
    _callDurationTimer?.cancel();
    _callDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_activeCall != null && _activeCall!.state == CallState.connected) {
        final activeSpeakerIds = LiveKitMediaService.instance.room?.activeSpeakers
                .map((p) => p.identity)
                .toSet() ??
            const <String>{};
        final updatedParticipants = _activeCall!.participants.map((p) {
          final speaking = activeSpeakerIds.contains(p.profile.id);
          return p.copyWith(
            isSpeaking: speaking,
            audioLevel: speaking ? 0.8 : 0.0,
          );
        }).toList();

        _activeCall = _activeCall!.copyWith(
          durationSeconds: _activeCall!.durationSeconds + 1,
          participants: updatedParticipants,
        );
        notifyListeners();
      }
    });
  }

  void toggleCallMic() {
    if (_activeCall == null) return;
    _activeCall = _activeCall!.copyWith(isLocalMicMuted: !_activeCall!.isLocalMicMuted);
    LiveKitMediaService.instance.setMicEnabled(!_activeCall!.isLocalMicMuted);
    notifyListeners();
  }

  void toggleCallVideo() {
    if (_activeCall == null) return;
    _activeCall = _activeCall!.copyWith(isLocalVideoEnabled: !_activeCall!.isLocalVideoEnabled);
    LiveKitMediaService.instance.setCameraEnabled(_activeCall!.isLocalVideoEnabled);
    notifyListeners();
  }

  void toggleCallCameraFacing() {
    if (_activeCall == null) return;
    _activeCall = _activeCall!.copyWith(isFrontCamera: !_activeCall!.isFrontCamera);
    notifyListeners();
  }

  void toggleCallSpeaker() {
    if (_activeCall == null) return;
    _activeCall = _activeCall!.copyWith(isSpeakerOn: !_activeCall!.isSpeakerOn);
    notifyListeners();
  }

  void endCall() {
    _callDurationTimer?.cancel();
    LiveKitMediaService.instance.disconnect();
    if (_activeCall != null) {
      if (_activeCallRoomName != null) {
        SelfHostedSyncService.instance.sendCallSignal(
          callId: _activeCall!.id,
          event: 'CALL_ENDED',
          roomName: _activeCallRoomName!,
          callType: _activeCall!.type == CallType.video ? 'video' : 'voice',
          title: _activeCall!.title,
          isGroup: _activeCall!.isGroup,
          targetUserIds: _activeCallTargets,
        );
      }
      _activeCallRoomName = null;
      _activeCallTargets = const [];
      _activeCall = _activeCall!.copyWith(state: CallState.ended);
      notifyListeners();
    }
    Future.delayed(const Duration(milliseconds: 400), () {
      _activeCall = null;
      notifyListeners();
    });
  }

  // Panic Wipe: Zeroize all communications completely
  void wipeAllData() {
    _rooms.clear();
    _incidents.clear();
    _activeCall = null;
    _callDurationTimer?.cancel();
    notifyListeners();
  }

  // Restore defaults after wipe (for testing and demo purposes)
  void restoreDefaults() {
    _initializeData();
  }

  @override
  void dispose() {
    _shredderTimer?.cancel();
    _callDurationTimer?.cancel();
    for (final sub in _firebaseRoomSubs) {
      sub.cancel();
    }
    _firebaseRoomSubs.clear();
    for (final roomId in _roomsWithWsListeners.toList()) {
      SelfHostedSyncService.instance.disconnectRoom(roomId);
    }
    _roomsWithWsListeners.clear();
    super.dispose();
  }
}
