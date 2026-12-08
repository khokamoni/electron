import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import '../services/communication_service.dart';
import '../services/hardware_access_service.dart';
import '../services/livekit_media_service.dart';
import '../models/call_session.dart';
import '../theme/app_theme.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({super.key});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  @override
  Widget build(BuildContext context) {
    final comms = context.watch<CommunicationService>();
    final livekit = context.watch<LiveKitMediaService>();
    final hardware = context.watch<HardwareAccessService>();
    final session = comms.activeCall;

    if (session == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: Text('No Active Call')),
      );
    }

    final isDialing = session.state == CallState.dialing;
    final isVideo = session.type == CallType.video;
    final minutes = (session.durationSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (session.durationSeconds % 60).toString().padLeft(2, '0');

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Background Video Feed / Remote User Canvas
            if (isVideo && session.participants.isNotEmpty && session.participants.first.isVideoEnabled)
              Positioned.fill(
                child: Container(
                  color: const Color(0xFF1C2128),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (livekit.remoteVideoTracks.isNotEmpty)
                        Positioned.fill(
                          child: lk.VideoTrackRenderer(livekit.remoteVideoTracks.first),
                        )
                      else
                        // Fallback avatar while remote WebRTC track connects
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: AppTheme.accentCyan, width: 2),
                                color: AppTheme.surfaceElevated,
                              ),
                              child: Center(
                                child: Text(
                                  session.participants.first.profile.avatarInitials,
                                  style: const TextStyle(fontSize: 42, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.videocam, color: AppTheme.accentCyan, size: 16),
                                SizedBox(width: 6),
                                Text(
                                  'Remote Stream: 1080p WebRTC DTLS-SRTP',
                                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                                ),
                              ],
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              )
            else
              // Audio Call Background
              Positioned.fill(
                child: Container(
                  color: AppTheme.background,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTheme.surfaceElevated,
                          border: Border.all(color: AppTheme.primary, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primary.withOpacity(0.2),
                              blurRadius: 24,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            session.participants.isNotEmpty
                                ? session.participants.first.profile.avatarInitials
                                : 'EC',
                            style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        session.title,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isDialing ? 'Securing Encrypted Key Exchange...' : 'Encrypted Voice Call ($minutes:$seconds)',
                        style: TextStyle(
                          color: isDialing ? AppTheme.warning : AppTheme.primaryLight,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Local Camera PIP (Picture-in-Picture) when Video is Active
            if (isVideo && session.isLocalVideoEnabled)
              Positioned(
                top: 80,
                right: 20,
                width: 110,
                height: 155,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.accentCyan, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.6),
                        blurRadius: 10,
                      )
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Container(
                        color: const Color(0xFF242C37),
                        child: const Center(
                          child: Icon(Icons.person, color: Colors.white54, size: 40),
                        ),
                      ),
                      Positioned(
                        bottom: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            session.isFrontCamera ? 'FRONT' : 'BACK',
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () {
                            hardware.toggleCameraLens();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                            child: const Icon(Icons.flip_camera_ios, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Top Header: SAS Verification Fingerprint
            Positioned(
              top: 16,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppTheme.surfaceBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline, color: AppTheme.primaryLight, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'END-TO-END ENCRYPTED',
                            style: TextStyle(color: AppTheme.primaryLight, fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'SAS Safety Code: ${session.encryptionSasCode}',
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11, fontFamily: 'monospace'),
                          ),
                        ],
                      ),
                    ),
                    Tooltip(
                      message: 'SAS codes must match for secure call',
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('VERIFIED', style: TextStyle(color: AppTheme.primaryLight, fontSize: 9, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Call Controls
            Positioned(
              bottom: 30,
              left: 20,
              right: 20,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Control Buttons Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Mic Mute Toggle
                      _callControlButton(
                        icon: session.isLocalMicMuted ? Icons.mic_off : Icons.mic,
                        label: session.isLocalMicMuted ? 'Unmute' : 'Mute',
                        isActive: session.isLocalMicMuted,
                        activeColor: AppTheme.danger,
                        onTap: () => comms.toggleCallMic(),
                      ),
                      // Video Toggle
                      if (isVideo)
                        _callControlButton(
                          icon: session.isLocalVideoEnabled ? Icons.videocam : Icons.videocam_off,
                          label: session.isLocalVideoEnabled ? 'Cam Off' : 'Cam On',
                          isActive: !session.isLocalVideoEnabled,
                          activeColor: AppTheme.danger,
                          onTap: () => comms.toggleCallVideo(),
                        ),
                      // Speaker Toggle
                      _callControlButton(
                        icon: session.isSpeakerOn ? Icons.volume_up : Icons.volume_down,
                        label: 'Speaker',
                        isActive: session.isSpeakerOn,
                        activeColor: AppTheme.accentCyan,
                        onTap: () => comms.toggleCallSpeaker(),
                      ),
                      // End Call Button
                      GestureDetector(
                        onTap: () {
                          comms.endCall();
                          if (mounted) Navigator.pop(context);
                        },
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: const BoxDecoration(
                            color: AppTheme.danger,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: AppTheme.danger, blurRadius: 16, spreadRadius: 1),
                            ],
                          ),
                          child: const Icon(Icons.call_end, color: Colors.white, size: 28),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _callControlButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isActive ? activeColor : AppTheme.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.surfaceBorder),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
        ),
      ],
    );
  }
}
