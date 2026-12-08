enum FeedType {
  audioOnly,
  videoOnly,
  audioAndVideo,
}

enum FeedStatus {
  streaming,
  aidDispatched,
  standby,
}

class LiveDeviceFeed {
  final String deviceId;
  final String observerName;
  final String stationName;
  final double latitude;
  final double longitude;
  final FeedType feedType;
  final FeedStatus status;
  final double liveAudioLevel; // 0.0 – 1.0 for dynamic decibel visualization
  final bool isMicActive;
  final bool isCameraActive;
  final DateTime streamingSince;
  final String? dispatchNotes;

  LiveDeviceFeed({
    required this.deviceId,
    required this.observerName,
    required this.stationName,
    required this.latitude,
    required this.longitude,
    required this.feedType,
    this.status = FeedStatus.streaming,
    this.liveAudioLevel = 0.0,
    this.isMicActive = false,
    this.isCameraActive = false,
    required this.streamingSince,
    this.dispatchNotes,
  });

  LiveDeviceFeed copyWith({
    String? deviceId,
    String? observerName,
    String? stationName,
    double? latitude,
    double? longitude,
    FeedType? feedType,
    FeedStatus? status,
    double? liveAudioLevel,
    bool? isMicActive,
    bool? isCameraActive,
    DateTime? streamingSince,
    String? dispatchNotes,
  }) {
    return LiveDeviceFeed(
      deviceId: deviceId ?? this.deviceId,
      observerName: observerName ?? this.observerName,
      stationName: stationName ?? this.stationName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      feedType: feedType ?? this.feedType,
      status: status ?? this.status,
      liveAudioLevel: liveAudioLevel ?? this.liveAudioLevel,
      isMicActive: isMicActive ?? this.isMicActive,
      isCameraActive: isCameraActive ?? this.isCameraActive,
      streamingSince: streamingSince ?? this.streamingSince,
      dispatchNotes: dispatchNotes ?? this.dispatchNotes,
    );
  }
}
