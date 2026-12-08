import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/call_session.dart';
import '../services/communication_service.dart';
import '../services/security_service.dart';
import '../theme/app_theme.dart';
import 'call_screen.dart';
import 'chat_list_screen.dart';
import 'calls_tab_screen.dart';
import 'group_call_screen.dart';
import 'secure_camera_screen.dart';
import 'live_radar_screen.dart';
import 'admin_management_screen.dart';
import 'safety_vault_screen.dart';

class HomeNavigationScreen extends StatefulWidget {
  const HomeNavigationScreen({super.key});

  @override
  State<HomeNavigationScreen> createState() => _HomeNavigationScreenState();
}

class _HomeNavigationScreenState extends State<HomeNavigationScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<SecurityService>().isAdmin;

    // Exit Node users only access Comms (chat, voice, calls), Calls (voice/video/group), and basic Vault.
    // Camera, Radar/GPS monitoring, and Admin Portal are restricted to Admin users.
    final screens = <Widget>[
      const ChatListScreen(),
      const CallsTabScreen(),
      if (isAdmin) const SecureCameraScreen(),
      if (isAdmin) const LiveRadarScreen(),
      if (isAdmin) const AdminManagementScreen(),
      const SafetyVaultScreen(),
    ];

    final navItems = <BottomNavigationBarItem>[
      const BottomNavigationBarItem(
        icon: Icon(Icons.chat_bubble_outline),
        activeIcon: Icon(Icons.chat_bubble),
        label: 'Comms',
      ),
      const BottomNavigationBarItem(
        icon: Icon(Icons.call_outlined),
        activeIcon: Icon(Icons.call),
        label: 'Calls',
      ),
      if (isAdmin)
        const BottomNavigationBarItem(
          icon: Icon(Icons.camera_alt_outlined),
          activeIcon: Icon(Icons.camera_alt),
          label: 'Camera',
        ),
      if (isAdmin)
        const BottomNavigationBarItem(
          icon: Icon(Icons.radar_outlined),
          activeIcon: Icon(Icons.radar),
          label: 'Radar/GPS',
        ),
      if (isAdmin)
        const BottomNavigationBarItem(
          icon: Icon(Icons.admin_panel_settings_outlined),
          activeIcon: Icon(Icons.admin_panel_settings),
          label: 'Admin',
        ),
      const BottomNavigationBarItem(
        icon: Icon(Icons.shield_outlined),
        activeIcon: Icon(Icons.shield),
        label: 'Vault',
      ),
    ];

    final safeIndex = _currentIndex.clamp(0, screens.length - 1);
    final comms = context.watch<CommunicationService>();
    final incoming = comms.incomingCall;

    return Scaffold(
      body: Column(
        children: [
          if (incoming != null)
            SafeArea(
              bottom: false,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                color: AppTheme.primary.withValues(alpha: 0.95),
                child: Row(
                  children: [
                    Icon(
                      incoming.callType == CallType.video ? Icons.videocam : Icons.call,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            incoming.isGroup ? 'INCOMING GROUP CALL' : 'INCOMING ${incoming.callType == CallType.video ? "VIDEO" : "AUDIO"} CALL',
                            style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            incoming.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => comms.declineIncomingCall(),
                      child: const Text('Decline', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ),
                    const SizedBox(width: 4),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: Size.zero,
                      ),
                      onPressed: () {
                        final isGroup = incoming.isGroup;
                        comms.acceptIncomingCall();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => isGroup ? const GroupCallScreen() : const CallScreen(),
                          ),
                        );
                      },
                      child: const Text('Accept', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: safeIndex,
              children: screens,
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: safeIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: AppTheme.surface,
        selectedItemColor: AppTheme.accentCyan,
        unselectedItemColor: AppTheme.textMuted,
        selectedFontSize: 11,
        unselectedFontSize: 10,
        items: navItems,
      ),
    );
  }
}
