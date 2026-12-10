import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/communication_service.dart';
import '../services/hardware_access_service.dart';
import '../services/security_service.dart';
import '../models/chat_room.dart';
import '../models/chat_message.dart';
import '../models/user_profile.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';
import 'chat_detail_screen.dart';
import 'incident_report_dialog.dart';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  int _selectedFilterIndex = 0; // 0 = All, 1 = Precincts, 2 = Legal, 3 = HQ

  @override
  Widget build(BuildContext context) {
    final comms = context.watch<CommunicationService>();
    final hardware = context.watch<HardwareAccessService>();
    final sec = context.watch<SecurityService>();
    final rooms = comms.rooms;
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);

    final filteredRooms = rooms.where((room) {
      if (_selectedFilterIndex == 1) return room.type == RoomType.group;
      if (_selectedFilterIndex == 2) return room.type == RoomType.direct;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: c.background,
      appBar: BallotAppBar(
        leading: Icon(BallotIcon.shieldLock, color: c.primary, size: 22),
        title: 'Encrypted Comms',
        subtitle: 'SIGNAL E2EE · ONLINE',
        actions: [
          IconButton(
            icon: Icon(BallotIcon.editSquare, color: c.primary, size: 22),
            tooltip: 'New 1:1 or Group Chat',
            onPressed: () => _showNewChatDialog(context),
          ),
          IconButton(
            icon: Icon(Icons.add_alert_rounded, color: c.error, size: 22),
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
          // SOS Panic Banner
          Container(
            width: double.infinity,
            color: c.errorContainer,
            padding: const EdgeInsets.all(BallotSpace.gutterMd),
            child: Row(
              children: [
                Icon(BallotIcon.emergencyShare, size: 22, color: c.error),
                const SizedBox(width: BallotSpace.gutterSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'SOS Active · Precinct-09',
                        style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600, color: c.onErrorContainer),
                      ),
                      Text(
                        '14:19 UTC · Ballot Tamper Report',
                        style: t.monoSm.copyWith(fontSize: 11, color: c.onErrorContainer),
                      ),
                    ],
                  ),
                ),
                BallotPrimaryButton(
                  onPressed: () {},
                  child: const Text('Inspect'),
                ),
              ],
            ),
          ),

          // Channel Filters
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BallotSpace.pageMargin, vertical: BallotSpace.gutterSm),
            child: Row(
              children: [
                BallotFilterChip(
                  label: 'All (${rooms.length})',
                  selected: _selectedFilterIndex == 0,
                  onTap: () => setState(() => _selectedFilterIndex = 0),
                ),
                const SizedBox(width: BallotSpace.gutterXs),
                BallotFilterChip(
                  label: 'Precincts',
                  selected: _selectedFilterIndex == 1,
                  onTap: () => setState(() => _selectedFilterIndex = 1),
                ),
                const SizedBox(width: BallotSpace.gutterXs),
                BallotFilterChip(
                  label: 'Legal',
                  selected: _selectedFilterIndex == 2,
                  onTap: () => setState(() => _selectedFilterIndex = 2),
                ),
                const SizedBox(width: BallotSpace.gutterXs),
                BallotFilterChip(
                  label: 'HQ',
                  selected: _selectedFilterIndex == 3,
                  onTap: () => setState(() => _selectedFilterIndex = 3),
                ),
              ],
            ),
          ),

          // Room List
          Expanded(
            child: filteredRooms.isEmpty
                ? Center(
                    child: Text(
                      'No communications active.\nData may have been sanitized/zeroized.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
                    ),
                  )
                : ListView.separated(
                    itemCount: filteredRooms.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: c.outlineVariant),
                    itemBuilder: (context, index) {
                      final room = filteredRooms[index];
                      final lastMsg = room.lastMessage;
                      final timeStr = lastMsg != null ? DateFormat('HH:mm').format(lastMsg.timestamp) : '';
                      final isGroup = room.type == RoomType.group;

                      return BallotRoomListItem(
                        avatar: isGroup
                            ? Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: c.primary.withOpacity(0.15),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c.primary.withOpacity(0.5), width: 1),
                                ),
                                child: const Icon(Icons.groups_outlined, color: Color(0xFFABC8F4), size: 20),
                              )
                            : CircleAvatar(
                                radius: 20,
                                backgroundColor: c.surfaceContainerLow,
                                child: Text(
                                  room.participants.isNotEmpty ? room.participants.first.avatarInitials : 'EC',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF3FB950), fontSize: 16),
                                ),
                              ),
                        title: room.name,
                        subtitle: _getLastMessagePreview(lastMsg),
                        time: timeStr,
                        unreadCount: room.unreadCount,
                        onTap: () {
                          context.read<CommunicationService>().markRoomAsRead(room.id);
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
      floatingActionButton: BallotPrimaryButton(
        onPressed: () => _showNewChannelDialog(context),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline, size: 20),
            SizedBox(width: 8),
            Text('New Group'),
          ],
        ),
      ),
      bottomNavigationBar: BallotBottomNav3(
        currentIndex: 0,
        onTap: (index) {},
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
        backgroundColor: ballotColorsOf(context).surface,
        title: const Text('Create Observer Room', style: TextStyle(fontSize: 15)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Create a newly keyed, multi-party channel for polling observers and legal teams.',
              style: TextStyle(color: Color(0xFF43474E), fontSize: 12),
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
            child: const Text('Cancel', style: TextStyle(fontSize: 11)),
            onPressed: () => Navigator.pop(ctx),
          ),
          BallotPrimaryButton(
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
            child: const Text('Create Channel'),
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
          backgroundColor: ballotColorsOf(context).surfaceElevated,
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
                      child: FilterChip(
                        label: const Text('1:1 Direct', style: TextStyle(fontSize: 11)),
                        selected: !isGroupMode,
                        onSelected: (_) => setDialogState(() => isGroupMode = false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilterChip(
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
                      style: TextStyle(color: Color(0xFF6E7681), fontSize: 12),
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
                            subtitle: Text('${peer.entity} • ${peer.accountType.toString().split('.').last.toUpperCase()}',
                                style: const TextStyle(fontSize: 11, color: Color(0xFF6E7681))),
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
                            backgroundColor: const Color(0xFF2EA043).withValues(alpha: 0.2),
                            child: Text(peer.avatarInitials, style: const TextStyle(fontSize: 11, color: Color(0xFF3FB950))),
                          ),
                          title: Text(peer.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          subtitle: Text('${peer.entity} • ${peer.accountType.toString().split('.').last.toUpperCase()}',
                              style: const TextStyle(fontSize: 11, color: Color(0xFF6E7681))),
                          trailing: const Icon(Icons.chevron_right, size: 18, color: Color(0xFF58A6FF)),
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
              child: const Text('Cancel', style: TextStyle(fontSize: 11)),
            ),
            if (isGroupMode)
              BallotPrimaryButton(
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
