import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/call_session.dart';
import '../services/communication_service.dart';
import '../services/security_service.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';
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
    final comms = context.watch<CommunicationService>();
    final incoming = comms.incomingCall;
    final c = ballotColorsOf(context);

    // Bottom nav screens (the actual tab contents)
    final tabScreens = <Widget>[
      const ChatListScreen(),
      const CallsTabScreen(),
      if (isAdmin) const SecureCameraScreen(),
      if (isAdmin) const LiveRadarScreen(),
      if (isAdmin) const AdminManagementScreen(),
      const SafetyVaultScreen(),
    ];

    return Scaffold(
      backgroundColor: c.background,
      body: IndexedStack(
        index: _currentIndex.clamp(0, tabScreens.length - 1),
        children: tabScreens,
      ),
      bottomNavigationBar: isAdmin
          ? BallotBottomNav6(
              currentIndex: _currentIndex,
              onTap: (index) => setState(() => _currentIndex = index),
            )
          : BallotBottomNav3(
              currentIndex: _currentIndex.clamp(0, 2),
              onTap: (index) => setState(() => _currentIndex = index),
            ),
      // Incoming call banner shown as an overlay when a call is active
      // (handled by home_navigation_screen's parent gatekeeper in main.dart)
    );
  }

  Widget _statusCard(String label, String value, String subtitle) {
    final c = ballotColorsOf(context);
    return Container(
      padding: const EdgeInsets.all(BallotSpace.gutterMd),
      decoration: BoxDecoration(
        color: c.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(BallotRadius.md),
        border: Border.all(color: c.outlineVariant, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.25,
              color: c.onSurfaceVariant,
              fontFamily: 'Lato',
            ),
          ),
          const SizedBox(height: BallotSpace.gutterXs),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Archivo',
              fontSize: 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: c.onSurface,
            ),
          ),
          const SizedBox(height: BallotSpace.gutterXs),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              fontFamily: 'Source Code Pro',
              color: c.onSecondaryContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _shellModule({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: BallotSpace.gutterSm),
      child: Material(
        color: ballotColorsOf(context).surfaceContainerLowest,
        borderRadius: BorderRadius.circular(BallotRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(BallotRadius.md),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(BallotSpace.gutterLg),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(BallotSpace.gutterMd),
                  decoration: BoxDecoration(
                    color: ballotColorsOf(context).primary.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: ballotColorsOf(context).primary, size: 22),
                ),
                const SizedBox(width: BallotSpace.gutterMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'Archivo',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: BallotSpace.gutterXs),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF43474E),
                          fontFamily: 'Lato',
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(BallotIcon.chevronRight, color: ballotColorsOf(context).onSurfaceVariant, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
