import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/communication_service.dart';
import '../services/hardware_access_service.dart';
import '../services/security_service.dart';
import '../models/chat_room.dart';
import '../models/chat_message.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import '../widgets/security_badge.dart';
import '../widgets/offline_banner.dart';
import 'chat_detail_screen.dart';
import 'incident_report_dialog.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  int _selectedFilterIndex = 0; // 0 = All, 1 = Polling Groups, 2 = Direct

  @override
  Widget build(BuildContext context) {
    final comms = context.watch<CommunicationService>();
    final hardware = context.watch<HardwareAccessService>();
    final rooms = comms.rooms;

    final filteredRooms = rooms.where((room) {
      if (_selectedFilterIndex == 1) return room.type == RoomType.group;
      if (_selectedFilterIndex == 2) return room.type == RoomType.direct;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('ELECTGUARD COMMS'),
        actions: [
          HardwarePrivacyIndicator(
            isCamActive: hardware.isCameraActive,
            isMicActive: hardware.isMicActive,
            isGpsActive: hardware.isLocationBroadcasting,
          ),
          IconButton(
            icon: const Icon(Icons.add_comment_rounded, color: AppTheme.accentCyan),
            tooltip: 'New 1:1 or Group Chat',
            onPressed: () => _showNewChatDialog(context),
          ),
          IconButton(
            icon: const Icon(Icons.add_alert_rounded, color: AppTheme.warning),
            tooltip: 'Log Election Incident',
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => IncidentReportDialog(
                  initialStation: hardware.currentLocation.stationName,
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          // Emergency SOS Quick Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: AppTheme.danger.withOpacity(0.12),
            child: Row(
              children: [
                const Icon(Icons.shield, color: AppTheme.danger, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HIGH-SECURITY ACTIVE DEPLOYMENT',
                        style: TextStyle(color: AppTheme.danger, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'All channels encrypted. Quantum-resistant forward secrecy enabled.',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.danger,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  onPressed: () {
                    final loc = hardware.currentLocation;
                    comms.broadcastEmergencySos(
                      lat: loc.latitude,
                      lng: loc.longitude,
                      currentStation: loc.stationName,
                      reason: 'Urgent assistance requested by field observer at station gate.',
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('🚨 SOS Broadcast dispatched to all units & Legal Desk.'),
                        backgroundColor: AppTheme.danger,
                      ),
                    );
                  },
                  child: const Text('SOS PANIC', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),

          // Channel Filter Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                _filterChip(0, 'All Channels (${rooms.length})'),
                const SizedBox(width: 8),
                _filterChip(1, 'Observer Groups'),
                const SizedBox(width: 8),
                _filterChip(2, 'Direct Comms'),
              ],
            ),
          ),

          // Room List
          Expanded(
            child: filteredRooms.isEmpty
                ? const Center(
                    child: Text(
                      'No communications active.\nData may have been sanitized/zeroized.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
                    ),
                  )
                : ListView.separated(
                    itemCount: filteredRooms.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final room = filteredRooms[index];
                      return _buildRoomTile(room);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.primary,
        tooltip: 'New Encrypted Operation Group',
        onPressed: () => _showNewChannelDialog(context),
        child: const Icon(Icons.chat_bubble_outline, color: Colors.white),
      ),
    );
  }

  Widget _filterChip(int index, String label) {
    final isSelected = _selectedFilterIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilterIndex = index;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.accentCyan.withOpacity(0.2) : AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? AppTheme.accentCyan : AppTheme.surfaceBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? AppTheme.accentCyan : AppTheme.textSecondary,
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildRoomTile(ChatRoom room) {
    final lastMsg = room.lastMessage;
    final timeStr = lastMsg != null ? DateFormat('HH:mm').format(lastMsg.timestamp) : '';
    final isGroup = room.type == RoomType.group;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: () {
        context.read<CommunicationService>().markRoomAsRead(room.id);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ChatDetailScreen(roomId: room.id)),
        );
      },
      leading: Stack(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isGroup ? const Color(0xFF1E2836) : AppTheme.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(color: isGroup ? AppTheme.accentCyan.withOpacity(0.5) : AppTheme.surfaceBorder),
            ),
            child: Center(
              child: isGroup
                  ? const Icon(Icons.groups_outlined, color: AppTheme.accentCyan, size: 24)
                  : Text(
                      room.participants.isNotEmpty ? room.participants.first.avatarInitials : 'EC',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryLight, fontSize: 16),
                    ),
            ),
          ),
          if (room.isEncrypted)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: AppTheme.background,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock, size: 12, color: AppTheme.primaryLight),
              ),
            ),
        ],
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              room.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: room.unreadCount > 0 ? FontWeight.bold : FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          Text(
            timeStr,
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
          ),
        ],
      ),
      subtitle: Row(
        children: [
          if (room.disappearingMessagesTtl > 0) ...[
            const Icon(Icons.timer_outlined, size: 12, color: AppTheme.warning),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Text(
              _getLastMessagePreview(lastMsg),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: room.unreadCount > 0 ? AppTheme.textPrimary : AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
          ),
          if (room.unreadCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${room.unreadCount}',
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  String _getLastMessagePreview(ChatMessage? msg) {
    if (msg == null) return 'No messages yet';
    switch (msg.type) {
      case MessageType.voice:
        return '🎤 Voice memo (${msg.voiceDurationSeconds ?? 0}s)';
      case MessageType.image:
        return '📷 Verified evidence photo';
      case MessageType.location:
        return '📍 Location: ${msg.locationLabel ?? "Coordinates shared"}';
      case MessageType.incidentAlert:
        return '🚨 ${msg.content}';
      case MessageType.text:
        return msg.content;
    }
  }

  void _showNewChannelDialog(BuildContext context) {
    final titleController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Create Observer Room'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Create a newly keyed, multi-party channel for polling observers and legal teams.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                hintText: 'e.g. Ward 14 Counting Hall Agents',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            child: const Text('Create Channel'),
            onPressed: () {
              final name = titleController.text.trim();
              if (name.isEmpty) return;
              final room = context.read<CommunicationService>().createGroupChat(name: name, members: const []);
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ChatDetailScreen(roomId: room.id)),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showNewChatDialog(BuildContext context) {
    final sec = context.read<SecurityService>();
    final comms = context.read<CommunicationService>();
    final peers = sec.registeredUsers.where((u) => u.id != sec.currentUser?.id).toList();
    final groupNameCtrl = TextEditingController();
    final selectedIds = <String>{};
    bool isGroupMode = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surfaceElevated,
          title: Text(
            isGroupMode ? 'Create Group Chat' : 'New 1:1 / Group Chat',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('1:1 Direct', style: TextStyle(fontSize: 11)),
                        selected: !isGroupMode,
                        onSelected: (_) => setDialogState(() => isGroupMode = false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Group Chat', style: TextStyle(fontSize: 11)),
                        selected: isGroupMode,
                        onSelected: (_) => setDialogState(() => isGroupMode = true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (isGroupMode) ...[
                  TextField(
                    controller: groupNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Group Name',
                      hintText: 'e.g. Ward 14 Field Team',
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                if (peers.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'No other users/nodes registered yet. Add Exit Nodes in Admin Panel.',
                      style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: peers.length,
                      itemBuilder: (_, i) {
                        final peer = peers[i];
                        if (isGroupMode) {
                          final checked = selectedIds.contains(peer.id);
                          return CheckboxListTile(
                            dense: true,
                            value: checked,
                            title: Text(peer.name, style: const TextStyle(fontSize: 13)),
                            subtitle: Text('${peer.entity} • ${peer.accountType == UserAccountType.admin ? "ADMIN" : "EXIT NODE"}',
                                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                            onChanged: (val) {
                              setDialogState(() {
                                if (val == true) {
                                  selectedIds.add(peer.id);
                                } else {
                                  selectedIds.remove(peer.id);
                                }
                              });
                            },
                          );
                        }
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: AppTheme.primary.withValues(alpha: 0.2),
                            child: Text(peer.avatarInitials, style: const TextStyle(fontSize: 11, color: AppTheme.primaryLight)),
                          ),
                          title: Text(peer.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          subtitle: Text('${peer.entity} • ${peer.accountType == UserAccountType.admin ? "ADMIN" : "EXIT NODE"}',
                              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                          trailing: const Icon(Icons.chevron_right, size: 18, color: AppTheme.accentCyan),
                          onTap: () {
                            final room = comms.startDirectChat(peer);
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ChatDetailScreen(roomId: room.id)),
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
            ),
            if (isGroupMode)
              ElevatedButton(
                onPressed: () {
                  final name = groupNameCtrl.text.trim();
                  if (name.isEmpty || selectedIds.isEmpty) return;
                  final members = peers.where((p) => selectedIds.contains(p.id)).toList();
                  final room = comms.createGroupChat(name: name, members: members);
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ChatDetailScreen(roomId: room.id)),
                  );
                },
                child: const Text('Create Group'),
              ),
          ],
        ),
      ),
    );
  }
}
