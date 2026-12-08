import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:provider/provider.dart';
import '../services/communication_service.dart';
import '../services/livekit_media_service.dart';
import '../models/call_session.dart';
import '../theme/app_theme.dart';

class GroupCallScreen extends StatefulWidget {
  const GroupCallScreen({super.key});

  @override
  State<GroupCallScreen> createState() => _GroupCallScreenState();
}

class _GroupCallScreenState extends State<GroupCallScreen> {
  bool _handRaised = false;

  @override
  Widget build(BuildContext context) {
    final comms = context.watch<CommunicationService>();
    final livekit = context.watch<LiveKitMediaService>();
    final session = comms.activeCall;

    if (session == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: Text('No active conference')),
      );
    }

    final isVideo = session.type == CallType.video;
    final minutes = (session.durationSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (session.durationSeconds % 60).toString().padLeft(2, '0');

    // Total participants = local user + remote participants
    final participants = session.participants;

    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        automaticallyImplyLeading: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              session.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                const Icon(Icons.security, size: 12, color: AppTheme.primaryLight),
                const SizedBox(width: 4),
                Text(
                  'Conference E2EE • $minutes:$seconds',
                  style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.primary.withOpacity(0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.people_alt, size: 14, color: AppTheme.primaryLight),
                const SizedBox(width: 4),
                Text(
                  '${participants.length + 1} LIVE',
                  style: const TextStyle(color: AppTheme.primaryLight, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Conference Grid
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: participants.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      // Local user tile
                      return _buildParticipantTile(
                        name: 'You (${comms.activeUser.role})',
                        initials: comms.activeUser.avatarInitials,
                        isSpeaking: !session.isLocalMicMuted,
                        isMuted: session.isLocalMicMuted,
                        isVideoOn: isVideo && session.isLocalVideoEnabled,
                        videoTrack: isVideo && session.isLocalVideoEnabled ? livekit.localVideoTrack : null,
                        isLocal: true,
                        accentColor: AppTheme.accentCyan,
                      );
                    }

                    final p = participants[index - 1];
                    final remoteTrack = (index - 1) < livekit.remoteVideoTracks.length
                        ? livekit.remoteVideoTracks[index - 1]
                        : null;
                    return _buildParticipantTile(
                      name: p.profile.name,
                      initials: p.profile.avatarInitials,
                      isSpeaking: p.isSpeaking,
                      isMuted: p.isMuted,
                      isVideoOn: isVideo && p.isVideoEnabled,
                      videoTrack: remoteTrack,
                      isLocal: false,
                      accentColor: AppTheme.primary,
                    );
                  },
                ),
              ),
            ),

            // Hand Raise feedback pill
            if (_handRaised)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.warning),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.front_hand, color: AppTheme.warning, size: 16),
                    SizedBox(width: 6),
                    Text(
                      'Your hand is raised for speaking priority',
                      style: TextStyle(color: AppTheme.warning, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),

            // In-Call Action Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: AppTheme.surface,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Mic Mute
                  _actionButton(
                    icon: session.isLocalMicMuted ? Icons.mic_off : Icons.mic,
                    color: session.isLocalMicMuted ? AppTheme.danger : AppTheme.surfaceElevated,
                    tooltip: session.isLocalMicMuted ? 'Unmute' : 'Mute',
                    onTap: () => comms.toggleCallMic(),
                  ),
                  // Video Toggle
                  if (isVideo)
                    _actionButton(
                      icon: session.isLocalVideoEnabled ? Icons.videocam : Icons.videocam_off,
                      color: !session.isLocalVideoEnabled ? AppTheme.danger : AppTheme.surfaceElevated,
                      tooltip: 'Toggle Camera',
                      onTap: () => comms.toggleCallVideo(),
                    ),
                  // Raise Hand
                  _actionButton(
                    icon: Icons.front_hand,
                    color: _handRaised ? AppTheme.warning : AppTheme.surfaceElevated,
                    tooltip: 'Raise Hand',
                    onTap: () {
                      setState(() {
                        _handRaised = !_handRaised;
                      });
                    },
                  ),
                  // End Conference
                  GestureDetector(
                    onTap: () {
                      comms.endCall();
                      Navigator.pop(context);
                    },
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppTheme.danger,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.call_end, color: Colors.white, size: 24),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildParticipantTile({
    required String name,
    required String initials,
    required bool isSpeaking,
    required bool isMuted,
    required bool isVideoOn,
    lk.VideoTrack? videoTrack,
    required bool isLocal,
    required Color accentColor,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSpeaking ? accentColor : AppTheme.surfaceBorder,
          width: isSpeaking ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (videoTrack != null)
            Positioned.fill(
              child: lk.VideoTrackRenderer(videoTrack),
            )
          else if (isVideoOn)
            Container(
              color: const Color(0xFF1E2631),
              child: Center(
                child: Icon(Icons.videocam, color: Colors.white.withOpacity(0.1), size: 64),
              ),
            )
          else
            Container(
              color: AppTheme.surfaceElevated,
              child: Center(
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.surfaceBorder,
                    border: Border.all(
                      color: isSpeaking ? accentColor : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      initials,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),

          // Name and status footer
          Positioned(
            left: 6,
            right: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(
                    isMuted ? Icons.mic_off : Icons.mic,
                    size: 13,
                    color: isMuted ? AppTheme.danger : AppTheme.primaryLight,
                  ),
                ],
              ),
            ),
          ),

          // Speaking soundwave badge
          if (isSpeaking)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.graphic_eq, color: Colors.white, size: 12),
                    SizedBox(width: 4),
                    Text('SPEAKING', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: AppTheme.surfaceBorder),
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}
