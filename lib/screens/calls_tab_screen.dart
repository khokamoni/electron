import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/communication_service.dart';
import '../services/security_service.dart';
import '../models/chat_room.dart';
import '../models/call_session.dart';
import '../models/user_profile.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';
import 'call_screen.dart';
import 'group_call_screen.dart';

class CallsTabScreen extends StatefulWidget {
  const CallsTabScreen({super.key});

  @override
  State<CallsTabScreen> createState() => _CallsTabScreenState();
}

class _CallsTabScreenState extends State<CallsTabScreen> {
  int _selectedTab = 0; // 0 = All, 1 = Conferences, 2 = Audit

  @override
  Widget build(BuildContext context) {
    final comms = context.watch<CommunicationService>();
    final sec = context.watch<SecurityService>();
    final registeredPeers = sec.registeredUsers.where((u) => u.id != sec.currentUser?.id).toList();
    final groups = comms.rooms.where((r) => r.type == RoomType.group).toList();
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);

    return Scaffold(
      backgroundColor: c.background,
      appBar: BallotAppBar(
        leading: Icon(BallotIcon.shieldLock, color: c.primary, size: 22),
        title: 'Encrypted Calls',
        subtitle: 'ZRTP · E2EE ACTIVE',
        actions: [
          BallotIconButton(
            icon: Icons.group_add,
            iconColor: c.primary,
            onPressed: () {},
            size: 40,
            iconSize: 22,
          ),
        ],
      ),
      body: Column(
        children: [
          // Segmented Filter
          Container(
            margin: const EdgeInsets.all(BallotSpace.pageMargin),
            decoration: BoxDecoration(
              color: c.surfaceContainerLow,
              borderRadius: BorderRadius.circular(BallotRadius.sm),
              border: Border.all(color: c.outlineVariant, width: 1),
            ),
            child: Row(
              children: [
                _tabButton('All', 0, c, t),
                _tabButton('Conferences', 1, c, t),
                _tabButton('Audit Log', 2, c, t),
              ],
            ),
          ),

          const SizedBox(height: BallotSpace.gutterLg),

          // Panel content based on selected tab
          Expanded(
            child: IndexedStack(
              index: _selectedTab,
              children: [
                _buildAllPanel(comms, sec, groups, registeredPeers, c, t),
                _buildConferencesPanel(comms, groups, c, t),
                _buildAuditPanel(comms, c, t),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BallotBottomNav3(
        currentIndex: 1,
        onTap: (index) {},
      ),
    );
  }

  Widget _tabButton(String label, int tabIndex, Color c, BallotTextTheme t) {
    final isSelected = _selectedTab == tabIndex;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = tabIndex),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: BallotSpace.gutterSm),
          decoration: BoxDecoration(
            color: isSelected ? c.primary : null,
            borderRadius: BorderRadius.circular(BallotRadius.sm),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: t.labelMd.copyWith(
              color: isSelected ? c.onPrimary : c.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAllPanel(CommunicationService comms, SecurityService sec, List<ChatRoom> groups, List<UserProfile> peers, Color c, BallotTextTheme t) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(BallotSpace.pageMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Active Group Conferences
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Active Group Conferences',
                style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600, color: c.onSurface),
              ),
              BallotBadge(
                leading: const Icon(Icons.verified_user, size: 16, color: Color(0xFFA2D1B5)),
                label: '1 Live',
              ),
            ],
          ),
          const SizedBox(height: BallotSpace.gutterMd),
          ...groups.map((group) => BallotCard(
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterLg, vertical: BallotSpace.gutterMd),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.primary.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.groups, color: Color(0xFF58A6FF)),
                  ),
                  title: Text(group.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  subtitle: Text(
                    '${group.participants.length} Encrypted Participants',
                    style: const TextStyle(color: Color(0xFF8B949E), fontSize: 12),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BallotIconButton(
                        icon: Icons.call,
                        iconColor: const Color(0xFF3FB950),
                        onPressed: () {
                          comms.startGroupCall(room: group, type: CallType.voice);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupCallScreen()));
                        },
                        size: 40,
                        iconSize: 20,
                      ),
                      const SizedBox(width: BallotSpace.gutterXs),
                      BallotIconButton(
                        icon: Icons.videocam,
                        iconColor: const Color(0xFF58A6FF),
                        onPressed: () {
                          comms.startGroupCall(room: group, type: CallType.video);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupCallScreen()));
                        },
                        size: 40,
                        iconSize: 22,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )).toList(),

          const SizedBox(height: BallotSpace.gutterLg),

          // Direct Observer & Legal Contacts
          Text(
            'Direct Observer & Legal Contacts',
            style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600, color: c.onSurface),
          ),
          const SizedBox(height: BallotSpace.gutterMd),
          ...peers.map((peer) => BallotContactListItem(
            avatar: CircleAvatar(
              radius: 20,
              backgroundColor: c.surfaceContainerLow,
              child: Text(peer.avatarInitials, style: const TextStyle(fontSize: 13, color: Color(0xFF3FB950), fontWeight: FontWeight.bold)),
            ),
            name: peer.name,
            subtitle: '${peer.entity} • ${peer.accountType.toString().split('.').last.toUpperCase()}',
            onVoice: () {
              comms.startOneOnOneCall(recipient: peer, type: CallType.voice);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const CallScreen()));
            },
            onVideo: () {
              comms.startOneOnOneCall(recipient: peer, type: CallType.video);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const CallScreen()));
            },
          )).toList(),
        ],
      ),
    );
  }

  Widget _buildConferencesPanel(CommunicationService comms, List<ChatRoom> groups, Color c, BallotTextTheme t) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(BallotSpace.pageMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (groups.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Text('No active conferences.', style: TextStyle(color: Color(0xFF8B949E), fontSize: 13)),
              ),
              )
          else
            ...groups.map((group) => BallotCard(
              child: Column(
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterLg, vertical: BallotSpace.gutterMd),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: c.primary.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.hub, color: Color(0xFF58A6FF)),
                    ),
                    title: Text(group.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: const Text(
                      'Live rapid-response channel for polling-site access and ballot chain-of-custody incidents.',
                      style: TextStyle(color: Color(0xFF8B949E), fontSize: 12),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('E2EE MESH', style: const TextStyle(color: Color(0xFF8B949E), fontSize: 11, fontFamily: 'monospace')),
                        const SizedBox(width: BallotSpace.gutterSm),
                        BallotPrimaryButton(
                          onPressed: () {
                            comms.startGroupCall(room: group, type: CallType.voice);
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const GroupCallScreen()));
                          },
                          child: const Text('Join Conference'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )).toList(),
        ],
      ),
    );
  }

  Widget _buildAuditPanel(CommunicationService comms, Color c, BallotTextTheme t) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(BallotSpace.pageMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Call Security Audit Log',
            style: t.titleMd.copyWith(fontFamily: 'Archivo', fontWeight: FontWeight.w600, color: c.onSurface),
          ),
          const SizedBox(height: BallotSpace.gutterMd),
          ...comms.callHistory.map((call) => BallotAuditListItem(
            title: call.title,
            subtitle: '${call.isGroup ? (call.type == CallType.video ? 'Group Video' : 'Group Voice') : (call.type == CallType.video ? 'Video Call' : 'Voice Call')} · ${call.durationSeconds}s',
            trailingIcon: Icons.verified_user,
            trailingColor: c.primary,
          )).toList(),
          if (comms.callHistory.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Text('No call history recorded.', style: TextStyle(color: Color(0xFF8B949E), fontSize: 13)),
              ),
              ),
        ],
      ),
    );
  }
}
