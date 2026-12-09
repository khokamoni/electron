import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/fleet_device.dart';
import '../services/fleet_management_service.dart';
import '../services/emergency_dispatch_service.dart';
import '../services/self_hosted_sync_service.dart';
import '../widgets/emergency_distress_feed_dialog.dart';
import '../widgets/live_satellite_map.dart';
import '../widgets/node_recordings_dialog.dart';
import '../widgets/offline_banner.dart';
import '../theme/app_theme.dart';

class FleetDashboardScreen extends StatefulWidget {
  final String? initialDeviceId;

  const FleetDashboardScreen({super.key, this.initialDeviceId});

  @override
  State<FleetDashboardScreen> createState() => _FleetDashboardScreenState();
}

class _FleetDashboardScreenState extends State<FleetDashboardScreen> {
  String? _selectedDeviceId;

  @override
  void initState() {
    super.initState();
    _selectedDeviceId = widget.initialDeviceId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshFleetFromServer());
  }

  Future<void> _refreshFleetFromServer() async {
    final list = await SelfHostedSyncService.instance.fetchFleetTelemetry();
    if (!mounted) return;
    final fleet = context.read<FleetManagementService>();
    final dispatch = context.read<EmergencyDispatchService>();
    for (final data in list) {
      fleet.applyRemoteTelemetry(data);
      dispatch.autoRouteSensorFeed(
        deviceId: data['device_id'] as String? ?? '',
        observerName: data['observer_name'] as String? ?? 'Exit Node',
        stationName: data['station_name'] as String? ?? 'Field Node',
        latitude: (data['latitude'] as num?)?.toDouble() ?? 0.0,
        longitude: (data['longitude'] as num?)?.toDouble() ?? 0.0,
        isMicActive: data['is_mic_active'] as bool? ?? false,
        isCameraActive: data['is_camera_active'] as bool? ?? false,
        isWithinWorkingHours: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fleet = context.watch<FleetManagementService>();
    final dispatch = context.watch<EmergencyDispatchService>();
    final devices = fleet.devices;
    final FleetDevice? selectedDevice = devices.isEmpty
        ? null
        : (_selectedDeviceId != null
            ? devices.firstWhere((d) => d.id == _selectedDeviceId, orElse: () => devices.first)
            : devices.first);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('FLEET GPS & SENSOR COMMAND'),
        actions: [
          // Admin-controlled 24/7/365 vs Operational Hours Toggle
          GestureDetector(
            onTap: () {
              fleet.togglePrivacyHoursEnforcement(!fleet.enforcePrivacyHours);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    fleet.enforcePrivacyHours
                        ? 'Working hours restriction enabled (06:00–22:00).'
                        : '24/7/365 unrestricted monitoring active.',
                  ),
                  backgroundColor: AppTheme.primary,
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: fleet.isWithinOperationalHours
                    ? AppTheme.primary.withValues(alpha: 0.15)
                    : AppTheme.warning.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: fleet.isWithinOperationalHours ? AppTheme.primaryLight : AppTheme.warning,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    fleet.isWithinOperationalHours ? Icons.verified : Icons.lock_clock,
                    size: 13,
                    color: fleet.isWithinOperationalHours ? AppTheme.primaryLight : AppTheme.warning,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    !fleet.enforcePrivacyHours
                        ? '24/7/365 ACTIVE'
                        : (fleet.isWithinOperationalHours ? 'HOURS: AUTHORIZED' : 'OFF-DUTY: RESTRICTED'),
                    style: TextStyle(
                      color: fleet.isWithinOperationalHours ? AppTheme.primaryLight : AppTheme.warning,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Live Feeds Icon Button
          Stack(
            alignment: Alignment.topRight,
            children: [
              IconButton(
                icon: const Icon(Icons.stream, color: AppTheme.danger),
                tooltip: 'Live Sensor Feeds',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => const EmergencyDistressFeedDialog(),
                  );
                },
              ),
              if (dispatch.hasActiveFeeds)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppTheme.danger,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${dispatch.activeFeedCount}',
                      style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.history, color: AppTheme.accentCyan),
            tooltip: 'View Admin Audit Logs',
            onPressed: () => _showAuditLogSheet(context, fleet),
          ),
        ],
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          // Passive Always-On Sensor Feeds Bar
          GestureDetector(
            onTap: () {
              showDialog(
                context: context,
                builder: (_) => const EmergencyDistressFeedDialog(),
              );
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: dispatch.hasActiveFeeds ? AppTheme.danger : const Color(0xFF16202A),
                border: Border(
                  bottom: BorderSide(
                    color: dispatch.hasActiveFeeds ? AppTheme.danger : AppTheme.surfaceBorder,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    dispatch.hasActiveFeeds ? Icons.sensors : Icons.sensors_off,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dispatch.hasActiveFeeds
                              ? '🚨 LIVE OBSERVER HOT-MIC / VIDEO (${dispatch.activeFeedCount} STREAMING)'
                              : 'PASSIVE HOT-MIC MONITORING IDLE (0 Active Uplinks)',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                        ),
                        Text(
                          dispatch.hasActiveFeeds
                              ? 'Auto-streaming mic audio / camera to admin during duty hours (Zero-SOS trigger).'
                              : 'Audio & camera auto-route here immediately if observer activates sensors.',
                          style: const TextStyle(color: Colors.white70, fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white30),
                    ),
                    child: Text(
                      dispatch.hasActiveFeeds ? 'VIEW FEEDS (${dispatch.activeFeedCount})' : 'OPEN CONSOLE',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Tactical Map Viewport
          Expanded(
            flex: 4,
            child: Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF070B10),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.surfaceBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  // Interactive Satellite / Street Map
                  Positioned.fill(
                    child: LiveSatelliteMap(
                      devices: devices,
                      selectedDeviceId: selectedDevice?.id,
                      onSelectDevice: (dev) => setState(() => _selectedDeviceId = dev.id),
                    ),
                  ),

                  // Polling Stations & Districts Legend
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppTheme.surfaceBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('HQ FLEET GPS COMMAND', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                          Text(
                            'GPS MAP: ${devices.length} Node(s) Monitored | ${fleet.isWithinOperationalHours ? "Passive Live Feed Active" : "Standby"}',
                            style: const TextStyle(color: AppTheme.accentCyan, fontSize: 9),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Device Selector Tabs
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: devices.length,
              itemBuilder: (context, index) {
                final d = devices[index];
                final isSelected = d.id == selectedDevice?.id;
                final isStreaming = d.cameraState == SensorState.active || d.micState == SensorState.active;

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedDeviceId = d.id;
                    });
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 8, bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? AppTheme.accentCyan.withValues(alpha: 0.2) : AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: d.isLostModeActive
                            ? AppTheme.danger
                            : (isStreaming
                                ? AppTheme.warning
                                : (isSelected ? AppTheme.accentCyan : AppTheme.surfaceBorder)),
                        width: isSelected || d.isLostModeActive || isStreaming ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (d.isLostModeActive) ...[
                          const Icon(Icons.warning, color: AppTheme.danger, size: 14),
                          const SizedBox(width: 4),
                        ] else if (isStreaming) ...[
                          const Icon(Icons.sensors, color: AppTheme.warning, size: 14),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          d.deviceName.split(' ')[0] + (d.deviceName.split(' ').length > 1 ? ' ${d.deviceName.split(' ')[1]}' : ''),
                          style: TextStyle(
                            color: isSelected ? Colors.white : AppTheme.textSecondary,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Selected Device Control Deck (Scrollable to prevent overflow on any screen height)
          Expanded(
            flex: 6,
            child: SingleChildScrollView(
              child: selectedDevice == null
                  ? Container(
                      margin: const EdgeInsets.all(16),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.surfaceBorder),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.sensors_off, color: AppTheme.textMuted, size: 36),
                          SizedBox(height: 10),
                          Text(
                            'NO EXIT NODES ONLINE YET',
                            style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Sign in with an Exit Node PIN on a node device to see live GPS, battery, and remote sensor controls here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
                          ),
                        ],
                      ),
                    )
                  : _buildDeviceControlDeck(selectedDevice, fleet, dispatch),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceControlDeck(
    FleetDevice dev,
    FleetManagementService fleet,
    EmergencyDispatchService dispatch,
  ) {
    final isStreamingNow = dev.cameraState == SensorState.active || dev.micState == SensorState.active;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: dev.isLostModeActive
              ? AppTheme.danger
              : (isStreamingNow ? AppTheme.warning : AppTheme.surfaceBorder),
          width: dev.isLostModeActive || isStreamingNow ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Device Header Info
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            dev.deviceName,
                            style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (dev.isLostModeActive) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppTheme.danger,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text('LOST MODE', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold)),
                          ),
                        ] else if (isStreamingNow) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppTheme.warning.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text('STREAMING TO HQ', style: TextStyle(color: AppTheme.warning, fontSize: 8, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      'Observer: ${dev.assignedObserver} • ${dev.stationName}',
                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      Icon(Icons.battery_charging_full, size: 14, color: dev.batteryLevel > 0.3 ? AppTheme.primaryLight : AppTheme.danger),
                      const SizedBox(width: 2),
                      Text('${(dev.batteryLevel * 100).toInt()}%', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                    ],
                  ),
                  Text(
                    'GPS: ${dev.latitude.toStringAsFixed(4)}, ${dev.longitude.toStringAsFixed(4)}',
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 9, fontFamily: 'monospace'),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Real-time Sensor Status Row
          Row(
            children: [
              Expanded(
                child: _sensorStatusPill(
                  label: 'Camera Sensor',
                  icon: Icons.camera_alt,
                  state: dev.cameraState,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _sensorStatusPill(
                  label: 'Microphone Sensor',
                  icon: Icons.mic,
                  state: dev.micState,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _sensorStatusPill(
                  label: 'GPS Telemetry',
                  icon: Icons.location_on,
                  state: dev.isGpsBroadcasting ? SensorState.active : SensorState.disabledByAdmin,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Admin Remote Action Buttons
          Row(
            children: [
              // Lost Mode Action
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: dev.isLostModeActive ? AppTheme.primary : AppTheme.danger,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                  icon: Icon(dev.isLostModeActive ? Icons.check_circle : Icons.person_search, size: 15),
                  label: Text(
                    dev.isLostModeActive ? 'MARK RECOVERED' : 'ENGAGE LOST MODE',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    fleet.toggleLostMode(dev.id);
                  },
                ),
              ),
              const SizedBox(width: 6),

              // Remote Toggle Camera
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    side: BorderSide(
                      color: dev.cameraState == SensorState.disabledByAdmin ? AppTheme.accentCyan : AppTheme.danger,
                    ),
                  ),
                  icon: Icon(
                    dev.cameraState == SensorState.disabledByAdmin ? Icons.videocam : Icons.videocam_off,
                    size: 13,
                    color: dev.cameraState == SensorState.disabledByAdmin ? AppTheme.accentCyan : AppTheme.danger,
                  ),
                  label: Text(
                    dev.cameraState == SensorState.disabledByAdmin ? 'Enable Cam' : 'Kill Cam',
                    style: TextStyle(
                      fontSize: 9,
                      color: dev.cameraState == SensorState.disabledByAdmin ? AppTheme.accentCyan : AppTheme.danger,
                    ),
                  ),
                  onPressed: () {
                    fleet.remoteToggleCamera(dev.id);
                  },
                ),
              ),
              const SizedBox(width: 6),

              // Remote Toggle Mic
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    side: BorderSide(
                      color: dev.micState == SensorState.disabledByAdmin ? AppTheme.primaryLight : AppTheme.danger,
                    ),
                  ),
                  icon: Icon(
                    dev.micState == SensorState.disabledByAdmin ? Icons.mic : Icons.mic_off,
                    size: 13,
                    color: dev.micState == SensorState.disabledByAdmin ? AppTheme.primaryLight : AppTheme.danger,
                  ),
                  label: Text(
                    dev.micState == SensorState.disabledByAdmin ? 'Enable Mic' : 'Kill Mic',
                    style: TextStyle(
                      fontSize: 9,
                      color: dev.micState == SensorState.disabledByAdmin ? AppTheme.primaryLight : AppTheme.danger,
                    ),
                  ),
                  onPressed: () {
                    fleet.remoteToggleMic(dev.id);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Live Remote Access Controls: Hot-Mic, Live Camera, Remote Wipe (Anywhere & Anytime)
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: dev.micState == SensorState.active ? AppTheme.warning : AppTheme.primary,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                  icon: Icon(
                    dev.micState == SensorState.active ? Icons.hearing_disabled : Icons.hearing,
                    size: 13,
                  ),
                  label: Text(
                    dev.micState == SensorState.active ? 'Stop Hot-Mic' : 'Remote Mic',
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    fleet.remoteToggleHotMic(dev.id);
                    dispatch.autoRouteSensorFeed(
                      deviceId: dev.id,
                      observerName: dev.assignedObserver,
                      stationName: dev.stationName,
                      latitude: dev.latitude,
                      longitude: dev.longitude,
                      isMicActive: dev.micState != SensorState.active,
                      isCameraActive: dev.cameraState == SensorState.active,
                      isWithinWorkingHours: true,
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: dev.cameraState == SensorState.active ? AppTheme.warning : AppTheme.accentCyan,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                  icon: Icon(
                    dev.cameraState == SensorState.active ? Icons.videocam_off : Icons.visibility,
                    size: 13,
                  ),
                  label: Text(
                    dev.cameraState == SensorState.active ? 'Stop Cam' : 'Remote Cam',
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    fleet.remoteToggleLiveCamera(dev.id);
                    dispatch.autoRouteSensorFeed(
                      deviceId: dev.id,
                      observerName: dev.assignedObserver,
                      stationName: dev.stationName,
                      latitude: dev.latitude,
                      longitude: dev.longitude,
                      isMicActive: dev.micState == SensorState.active,
                      isCameraActive: dev.cameraState != SensorState.active,
                      isWithinWorkingHours: true,
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    side: const BorderSide(color: AppTheme.danger),
                  ),
                  icon: const Icon(Icons.delete_forever, size: 13, color: AppTheme.danger),
                  label: const Text(
                    'Remote Wipe',
                    style: TextStyle(fontSize: 9, color: AppTheme.danger, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    fleet.remoteWipeDevice(dev.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Remote wipe command dispatched to ${dev.id}'),
                        backgroundColor: AppTheme.danger,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // OS-Level Screen Lock & Remote Camera Lens Flip
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    side: const BorderSide(color: AppTheme.warning),
                  ),
                  icon: const Icon(Icons.screen_lock_portrait, size: 13, color: AppTheme.warning),
                  label: const Text(
                    'Lock Node OS',
                    style: TextStyle(fontSize: 9, color: AppTheme.warning, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    fleet.remoteLockDevice(dev.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('OS screen lock sent to ${dev.id}'), backgroundColor: AppTheme.warning),
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    side: const BorderSide(color: AppTheme.accentCyan),
                  ),
                  icon: const Icon(Icons.cameraswitch, size: 13, color: AppTheme.accentCyan),
                  label: const Text(
                    'Flip Node Lens',
                    style: TextStyle(fontSize: 9, color: AppTheme.accentCyan, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    fleet.remoteSwitchCamera(dev.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Camera lens switch sent to ${dev.id}'), backgroundColor: AppTheme.accentCyan),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Remote Microphone Recording & Recorded Clips Viewer
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: fleet.isDeviceRecording(dev.id) ? AppTheme.danger : AppTheme.surfaceElevated,
                    side: BorderSide(color: fleet.isDeviceRecording(dev.id) ? AppTheme.danger : AppTheme.primaryLight),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                  icon: Icon(
                    fleet.isDeviceRecording(dev.id) ? Icons.stop_circle : Icons.fiber_manual_record,
                    size: 13,
                    color: fleet.isDeviceRecording(dev.id) ? Colors.white : AppTheme.danger,
                  ),
                  label: Text(
                    fleet.isDeviceRecording(dev.id) ? 'Stop & Upload Rec' : 'Record Node Mic',
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  onPressed: () {
                    final wasRecording = fleet.isDeviceRecording(dev.id);
                    fleet.remoteToggleAudioRecording(dev.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(wasRecording
                            ? 'Stopped recording on ${dev.id}; uploading audio clip...'
                            : 'Remote mic recording started on ${dev.id}'),
                        backgroundColor: wasRecording ? AppTheme.primary : AppTheme.danger,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    side: const BorderSide(color: AppTheme.primaryLight),
                  ),
                  icon: const Icon(Icons.library_music_outlined, size: 13, color: AppTheme.primaryLight),
                  label: const Text(
                    'Node Recordings',
                    style: TextStyle(fontSize: 9, color: AppTheme.primaryLight, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () => _showNodeRecordingsDialog(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Remote Video + Sound Recording (Front & Back Camera)
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: (fleet.isDeviceRecordingVideo(dev.id) && fleet.isDeviceRecordingFrontVideo(dev.id))
                        ? AppTheme.danger
                        : AppTheme.surfaceElevated,
                    side: BorderSide(
                      color: (fleet.isDeviceRecordingVideo(dev.id) && fleet.isDeviceRecordingFrontVideo(dev.id))
                          ? AppTheme.danger
                          : AppTheme.accentCyan,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                  icon: Icon(
                    (fleet.isDeviceRecordingVideo(dev.id) && fleet.isDeviceRecordingFrontVideo(dev.id))
                        ? Icons.stop_circle
                        : Icons.video_camera_front,
                    size: 13,
                    color: Colors.white,
                  ),
                  label: Text(
                    (fleet.isDeviceRecordingVideo(dev.id) && fleet.isDeviceRecordingFrontVideo(dev.id))
                        ? 'Stop Front Video'
                        : 'Rec Front Video',
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  onPressed: () {
                    final stopping = fleet.isDeviceRecordingVideo(dev.id);
                    fleet.remoteToggleVideoRecording(dev.id, useFrontCamera: true);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(stopping
                            ? 'Stopped video recording on ${dev.id}; uploading .mp4...'
                            : 'Recording FRONT camera + sound on ${dev.id}'),
                        backgroundColor: stopping ? AppTheme.primary : AppTheme.danger,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: (fleet.isDeviceRecordingVideo(dev.id) && !fleet.isDeviceRecordingFrontVideo(dev.id))
                        ? AppTheme.danger
                        : AppTheme.surfaceElevated,
                    side: BorderSide(
                      color: (fleet.isDeviceRecordingVideo(dev.id) && !fleet.isDeviceRecordingFrontVideo(dev.id))
                          ? AppTheme.danger
                          : AppTheme.accentCyan,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                  ),
                  icon: Icon(
                    (fleet.isDeviceRecordingVideo(dev.id) && !fleet.isDeviceRecordingFrontVideo(dev.id))
                        ? Icons.stop_circle
                        : Icons.video_camera_back,
                    size: 13,
                    color: Colors.white,
                  ),
                  label: Text(
                    (fleet.isDeviceRecordingVideo(dev.id) && !fleet.isDeviceRecordingFrontVideo(dev.id))
                        ? 'Stop Back Video'
                        : 'Rec Back Video',
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  onPressed: () {
                    final stopping = fleet.isDeviceRecordingVideo(dev.id);
                    fleet.remoteToggleVideoRecording(dev.id, useFrontCamera: false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(stopping
                            ? 'Stopped video recording on ${dev.id}; uploading .mp4...'
                            : 'Recording BACK camera + sound on ${dev.id}'),
                        backgroundColor: stopping ? AppTheme.primary : AppTheme.danger,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Per-Device Safety & Feature Settings (Controlled from HQ per Exit Node)
          _buildPerDeviceSettingsPanel(dev, fleet),

          // Debug-only simulation toggle (excluded from release builds)
          if (kDebugMode) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  side: BorderSide(color: isStreamingNow ? AppTheme.warning : AppTheme.accentCyan),
                ),
                icon: Icon(isStreamingNow ? Icons.stop_circle : Icons.sensors, color: isStreamingNow ? AppTheme.warning : AppTheme.accentCyan, size: 14),
                label: Text(
                  isStreamingNow
                      ? 'STOP OBSERVER SENSOR SIMULATION (IDLE FEED)'
                      : 'SIMULATE OBSERVER SENSORS ON (AUTO-ROUTED TO ADMIN)',
                  style: TextStyle(
                    color: isStreamingNow ? AppTheme.warning : AppTheme.accentCyan,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onPressed: () {
                  final newMicState = dev.micState == SensorState.active ? SensorState.idle : SensorState.active;
                  final newCamState = dev.cameraState == SensorState.active ? SensorState.idle : SensorState.active;
                  fleet.setSensorActivity(dev.id, micState: newMicState, cameraState: newCamState);

                  // Auto route into live feed service immediately without SOS trigger!
                  dispatch.autoRouteSensorFeed(
                    deviceId: dev.id,
                    observerName: dev.assignedObserver,
                    stationName: dev.stationName,
                    latitude: dev.latitude,
                    longitude: dev.longitude,
                    isMicActive: newMicState == SensorState.active,
                    isCameraActive: newCamState == SensorState.active,
                    isWithinWorkingHours: fleet.isWithinOperationalHours,
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sensorStatusPill({
    required String label,
    required IconData icon,
    required SensorState state,
  }) {
    Color color;
    String statusText;

    switch (state) {
      case SensorState.active:
        color = AppTheme.warning;
        statusText = 'STREAMING LIVE';
        break;
      case SensorState.idle:
        color = AppTheme.primaryLight;
        statusText = 'ALLOWED / IDLE';
        break;
      case SensorState.disabledByAdmin:
        color = AppTheme.danger;
        statusText = 'BLOCKED BY ADMIN';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 11, color: color),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 1),
          Text(
            statusText,
            style: TextStyle(color: color, fontSize: 7.5, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildPerDeviceSettingsPanel(FleetDevice dev, FleetManagementService fleet) {
    final screenSec = fleet.getDeviceSetting<bool>(dev.id, 'screenSecurity', true);
    final bio = fleet.getDeviceSetting<bool>(dev.id, 'biometric', true);
    final voiceCall = fleet.getDeviceSetting<bool>(dev.id, 'voiceCall', true);
    final videoCall = fleet.getDeviceSetting<bool>(dev.id, 'videoCall', true);
    final groupChat = fleet.getDeviceSetting<bool>(dev.id, 'groupChat', true);
    final ttl = fleet.getDeviceSetting<int>(dev.id, 'ttlSeconds', 300);

    Widget toggleChip(String label, bool active, VoidCallback onTap) {
      return FilterChip(
        label: Text(label, style: TextStyle(fontSize: 10, color: active ? Colors.white : AppTheme.textMuted)),
        selected: active,
        selectedColor: AppTheme.primary.withValues(alpha: 0.35),
        checkmarkColor: AppTheme.primaryLight,
        onSelected: (_) => onTap(),
      );
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PER-DEVICE SAFETY & FEATURE CONTROLS',
            style: TextStyle(color: AppTheme.accentCyan, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.6),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              toggleChip('Anti-Screenshot', screenSec, () {
                final next = !screenSec;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'screenSecurity',
                  value: next,
                  action: next ? 'REMOTE_SCREEN_SEC_ON' : 'REMOTE_SCREEN_SEC_OFF',
                  justification: 'Admin set FLAG_SECURE=$next on ${dev.id}',
                );
              }),
              toggleChip('Biometrics', bio, () {
                final next = !bio;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'biometric',
                  value: next,
                  action: next ? 'REMOTE_BIOMETRIC_ON' : 'REMOTE_BIOMETRIC_OFF',
                  justification: 'Admin set biometric unlock=$next on ${dev.id}',
                );
              }),
              toggleChip('Voice Call', voiceCall, () {
                final next = !voiceCall;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'voiceCall',
                  value: next,
                  action: next ? 'REMOTE_VOICE_CALL_ON' : 'REMOTE_VOICE_CALL_OFF',
                  justification: 'Admin set voice calling=$next on ${dev.id}',
                );
              }),
              toggleChip('Video Call', videoCall, () {
                final next = !videoCall;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'videoCall',
                  value: next,
                  action: next ? 'REMOTE_VIDEO_CALL_ON' : 'REMOTE_VIDEO_CALL_OFF',
                  justification: 'Admin set video calling=$next on ${dev.id}',
                );
              }),
              toggleChip('Group Chat', groupChat, () {
                final next = !groupChat;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'groupChat',
                  value: next,
                  action: next ? 'REMOTE_GROUP_CHAT_ON' : 'REMOTE_GROUP_CHAT_OFF',
                  justification: 'Admin set group chat=$next on ${dev.id}',
                );
              }),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Auto-Shred Timer:', style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
              DropdownButton<int>(
                value: ttl,
                dropdownColor: AppTheme.surfaceElevated,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 30, child: Text('30 sec', style: TextStyle(fontSize: 11))),
                  DropdownMenuItem(value: 300, child: Text('5 min', style: TextStyle(fontSize: 11))),
                  DropdownMenuItem(value: 3600, child: Text('1 hour', style: TextStyle(fontSize: 11))),
                  DropdownMenuItem(value: 86400, child: Text('24 hours', style: TextStyle(fontSize: 11))),
                ],
                onChanged: (val) {
                  if (val != null) {
                    fleet.remoteUpdateDeviceSetting(
                      deviceId: dev.id,
                      key: 'ttlSeconds',
                      value: val,
                      action: 'REMOTE_TTL_$val',
                      justification: 'Admin set auto-shred TTL=${val}s on ${dev.id}',
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showNodeRecordingsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const NodeRecordingsDialog(),
    );
  }

  void _showAuditLogSheet(BuildContext context, FleetManagementService fleet) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'IMMUTABLE FLEET AUDIT TRAIL',
                    style: TextStyle(color: AppTheme.accentCyan, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: AppTheme.textMuted),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Text(
                'All administrative overrides, sensor toggles, and lost mode pings are cryptographically signed and logged with justification for election accountability.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: fleet.auditLogs.length,
                  itemBuilder: (context, i) {
                    final log = fleet.auditLogs[i];
                    final t = DateFormat('HH:mm:ss').format(log.timestamp);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black38,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.surfaceBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(log.action, style: const TextStyle(color: AppTheme.primaryLight, fontSize: 11, fontWeight: FontWeight.bold)),
                              Text('$t • ${log.adminId}', style: const TextStyle(color: AppTheme.textMuted, fontSize: 9)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text('Target: ${log.deviceId}', style: const TextStyle(color: AppTheme.accentCyan, fontSize: 10)),
                          Text(log.justification, style: const TextStyle(color: Colors.white70, fontSize: 10)),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class FleetMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFF141C24)
      ..strokeWidth = 1.0;

    for (double x = 0; x < size.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Roadway / Sector lines
    final roadPaint = Paint()
      ..color = const Color(0xFF223040)
      ..strokeWidth = 3.0;

    canvas.drawLine(Offset(0, size.height * 0.45), Offset(size.width, size.height * 0.45), roadPaint);
    canvas.drawLine(Offset(size.width * 0.5, 0), Offset(size.width * 0.5, size.height), roadPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
