import 'package:flutter/foundation.dart';
import '../models/fleet_device.dart';
import '../models/user_profile.dart';
import 'firebase_sync_service.dart';
import 'self_hosted_sync_service.dart';

class FleetAuditLog {
  final DateTime timestamp;
  final String adminId;
  final String deviceId;
  final String action;
  final String justification;

  FleetAuditLog({
    required this.timestamp,
    required this.adminId,
    required this.deviceId,
    required this.action,
    required this.justification,
  });
}

class FleetManagementService extends ChangeNotifier {
  final List<FleetDevice> _devices = [];

  final List<FleetAuditLog> _auditLogs = [];
  final Set<String> _recordingDeviceIds = {};
  final Set<String> _recordingVideoDeviceIds = {};
  final Map<String, bool> _recordingVideoFrontLens = {};
  final Map<String, Map<String, dynamic>> _perDeviceSettings = {};

  T getDeviceSetting<T>(String deviceId, String key, T defaultValue) {
    final map = _perDeviceSettings[deviceId];
    if (map == null || !map.containsKey(key)) return defaultValue;
    return map[key] as T;
  }

  void remoteUpdateDeviceSetting({
    required String deviceId,
    required String key,
    required dynamic value,
    required String action,
    required String justification,
    String adminId = 'HQ-FleetAdmin',
  }) {
    _perDeviceSettings.putIfAbsent(deviceId, () => {});
    _perDeviceSettings[deviceId]![key] = value;
    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);
    _logAction(adminId: adminId, deviceId: deviceId, action: action, justification: justification);
    notifyListeners();
  }



  bool isDeviceRecording(String deviceId) => _recordingDeviceIds.contains(deviceId);
  bool isDeviceRecordingVideo(String deviceId) => _recordingVideoDeviceIds.contains(deviceId);
  bool isDeviceRecordingFrontVideo(String deviceId) => _recordingVideoFrontLens[deviceId] ?? false;

  // Operational Hours Control: 24/7/365 by default; Admin can optionally enforce 06:00-22:00
  final int _operatingStartHour = 6;
  final int _operatingEndHour = 22;
  bool _enforcePrivacyHours = false;

  List<FleetDevice> get devices => List.unmodifiable(_devices);
  List<FleetAuditLog> get auditLogs => List.unmodifiable(_auditLogs);
  bool get enforcePrivacyHours => _enforcePrivacyHours;

  bool get isWithinOperationalHours {
    if (!_enforcePrivacyHours) return true;
    final hour = DateTime.now().hour;
    return hour >= _operatingStartHour && hour < _operatingEndHour;
  }

  FleetManagementService() {
    _logAction(
      adminId: 'HQ-FleetAdmin',
      deviceId: 'FLEET-INIT',
      action: 'SYSTEM_BOOT',
      justification: 'Fleet Management System initialized with privacy controls active.',
    );
  }

  void _logAction({
    required String adminId,
    required String deviceId,
    required String action,
    required String justification,
  }) {
    _auditLogs.insert(
      0,
      FleetAuditLog(
        timestamp: DateTime.now(),
        adminId: adminId,
        deviceId: deviceId,
        action: action,
        justification: justification,
      ),
    );
    notifyListeners();
  }

  // Remote Action 1: Toggle Lost Mode (Turns on GPS, locks device, disables sensors)
  void toggleLostMode(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index == -1) return;

    final current = _devices[index];
    final newLostState = !current.isLostModeActive;

    _devices[index] = current.copyWith(
      isLostModeActive: newLostState,
      isGpsBroadcasting: true, // GPS automatically engaged upon lost mode
      cameraState: newLostState ? SensorState.disabledByAdmin : SensorState.idle,
      micState: newLostState ? SensorState.disabledByAdmin : SensorState.idle,
      lastHeartbeat: DateTime.now(),
    );

    final action = newLostState ? 'LOST_MODE_ACTIVATED' : 'LOST_MODE_DEACTIVATED';
    final justification = newLostState
        ? 'Device marked missing: Remote high-frequency GPS tracking enabled, acoustic locator siren triggered, sensors locked down.'
        : 'Device recovered: Standard operational policy restored.';

    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);

    _logAction(
      adminId: adminId,
      deviceId: deviceId,
      action: action,
      justification: justification,
    );

    notifyListeners();
  }

  void _dispatchRemoteCommand({
    required String deviceId,
    required String action,
    required String justification,
  }) {
    SelfHostedSyncService.instance.sendAdminDeviceCommand(
      deviceId: deviceId,
      action: action,
      justification: justification,
    );
    FirebaseSyncService.instance.syncAdminDeviceCommand(
      deviceId: deviceId,
      action: action,
      justification: justification,
    );
  }

  /// Ensure a FleetDevice entry exists for a provisioned Exit Node user so Admin
  /// can open its control panel and queue commands even before the node comes online.
  String ensureNodeEntry(UserProfile user) {
    final existingIdx = _devices.indexWhere(
      (d) => d.assignedObserver == user.name || d.id == 'NODE-${user.id}',
    );
    if (existingIdx != -1) {
      return _devices[existingIdx].id;
    }

    final devId = 'NODE-${user.id}';
    _devices.insert(
      0,
      FleetDevice(
        id: devId,
        deviceName: '${user.name} (${user.entity})',
        assignedObserver: user.name,
        stationId: user.stationId,
        stationName: user.entity,
        latitude: 0.0,
        longitude: 0.0,
        batteryLevel: 1.0,
        isOnline: false,
        isLostModeActive: false,
        cameraState: SensorState.idle,
        micState: SensorState.idle,
        isGpsBroadcasting: false,
        lastHeartbeat: user.lastSeen,
      ),
    );
    notifyListeners();
    return devId;
  }

  /// Upsert a node device from real-time WebSocket / Firestore telemetry
  void applyRemoteTelemetry(Map<String, dynamic> data) {
    final deviceId = data['device_id'] as String? ?? data['deviceId'] as String? ?? '';
    if (deviceId.isEmpty) return;

    final observerName = data['observer_name'] as String? ?? data['observerName'] as String? ?? 'Exit Node';
    final stationName = data['station_name'] as String? ?? data['stationName'] as String? ?? 'Field Node';
    if (observerName.toLowerCase() == 'admin' || stationName.toUpperCase() == 'HQ') return;
    final lat = (data['latitude'] as num?)?.toDouble() ?? 0.0;
    final lng = (data['longitude'] as num?)?.toDouble() ?? 0.0;
    final isMic = data['is_mic_active'] as bool? ?? data['isMicActive'] as bool? ?? false;
    final isCam = data['is_camera_active'] as bool? ?? data['isCameraActive'] as bool? ?? false;
    final isLost = data['is_lost_mode'] as bool? ?? data['isLostMode'] as bool? ?? false;
    final battery = (data['battery_level'] as num?)?.toDouble() ?? (data['batteryLevel'] as num?)?.toDouble() ?? 1.0;

    final idx = _devices.indexWhere((d) => d.id == deviceId);
    if (idx == -1) {
      // Upgrade any placeholder NODE-<id> entry for the same observer so no duplicate appears
      _devices.removeWhere((d) => d.id.startsWith('NODE-') && d.assignedObserver == observerName);
      _devices.insert(
        0,
        FleetDevice(
          id: deviceId,
          deviceName: 'Node $deviceId',
          assignedObserver: observerName,
          stationId: stationName,
          stationName: stationName,
          latitude: lat,
          longitude: lng,
          batteryLevel: battery,
          isOnline: true,
          isLostModeActive: isLost,
          cameraState: isCam ? SensorState.active : SensorState.idle,
          micState: isMic ? SensorState.active : SensorState.idle,
          isGpsBroadcasting: true,
          lastHeartbeat: DateTime.now(),
        ),
      );
    } else {
      final current = _devices[idx];
      _devices[idx] = current.copyWith(
        assignedObserver: observerName,
        stationName: stationName,
        latitude: lat,
        longitude: lng,
        batteryLevel: battery,
        isOnline: true,
        isLostModeActive: isLost,
        cameraState: current.cameraState == SensorState.disabledByAdmin
            ? SensorState.disabledByAdmin
            : (isCam ? SensorState.active : SensorState.idle),
        micState: current.micState == SensorState.disabledByAdmin
            ? SensorState.disabledByAdmin
            : (isMic ? SensorState.active : SensorState.idle),
        lastHeartbeat: DateTime.now(),
      );
    }
    notifyListeners();
  }

  // Remote Action 2: Remote Toggle Camera (Kill-switch / Re-enable)
  void remoteToggleCamera(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index == -1) return;

    final current = _devices[index];
    final newState = current.cameraState == SensorState.disabledByAdmin
        ? SensorState.idle
        : SensorState.disabledByAdmin;

    _devices[index] = current.copyWith(
      cameraState: newState,
      lastHeartbeat: DateTime.now(),
    );

    final action = newState == SensorState.disabledByAdmin ? 'REMOTE_CAMERA_LOCKOUT' : 'REMOTE_CAMERA_RESTORED';
    final justification = newState == SensorState.disabledByAdmin
        ? 'Admin enforced privacy/security lockout on camera sensor.'
        : 'Admin permitted camera hardware access.';

    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);

    _logAction(
      adminId: adminId,
      deviceId: deviceId,
      action: action,
      justification: justification,
    );

    notifyListeners();
  }

  // Remote Action 3: Remote Toggle Microphone (Kill-switch / Re-enable)
  void remoteToggleMic(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index == -1) return;

    final current = _devices[index];
    final newState = current.micState == SensorState.disabledByAdmin
        ? SensorState.idle
        : SensorState.disabledByAdmin;

    _devices[index] = current.copyWith(
      micState: newState,
      lastHeartbeat: DateTime.now(),
    );

    final micAction = newState == SensorState.disabledByAdmin ? 'REMOTE_MIC_LOCKOUT' : 'REMOTE_MIC_RESTORED';
    final micJust = newState == SensorState.disabledByAdmin
        ? 'Admin enforced privacy/security lockout on microphone sensor.'
        : 'Admin permitted microphone hardware access.';

    _dispatchRemoteCommand(deviceId: deviceId, action: micAction, justification: micJust);

    _logAction(
      adminId: adminId,
      deviceId: deviceId,
      action: micAction,
      justification: micJust,
    );

    notifyListeners();
  }

  // Remote Action 4: Toggle Remote GPS Broadcast
  void remoteToggleGps(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index == -1) return;

    final current = _devices[index];
    final newGpsState = !current.isGpsBroadcasting;

    _devices[index] = current.copyWith(
      isGpsBroadcasting: newGpsState,
      lastHeartbeat: DateTime.now(),
    );

    final gpsAction = newGpsState ? 'REMOTE_GPS_ACTIVATED' : 'REMOTE_GPS_SUSPENDED';
    final gpsJust = newGpsState
        ? 'Admin activated GPS tracking for asset recovery / station verification.'
        : 'Admin suspended GPS telemetry broadcast.';

    _dispatchRemoteCommand(deviceId: deviceId, action: gpsAction, justification: gpsJust);

    _logAction(
      adminId: adminId,
      deviceId: deviceId,
      action: gpsAction,
      justification: gpsJust,
    );

    notifyListeners();
  }

  // Remote Action 5: Remotely activate/deactivate node Microphone in real time (Hot-Mic)
  void remoteToggleHotMic(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index == -1) return;

    final current = _devices[index];
    final activating = current.micState != SensorState.active;

    _devices[index] = current.copyWith(
      micState: activating ? SensorState.active : SensorState.idle,
      lastHeartbeat: DateTime.now(),
    );

    final action = activating ? 'REMOTE_HOT_MIC_ON' : 'REMOTE_HOT_MIC_OFF';
    final justification = activating
        ? 'Admin remotely activated Exit Node microphone stream.'
        : 'Admin remotely stopped Exit Node microphone stream.';

    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);
    _logAction(adminId: adminId, deviceId: deviceId, action: action, justification: justification);
    notifyListeners();
  }



  // Remote Action 6: Remotely activate/deactivate node Camera in real time
  void remoteToggleLiveCamera(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index == -1) return;

    final current = _devices[index];
    final activating = current.cameraState != SensorState.active;

    _devices[index] = current.copyWith(
      cameraState: activating ? SensorState.active : SensorState.idle,
      lastHeartbeat: DateTime.now(),
    );

    final action = activating ? 'REMOTE_LIVE_CAM_ON' : 'REMOTE_LIVE_CAM_OFF';
    final justification = activating
        ? 'Admin remotely activated Exit Node camera uplink.'
        : 'Admin remotely stopped Exit Node camera uplink.';

    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);
    _logAction(adminId: adminId, deviceId: deviceId, action: action, justification: justification);
    notifyListeners();
  }



  // Remote Action 7: Remote Panic Wipe of compromised/lost node device
  void remoteWipeDevice(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    const action = 'REMOTE_WIPE';
    const justification = 'Admin issued remote zero-trace wipe command to compromised node.';
    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);
    _logAction(adminId: adminId, deviceId: deviceId, action: action, justification: justification);
    notifyListeners();
  }



  // Remote Action 8: Remote Lock Screen (App + Android OS DevicePolicyManager)
  void remoteLockDevice(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    const action = 'REMOTE_LOCK_DEVICE';
    const justification = 'Admin remotely locked node device screen and session.';
    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);
    _logAction(adminId: adminId, deviceId: deviceId, action: action, justification: justification);
    notifyListeners();
  }



  // Remote Action 9: Remote Flip Camera Lens (Front / Rear)
  void remoteSwitchCamera(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    const action = 'REMOTE_SWITCH_CAMERA';
    const justification = 'Admin remotely switched node camera lens (Front/Rear).';
    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);
    _logAction(adminId: adminId, deviceId: deviceId, action: action, justification: justification);
    notifyListeners();
  }



  // Remote Action 11: Remote Audio Recording through Node Microphone
  void remoteToggleAudioRecording(String deviceId, {String adminId = 'HQ-FleetAdmin'}) {
    final isCurrentlyRecording = _recordingDeviceIds.contains(deviceId);
    if (isCurrentlyRecording) {
      _recordingDeviceIds.remove(deviceId);
    } else {
      _recordingDeviceIds.add(deviceId);
    }

    final devIdx = _devices.indexWhere((d) => d.id == deviceId);
    if (devIdx != -1) {
      _devices[devIdx] = _devices[devIdx].copyWith(
        micState: isCurrentlyRecording ? SensorState.idle : SensorState.active,
        lastHeartbeat: DateTime.now(),
      );
    }

    final action = isCurrentlyRecording ? 'REMOTE_RECORD_AUDIO_STOP' : 'REMOTE_RECORD_AUDIO_START';
    final justification = isCurrentlyRecording
        ? 'Admin stopped remote node mic recording and requested encrypted upload.'
        : 'Admin started remote audio recording through Exit Node microphone.';

    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);
    _logAction(adminId: adminId, deviceId: deviceId, action: action, justification: justification);
    notifyListeners();
  }



  // Remote Action 12: Remote Video + Sound Recording (Front or Back Camera)
  void remoteToggleVideoRecording(
    String deviceId, {
    required bool useFrontCamera,
    String adminId = 'HQ-FleetAdmin',
  }) {
    final isCurrentlyRecording = _recordingVideoDeviceIds.contains(deviceId);
    if (isCurrentlyRecording) {
      _recordingVideoDeviceIds.remove(deviceId);
      _recordingVideoFrontLens.remove(deviceId);
    } else {
      _recordingVideoDeviceIds.add(deviceId);
      _recordingVideoFrontLens[deviceId] = useFrontCamera;
    }

    final devIdx = _devices.indexWhere((d) => d.id == deviceId);
    if (devIdx != -1) {
      _devices[devIdx] = _devices[devIdx].copyWith(
        cameraState: isCurrentlyRecording ? SensorState.idle : SensorState.active,
        micState: isCurrentlyRecording ? SensorState.idle : SensorState.active,
        lastHeartbeat: DateTime.now(),
      );
    }

    final action = isCurrentlyRecording
        ? 'REMOTE_RECORD_VIDEO_STOP'
        : (useFrontCamera ? 'REMOTE_RECORD_VIDEO_FRONT_START' : 'REMOTE_RECORD_VIDEO_BACK_START');
    final justification = isCurrentlyRecording
        ? 'Admin stopped remote node video+audio recording and requested upload.'
        : 'Admin started remote ${useFrontCamera ? "FRONT" : "BACK"} camera video+audio recording.';

    _dispatchRemoteCommand(deviceId: deviceId, action: action, justification: justification);
    _logAction(adminId: adminId, deviceId: deviceId, action: action, justification: justification);
    notifyListeners();
  }



  // Remote Action 10: Broadcast Priority Alert to all Exit Nodes
  Future<bool> sendBroadcastAlert({
    required String title,
    required String message,
    String adminId = 'HQ-FleetAdmin',
  }) async {
    final ok = await SelfHostedSyncService.instance.sendBroadcastAlert(
      title: title,
      message: message,
    );
    _logAction(
      adminId: adminId,
      deviceId: 'ALL_NODES',
      action: 'BROADCAST_ALERT',
      justification: '$title: $message',
    );
    notifyListeners();
    return ok;
  }

  // Simulation helper: simulate observer turning mic / camera on/off in the field
  void setSensorActivity(String deviceId, {SensorState? cameraState, SensorState? micState}) {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index == -1) return;

    final current = _devices[index];
    _devices[index] = current.copyWith(
      cameraState: cameraState ?? current.cameraState,
      micState: micState ?? current.micState,
      lastHeartbeat: DateTime.now(),
    );
    notifyListeners();
  }

  // Privacy Policy Configuration
  void togglePrivacyHoursEnforcement(bool enforce) {
    _enforcePrivacyHours = enforce;
    _logAction(
      adminId: 'HQ-SuperAdmin',
      deviceId: 'ALL_FLEET',
      action: 'PRIVACY_POLICY_UPDATED',
      justification: 'Operational monitoring hours boundary set to enforce=$enforce.',
    );
    notifyListeners();
  }
}
