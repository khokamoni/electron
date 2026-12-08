import 'package:flutter/foundation.dart';
import '../models/live_device_feed.dart';

/// Passive Safety & Hot-Mic Live Dispatch Service
/// Automatically routes audio and video feeds to HQ Admin Dashboard
/// whenever device sensors (mic/camera) are active during working hours.
/// ZERO MANUAL SOS TRIGGER REQUIRED.
class EmergencyDispatchService extends ChangeNotifier {
  final Map<String, LiveDeviceFeed> _activeFeeds = {};

  List<LiveDeviceFeed> get activeFeeds => _activeFeeds.values.toList();
  bool get hasActiveFeeds => _activeFeeds.isNotEmpty;
  int get activeFeedCount => _activeFeeds.length;

  /// Automatically called whenever a device's sensor state changes.
  /// If mic or camera is active during working hours, it streams immediately.
  /// If both turn off or outside working hours, streaming stops.
  void autoRouteSensorFeed({
    required String deviceId,
    required String observerName,
    required String stationName,
    required double latitude,
    required double longitude,
    required bool isMicActive,
    required bool isCameraActive,
    bool isWithinWorkingHours = true,
  }) {
    if (!isWithinWorkingHours || (!isMicActive && !isCameraActive)) {
      if (_activeFeeds.containsKey(deviceId)) {
        _activeFeeds.remove(deviceId);
        notifyListeners();
      }
      return;
    }

    FeedType type;
    if (isMicActive && isCameraActive) {
      type = FeedType.audioAndVideo;
    } else if (isCameraActive) {
      type = FeedType.videoOnly;
    } else {
      type = FeedType.audioOnly;
    }

    final existing = _activeFeeds[deviceId];
    _activeFeeds[deviceId] = LiveDeviceFeed(
      deviceId: deviceId,
      observerName: observerName,
      stationName: stationName,
      latitude: latitude,
      longitude: longitude,
      feedType: type,
      status: existing?.status ?? FeedStatus.streaming,
      liveAudioLevel: existing?.liveAudioLevel ?? (isMicActive ? 0.5 : 0.0),
      isMicActive: isMicActive,
      isCameraActive: isCameraActive,
      streamingSince: existing?.streamingSince ?? DateTime.now(),
      dispatchNotes: existing?.dispatchNotes,
    );

    notifyListeners();
  }

  /// Manually dispatch rapid response medical / security team to specific observer coordinates
  void dispatchAid(String deviceId, String notes) {
    if (!_activeFeeds.containsKey(deviceId)) return;

    final feed = _activeFeeds[deviceId]!;
    _activeFeeds[deviceId] = feed.copyWith(
      status: FeedStatus.aidDispatched,
      dispatchNotes: notes,
    );
    notifyListeners();
  }

  /// Admin closes an individual feed monitor
  void closeFeed(String deviceId) {
    if (_activeFeeds.containsKey(deviceId)) {
      _activeFeeds.remove(deviceId);
      notifyListeners();
    }
  }

}
