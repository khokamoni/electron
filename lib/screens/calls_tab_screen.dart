import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/communication_service.dart';
import '../services/security_service.dart';
import '../models/chat_room.dart';
import '../models/call_session.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import 'call_screen.dart';
import 'group_call_screen.dart';

class CallsTabScreen extends StatelessWidget {
  const CallsTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final comms = context.watch<CommunicationService>();
    final sec = context.watch<SecurityService>();
    final registeredPeers = sec.registeredUsers.where((u) => u.id != sec.currentUser?.id).toList();
    final team = registeredPeers;
    final groups = comms.rooms.where((r) => r.type == RoomType.group).toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('ENCRYPTED CALLS'),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.primary.withOpacity(0.4)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.shield_outlined, size: 13, color: AppTheme.primaryLight),
                SizedBox(width: 4),
                Text(
                  'SRTP / DTLS',
                  style: TextStyle(color: AppTheme.primaryLight, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // Group Conference Section
          const Text(
            'SECURE GROUP CONFERENCES',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          ...groups.map((group) {
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.accentCyan.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.groups, color: AppTheme.accentCyan),
                ),
                title: Text(group.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text(
                  '${group.participants.length} Encrypted Participants',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.call, color: AppTheme.primaryLight, size: 20),
                      tooltip: 'Group Voice Call',
                      onPressed: () {
                        comms.startGroupCall(room: group, type: CallType.voice);
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupCallScreen()));
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.videocam, color: AppTheme.accentCyan, size: 22),
                      tooltip: 'Group Video Call',
                      onPressed: () {
                        comms.startGroupCall(room: group, type: CallType.video);
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupCallScreen()));
                      },
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 16),

          // 1-on-1 Direct Observers / Legal Counsel Section
          const Text(
            'DIRECT OBSERVERS & LEGAL DESK',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          ...team.map((user) {
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppTheme.surfaceElevated,
                  child: Text(
                    user.avatarInitials,
                    style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(user.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text(
                  '${user.role} • ${user.stationId}',
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.phone, color: AppTheme.primaryLight, size: 20),
                      tooltip: 'Secure Voice Call',
                      onPressed: () => _start1on1Call(context, user, CallType.voice),
                    ),
                    IconButton(
                      icon: const Icon(Icons.videocam, color: AppTheme.accentCyan, size: 22),
                      tooltip: 'Secure Video Call',
                      onPressed: () => _start1on1Call(context, user, CallType.video),
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 16),

          // Real Call History
          const Text(
            'CALL SECURITY AUDIT LOG',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          if (comms.callHistory.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No encrypted calls recorded in this session.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
            )
          else
            ...comms.callHistory.map((call) => _recentCallLogItem(
                  name: call.title,
                  type: call.isGroup
                      ? (call.type == CallType.video ? 'Group Video' : 'Group Voice')
                      : (call.type == CallType.video ? 'Video Call' : 'Voice Call'),
                  duration: '${call.durationSeconds}s',
                  time: '${call.startTime.hour.toString().padLeft(2, '0')}:${call.startTime.minute.toString().padLeft(2, '0')}',
                  isIncoming: false,
                )),
        ],
      ),
    );
  }

  void _start1on1Call(BuildContext context, UserProfile user, CallType type) {
    final comms = context.read<CommunicationService>();
    comms.startOneOnOneCall(recipient: user, type: type);
    Navigator.push(context, MaterialPageRoute(builder: (_) => const CallScreen()));
  }

  Widget _recentCallLogItem({
    required String name,
    required String type,
    required String duration,
    required String time,
    required bool isIncoming,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Row(
        children: [
          Icon(
            isIncoming ? Icons.call_received : Icons.call_made,
            size: 16,
            color: isIncoming ? AppTheme.accentCyan : AppTheme.primaryLight,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppTheme.textPrimary)),
                Text('$type • $duration', style: const TextStyle(color: AppTheme.textMuted, fontSize: 11)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(time, style: const TextStyle(color: AppTheme.textMuted, fontSize: 10)),
              const Row(
                children: [
                  Icon(Icons.lock, size: 9, color: AppTheme.primaryLight),
                  SizedBox(width: 2),
                  Text('E2EE Verified', style: TextStyle(color: AppTheme.primaryLight, fontSize: 9)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
