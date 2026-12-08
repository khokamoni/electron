import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:provider/provider.dart';
import '../models/fleet_device.dart';
import '../services/emergency_dispatch_service.dart';
import '../services/fleet_management_service.dart';
import '../services/livekit_media_service.dart';
import '../services/self_hosted_sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/live_satellite_map.dart';
import '../widgets/node_recordings_dialog.dart';

/// Unified, single-screen per-node Admin Control Center:
/// - Live Camera Feed (with Camera ON/OFF, Mic ON/OFF, Sound ON/OFF)
/// - Live GPS Location & Station Telemetry
/// - All Remote Controls & Per-Device Settings below
class NodeDetailControlScreen extends StatefulWidget {
  final String deviceId;

  const NodeDetailControlScreen({super.key, required this.deviceId});

  @override
  State<NodeDetailControlScreen> createState() => _NodeDetailControlScreenState();
}

class _NodeDetailControlScreenState extends State<NodeDetailControlScreen> {
  bool _soundMuted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncFromServerAndConnect();
    });
  }

  Future<void> _syncFromServerAndConnect() async {
    final list = await SelfHostedSyncService.instance.fetchFleetTelemetry();
    if (!mounted) return;
    final fleet = context.read<FleetManagementService>();
    for (final item in list) {
      fleet.applyRemoteTelemetry(item);
    }
    final dev = _findDevice(fleet);
    if (dev != null && (dev.cameraState == SensorState.active || dev.micState == SensorState.active)) {
      await LiveKitMediaService.instance.subscribeToNodeFeed(dev.id);
    }
  }

  FleetDevice? _findDevice(FleetManagementService fleet) {
    try {
      return fleet.devices.firstWhere((d) => d.id == widget.deviceId);
    } catch (_) {
      return fleet.devices.isNotEmpty ? fleet.devices.first : null;
    }
  }

  Future<void> _toggleLiveMic(FleetDevice dev, FleetManagementService fleet) async {
    final turningOn = dev.micState != SensorState.active;
    fleet.remoteToggleHotMic(dev.id);
    if (turningOn) {
      await LiveKitMediaService.instance.subscribeToNodeFeed(dev.id);
    } else if (dev.cameraState != SensorState.active) {
      await LiveKitMediaService.instance.disconnect();
    }
  }

  Future<void> _toggleLiveCam(FleetDevice dev, FleetManagementService fleet) async {
    final turningOn = dev.cameraState != SensorState.active;
    fleet.remoteToggleLiveCamera(dev.id);
    if (turningOn) {
      await LiveKitMediaService.instance.subscribeToNodeFeed(dev.id);
    } else if (dev.micState != SensorState.active) {
      await LiveKitMediaService.instance.disconnect();
    }
  }

  Future<void> _connectAudioOnly(
    FleetDevice dev,
    FleetManagementService fleet,
    LiveKitMediaService livekit,
    bool isMicOn,
  ) async {
    if (!isMicOn) {
      fleet.remoteToggleHotMic(dev.id);
    }
    if (_soundMuted) {
      await _toggleSoundMute(livekit);
    }
    final ok = await livekit.subscribeToNodeFeed(dev.id);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Audio channel waiting for node mic stream / check LiveKit URL.'),
          backgroundColor: AppTheme.warning,
        ),
      );
    }
  }

  Widget _buildAudioChannelBar(
    FleetDevice dev,
    FleetManagementService fleet,
    LiveKitMediaService livekit,
    bool isMicOn,
  ) {
    final isSubscribed = livekit.isConnected && livekit.activeRoomName == 'node_stream_${dev.id}';
    final isListening = isSubscribed && isMicOn && !_soundMuted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isListening ? AppTheme.primaryLight : AppTheme.surfaceBorder,
        ),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isListening ? Icons.graphic_eq : Icons.headphones,
                color: isListening ? AppTheme.primaryLight : AppTheme.accentCyan,
                size: 18,
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'LIVE AUDIO CHANNEL (LISTEN ONLY)',
                    style: TextStyle(color: AppTheme.accentCyan, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    isListening
                        ? 'Streaming live mic audio from ${dev.assignedObserver}'
                        : (isMicOn ? 'Node mic active • tap Listen Audio Only' : 'Audio channel standby (camera stays off)'),
                    style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isListening ? AppTheme.danger : AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                icon: Icon(isListening ? Icons.stop : Icons.headphones, size: 15),
                label: Text(
                  isListening ? 'Stop Audio' : 'Listen Audio Only',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
                onPressed: () async {
                  if (isListening) {
                    if (isMicOn) fleet.remoteToggleHotMic(dev.id);
                    await livekit.disconnect();
                  } else {
                    await _connectAudioOnly(dev, fleet, livekit, isMicOn);
                  }
                },
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: Icon(_soundMuted ? Icons.volume_off : Icons.volume_up, size: 15, color: AppTheme.accentCyan),
                label: Text(_soundMuted ? 'Muted' : 'Speaker ON', style: const TextStyle(fontSize: 11, color: AppTheme.accentCyan)),
                onPressed: () => _toggleSoundMute(livekit),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _toggleSoundMute(LiveKitMediaService livekit) async {
    setState(() => _soundMuted = !_soundMuted);
    final participants = livekit.room?.remoteParticipants.values ?? const [];
    for (final p in participants) {
      for (final pub in p.audioTrackPublications) {
        if (_soundMuted) {
          await pub.unsubscribe();
        } else {
          await pub.subscribe();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fleet = context.watch<FleetManagementService>();
    final dispatch = context.watch<EmergencyDispatchService>();
    final livekit = context.watch<LiveKitMediaService>();
    final dev = _findDevice(fleet);

    if (dev == null) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(title: const Text('NODE CONTROL')),
        body: const Center(
          child: Text('Node not found.', style: TextStyle(color: AppTheme.textMuted)),
        ),
      );
    }

    final isCamOn = dev.cameraState == SensorState.active;
    final isMicOn = dev.micState == SensorState.active;
    final isWide = MediaQuery.of(context).size.width >= 760;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text('${dev.assignedObserver} • ${dev.stationName}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppTheme.accentCyan),
            tooltip: 'Refresh Node Telemetry',
            onPressed: _syncFromServerAndConnect,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Section: Live Camera Feed + Live GPS Location
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _buildLiveCameraCard(dev, fleet, livekit, isCamOn, isMicOn)),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: _buildGpsLocationCard(dev)),
                ],
              )
            else ...[
              _buildLiveCameraCard(dev, fleet, livekit, isCamOn, isMicOn),
              const SizedBox(height: 12),
              _buildGpsLocationCard(dev),
            ],

            const SizedBox(height: 12),

            // Dedicated Live Audio-Only Listening Channel
            _buildAudioChannelBar(dev, fleet, livekit, isMicOn),

            const SizedBox(height: 12),

            // Quick Sensor & Audio/Sound Controls
            _buildPrimaryControlBar(dev, fleet, dispatch, livekit, isCamOn, isMicOn),

            const SizedBox(height: 12),

            // Recording Controls (Mic Audio, Front Video, Back Video)
            _buildRecordingControls(dev, fleet),

            const SizedBox(height: 12),

            // Hardware Kill-Switches & OS Security
            _buildSecurityControls(dev, fleet),

            const SizedBox(height: 12),

            // Per-Device Safety & Feature Settings
            _buildPerDeviceSettings(dev, fleet),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveCameraCard(
    FleetDevice dev,
    FleetManagementService fleet,
    LiveKitMediaService livekit,
    bool isCamOn,
    bool isMicOn,
  ) {
    final isSubscribed = livekit.isConnected && livekit.activeRoomName == 'node_stream_${dev.id}';

    return Container(
      height: 270,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (isCamOn || isMicOn) ? AppTheme.danger : AppTheme.surfaceBorder,
          width: (isCamOn || isMicOn) ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: isSubscribed && livekit.remoteVideoTracks.isNotEmpty
                ? lk.VideoTrackRenderer(livekit.remoteVideoTracks.first)
                : Container(
                    color: const Color(0xFF0E141B),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isCamOn ? Icons.videocam : Icons.videocam_off_outlined,
                            color: isCamOn ? AppTheme.accentCyan : AppTheme.textMuted,
                            size: 44,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            livekit.isConnecting
                                ? 'CONNECTING LIVE STREAM...'
                                : (isSubscribed
                                    ? 'LIVE AUDIO CONNECTED (NO VIDEO TRACK YET)'
                                    : (isCamOn ? 'CAMERA ACTIVE ON NODE' : 'CAMERA FEED IDLE')),
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isCamOn ? AppTheme.accentCyan : AppTheme.primary,
                                  foregroundColor: isCamOn ? Colors.black : Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                icon: Icon(isSubscribed ? Icons.refresh : Icons.play_arrow, size: 16),
                                label: Text(
                                  isSubscribed ? 'Reconnect Stream' : 'Start Live View & Sound',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                                onPressed: () async {
                                  if (!isCamOn) fleet.remoteToggleLiveCamera(dev.id);
                                  if (!isMicOn) fleet.remoteToggleHotMic(dev.id);
                                  final ok = await livekit.subscribeToNodeFeed(dev.id);
                                  if (!ok && mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Waiting for node stream / check LiveKit URL in Server Config.'),
                                        backgroundColor: AppTheme.warning,
                                      ),
                                    );
                                  }
                                },
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppTheme.primaryLight),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                icon: const Icon(Icons.headphones, size: 15, color: AppTheme.primaryLight),
                                label: const Text(
                                  'Listen Audio Only',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryLight),
                                ),
                                onPressed: () => _connectAudioOnly(dev, fleet, livekit, isMicOn),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
          ),

          // Top overlay badges & quick Mic/Sound buttons
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.fiber_manual_record,
                          size: 9,
                          color: (isCamOn || isMicOn) ? AppTheme.danger : AppTheme.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            isSubscribed ? 'LIVE AV CONNECTED' : 'NODE: ${dev.id}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Row(
                  children: [
                    _overlayToggle(
                      icon: isMicOn ? Icons.mic : Icons.mic_off,
                      label: isMicOn ? 'Mic ON' : 'Mic OFF',
                      active: isMicOn,
                      onTap: () => _toggleLiveMic(dev, fleet),
                    ),
                    const SizedBox(width: 6),
                    _overlayToggle(
                      icon: _soundMuted ? Icons.volume_off : Icons.volume_up,
                      label: _soundMuted ? 'Sound OFF' : 'Sound ON',
                      active: !_soundMuted,
                      onTap: () => _toggleSoundMute(livekit),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _overlayToggle({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? AppTheme.primary.withValues(alpha: 0.85) : Colors.black.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: active ? AppTheme.primaryLight : Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildGpsLocationCard(FleetDevice dev) {
    return Container(
      height: 270,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.location_on, color: AppTheme.accentCyan, size: 16),
                    const SizedBox(width: 4),
                    const Flexible(
                      child: Text(
                        'LIVE GPS LOCATION',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppTheme.accentCyan, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: (dev.isOnline ? AppTheme.primary : AppTheme.warning).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  dev.isOnline ? 'ONLINE' : 'STANDBY',
                  style: TextStyle(
                    color: dev.isOnline ? AppTheme.primaryLight : AppTheme.warning,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: LiveSatelliteMap(
              devices: [dev],
              selectedDeviceId: dev.id,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Battery: ${(dev.batteryLevel * 100).toInt()}%', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
              Text(
                'GPS: ${dev.isGpsBroadcasting ? "ACTIVE" : "PAUSED"}',
                style: TextStyle(color: dev.isGpsBroadcasting ? AppTheme.primaryLight : AppTheme.warning, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryControlBar(
    FleetDevice dev,
    FleetManagementService fleet,
    EmergencyDispatchService dispatch,
    LiveKitMediaService livekit,
    bool isCamOn,
    bool isMicOn,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: isMicOn ? AppTheme.warning : AppTheme.primary),
            icon: Icon(isMicOn ? Icons.mic_off : Icons.mic, size: 15),
            label: Text(isMicOn ? 'Turn Mic OFF' : 'Turn Mic ON', style: const TextStyle(fontSize: 11)),
            onPressed: () => _toggleLiveMic(dev, fleet),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: isCamOn ? AppTheme.warning : AppTheme.accentCyan,
              foregroundColor: Colors.black,
            ),
            icon: Icon(isCamOn ? Icons.videocam_off : Icons.videocam, size: 15),
            label: Text(isCamOn ? 'Turn Cam OFF' : 'Turn Cam ON', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            onPressed: () => _toggleLiveCam(dev, fleet),
          ),
          OutlinedButton.icon(
            icon: Icon(_soundMuted ? Icons.volume_off : Icons.volume_up, size: 15, color: AppTheme.accentCyan),
            label: Text(_soundMuted ? 'Sound OFF' : 'Sound ON', style: const TextStyle(fontSize: 11, color: AppTheme.accentCyan)),
            onPressed: () => _toggleSoundMute(livekit),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.cameraswitch, size: 15, color: AppTheme.primaryLight),
            label: const Text('Flip Lens', style: TextStyle(fontSize: 11, color: AppTheme.primaryLight)),
            onPressed: () => fleet.remoteSwitchCamera(dev.id),
          ),
          OutlinedButton.icon(
            icon: Icon(dev.isGpsBroadcasting ? Icons.gps_fixed : Icons.gps_off, size: 15, color: AppTheme.primaryLight),
            label: Text(dev.isGpsBroadcasting ? 'GPS ON' : 'GPS OFF', style: const TextStyle(fontSize: 11, color: AppTheme.primaryLight)),
            onPressed: () => fleet.remoteToggleGps(dev.id),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingControls(FleetDevice dev, FleetManagementService fleet) {
    final recAudio = fleet.isDeviceRecording(dev.id);
    final recVideo = fleet.isDeviceRecordingVideo(dev.id);
    final recFront = fleet.isDeviceRecordingFrontVideo(dev.id);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('REMOTE RECORDING (AUDIO & VIDEO WITH SOUND)', style: TextStyle(color: AppTheme.accentCyan, fontSize: 10, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: recAudio ? AppTheme.danger : AppTheme.surface),
                icon: Icon(recAudio ? Icons.stop_circle : Icons.fiber_manual_record, size: 14, color: recAudio ? Colors.white : AppTheme.danger),
                label: Text(recAudio ? 'Stop & Upload Audio' : 'Record Mic Audio', style: const TextStyle(fontSize: 11)),
                onPressed: () => fleet.remoteToggleAudioRecording(dev.id),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: (recVideo && recFront) ? AppTheme.danger : AppTheme.surface),
                icon: Icon((recVideo && recFront) ? Icons.stop_circle : Icons.video_camera_front, size: 14),
                label: Text((recVideo && recFront) ? 'Stop Front Video' : 'Rec Front Video', style: const TextStyle(fontSize: 11)),
                onPressed: () => fleet.remoteToggleVideoRecording(dev.id, useFrontCamera: true),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: (recVideo && !recFront) ? AppTheme.danger : AppTheme.surface),
                icon: Icon((recVideo && !recFront) ? Icons.stop_circle : Icons.video_camera_back, size: 14),
                label: Text((recVideo && !recFront) ? 'Stop Back Video' : 'Rec Back Video', style: const TextStyle(fontSize: 11)),
                onPressed: () => fleet.remoteToggleVideoRecording(dev.id, useFrontCamera: false),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.library_music_outlined, size: 14, color: AppTheme.primaryLight),
                label: const Text('View Recordings', style: TextStyle(fontSize: 11, color: AppTheme.primaryLight)),
                onPressed: () => _showRecordingsDialog(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityControls(FleetDevice dev, FleetManagementService fleet) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('HARDWARE LOCKOUTS & OS SECURITY', style: TextStyle(color: AppTheme.warning, fontSize: 10, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: dev.isLostModeActive ? AppTheme.primary : AppTheme.danger),
                icon: Icon(dev.isLostModeActive ? Icons.check_circle : Icons.person_search, size: 14),
                label: Text(dev.isLostModeActive ? 'Mark Recovered' : 'Lost Mode', style: const TextStyle(fontSize: 11)),
                onPressed: () => fleet.toggleLostMode(dev.id),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.videocam_off, size: 14, color: AppTheme.danger),
                label: Text(dev.cameraState == SensorState.disabledByAdmin ? 'Enable Cam' : 'Kill Cam', style: const TextStyle(fontSize: 11, color: AppTheme.danger)),
                onPressed: () => fleet.remoteToggleCamera(dev.id),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.mic_off, size: 14, color: AppTheme.danger),
                label: Text(dev.micState == SensorState.disabledByAdmin ? 'Enable Mic' : 'Kill Mic', style: const TextStyle(fontSize: 11, color: AppTheme.danger)),
                onPressed: () => fleet.remoteToggleMic(dev.id),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.screen_lock_portrait, size: 14, color: AppTheme.warning),
                label: const Text('Lock Node OS', style: TextStyle(fontSize: 11, color: AppTheme.warning)),
                onPressed: () => fleet.remoteLockDevice(dev.id),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.delete_forever, size: 14, color: AppTheme.danger),
                label: const Text('Remote Wipe', style: TextStyle(fontSize: 11, color: AppTheme.danger)),
                onPressed: () => fleet.remoteWipeDevice(dev.id),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPerDeviceSettings(FleetDevice dev, FleetManagementService fleet) {
    final screenSec = fleet.getDeviceSetting<bool>(dev.id, 'screenSecurity', true);
    final bio = fleet.getDeviceSetting<bool>(dev.id, 'biometric', true);
    final voiceCall = fleet.getDeviceSetting<bool>(dev.id, 'voiceCall', true);
    final videoCall = fleet.getDeviceSetting<bool>(dev.id, 'videoCall', true);
    final groupChat = fleet.getDeviceSetting<bool>(dev.id, 'groupChat', true);
    final ttl = fleet.getDeviceSetting<int>(dev.id, 'ttlSeconds', 300);

    Widget chip(String label, bool active, VoidCallback onTap) {
      return FilterChip(
        label: Text(label, style: TextStyle(fontSize: 11, color: active ? Colors.white : AppTheme.textMuted)),
        selected: active,
        selectedColor: AppTheme.primary.withValues(alpha: 0.35),
        checkmarkColor: AppTheme.primaryLight,
        onSelected: (_) => onTap(),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('PER-DEVICE SAFETY & FEATURE SETTINGS', style: TextStyle(color: AppTheme.accentCyan, fontSize: 10, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              chip('Anti-Screenshot', screenSec, () {
                final next = !screenSec;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'screenSecurity',
                  value: next,
                  action: next ? 'REMOTE_SCREEN_SEC_ON' : 'REMOTE_SCREEN_SEC_OFF',
                  justification: 'Admin set FLAG_SECURE=$next on ${dev.id}',
                );
              }),
              chip('Biometrics', bio, () {
                final next = !bio;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'biometric',
                  value: next,
                  action: next ? 'REMOTE_BIOMETRIC_ON' : 'REMOTE_BIOMETRIC_OFF',
                  justification: 'Admin set biometric=$next on ${dev.id}',
                );
              }),
              chip('Voice Call', voiceCall, () {
                final next = !voiceCall;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'voiceCall',
                  value: next,
                  action: next ? 'REMOTE_VOICE_CALL_ON' : 'REMOTE_VOICE_CALL_OFF',
                  justification: 'Admin set voiceCall=$next on ${dev.id}',
                );
              }),
              chip('Video Call', videoCall, () {
                final next = !videoCall;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'videoCall',
                  value: next,
                  action: next ? 'REMOTE_VIDEO_CALL_ON' : 'REMOTE_VIDEO_CALL_OFF',
                  justification: 'Admin set videoCall=$next on ${dev.id}',
                );
              }),
              chip('Group Chat', groupChat, () {
                final next = !groupChat;
                fleet.remoteUpdateDeviceSetting(
                  deviceId: dev.id,
                  key: 'groupChat',
                  value: next,
                  action: next ? 'REMOTE_GROUP_CHAT_ON' : 'REMOTE_GROUP_CHAT_OFF',
                  justification: 'Admin set groupChat=$next on ${dev.id}',
                );
              }),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Auto-Shred Disappearing Timer:', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              DropdownButton<int>(
                value: ttl,
                dropdownColor: AppTheme.surfaceElevated,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 30, child: Text('30 sec', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 300, child: Text('5 min', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 3600, child: Text('1 hour', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 86400, child: Text('24 hours', style: TextStyle(fontSize: 12))),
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

  void _showRecordingsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const NodeRecordingsDialog(),
    );
  }
}
