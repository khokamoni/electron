enum SensorState {
  active,
  idle,
  disabledByAdmin,
}

class FleetDevice {
  final String id;
  final String deviceName;
  final String assignedObserver;
  final String stationId;
  final String stationName;
  final double latitude;
  final double longitude;
  final double batteryLevel; // 0.0 to 1.0
  final bool isOnline;
  final bool isLostModeActive;
  final SensorState cameraState;
  final SensorState micState;
  final bool isGpsBroadcasting;
  final DateTime lastHeartbeat;
  final String hardwareModel;

  FleetDevice({
    required this.id,
    required this.deviceName,
    required this.assignedObserver,
    required this.stationId,
    required this.stationName,
    required this.latitude,
    required this.longitude,
    required this.batteryLevel,
    this.isOnline = true,
    this.isLostModeActive = false,
    this.cameraState = SensorState.idle,
    this.micState = SensorState.idle,
    this.isGpsBroadcasting = true,
    required this.lastHeartbeat,
    this.hardwareModel = 'Samsung Galaxy Tab Active / Enterprise Edition',
  });

  FleetDevice copyWith({
    String? id,
    String? deviceName,
    String? assignedObserver,
    String? stationId,
    String? stationName,
    double? latitude,
    double? longitude,
    double? batteryLevel,
    bool? isOnline,
    bool? isLostModeActive,
    SensorState? cameraState,
    SensorState? micState,
    bool? isGpsBroadcasting,
    DateTime? lastHeartbeat,
    String? hardwareModel,
  }) {
    return FleetDevice(
      id: id ?? this.id,
      deviceName: deviceName ?? this.deviceName,
      assignedObserver: assignedObserver ?? this.assignedObserver,
      stationId: stationId ?? this.stationId,
      stationName: stationName ?? this.stationName,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      isOnline: isOnline ?? this.isOnline,
      isLostModeActive: isLostModeActive ?? this.isLostModeActive,
      cameraState: cameraState ?? this.cameraState,
      micState: micState ?? this.micState,
      isGpsBroadcasting: isGpsBroadcasting ?? this.isGpsBroadcasting,
      lastHeartbeat: lastHeartbeat ?? this.lastHeartbeat,
      hardwareModel: hardwareModel ?? this.hardwareModel,
    );
  }
}
