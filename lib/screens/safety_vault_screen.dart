import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_profile.dart';
import '../services/security_service.dart';
import '../services/communication_service.dart';
import '../services/enterprise_policy_service.dart';
import '../services/hardware_access_service.dart';
import '../services/mock_data_service.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';
import 'admin_management_screen.dart';

class SafetyVaultScreen extends StatefulWidget {
  const SafetyVaultScreen({super.key});

  @override
  State<SafetyVaultScreen> createState() => _SafetyVaultScreenState();
}

class _SafetyVaultScreenState extends State<SafetyVaultScreen> {
  bool _bgLock = true;

  @override
  Widget build(BuildContext context) {
    final sec = context.watch<SecurityService>();
    final hardware = context.watch<HardwareAccessService>();
    final policy = context.watch<EnterprisePolicyService>().policy;
    final user = sec.currentUser ?? MockDataService.currentUser;
    final c = ballotColorsOf(context);
    final t = ballotTextOf(context, c.onSurface);

    return Scaffold(
      backgroundColor: c.background,
      appBar: BallotAppBar(
        leading: Icon(BallotIcon.verifiedUser, color: c.primary, size: 22),
        title: 'Safety Vault',
        subtitle: 'KEYSTORE ARMED',
        actions: [
          BallotBadge(
            leading: Icon(BallotIcon.lock, size: 16, color: c.onSecondaryContainer),
            label: 'Verified',
          ),
          const SizedBox(width: BallotSpace.gutterSm),
          IconButton(
            icon: Icon(Icons.switch_account, color: c.primary, size: 22),
            tooltip: 'Switch User Account',
            onPressed: () {
              sec.switchUserLock();
            },
          ),
          IconButton(
            icon: Icon(BallotIcon.lock, color: c.primary, size: 22),
            tooltip: 'Lock App Immediately',
            onPressed: () {
              sec.lockApp();
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(BallotSpace.pageMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Security Status Card
            Container(
              padding: const EdgeInsets.all(BallotSpace.gutterLg),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [c.surfaceElevated, c.surface],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(BallotRadius.md),
                border: Border.all(color: c.primary.withOpacity(0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SecurityBadge(
                        label: 'PROTOCOL: DOUBLE RATCHET E2EE',
                        icon: Icons.shield,
                        color: Color(0xFF3FB950),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: sec.isProvisioned ? c.primary.withOpacity(0.15) : c.warning.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(BallotRadius.sm),
                        ),
                        child: Text(
                          sec.isProvisioned ? 'STATUS: VERIFIED' : 'STATUS: NOT PROVISIONED',
                          style: TextStyle(
                            color: sec.isProvisioned ? const Color(0xFF3FB950) : c.warning,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: BallotSpace.gutterMd),
                  Text(
                    'Identity: ${user.name}',
                    style: const TextStyle(color: Color(0xFFF0F6FC), fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Entity: ${user.entity} • Role: ${sec.isAdmin ? "ADMIN USER" : "EXIT NODE USER"}',
                    style: const TextStyle(color: Color(0xFF8B949E), fontSize: 12),
                  ),
                  const SizedBox(height: BallotSpace.gutterMd),
                  const Text(
                    'YOUR CRYPTOGRAPHIC SAFETY NUMBER (FINGERPRINT):',
                    style: TextStyle(color: Color(0xFF8B949E), fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: BallotSpace.gutterXs),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(BallotRadius.sm),
                      border: Border.all(color: c.surfaceBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.fingerprint, color: Color(0xFF58A6FF), size: 16),
                        const SizedBox(width: 6),
                        Text(
                          user.safetyNumber,
                          style: const TextStyle(color: Color(0xFF58A6FF), fontSize: 12, fontFamily: 'monospace', letterSpacing: 1),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy, color: Color(0xFF58A6FF), size: 16),
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Safety number copied')),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: BallotSpace.gutterLg),

            // Admin entry card
            if (sec.isAdmin) ...[
              Card(
                color: c.surfaceElevated,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BallotRadius.md),
                  side: BorderSide(color: c.primary, width: 1.5),
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.primary.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.admin_panel_settings, color: Color(0xFF58A6FF)),
                  ),
                  title: const Text(
                    'Organization MDM & Admin Console',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFFF0F6FC)),
                  ),
                  subtitle: const Text(
                    'Manage Exit Node users, remote camera/mic access, feature toggles, and fleet monitoring.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF8B949E)),
                  ),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Color(0xFF58A6FF)),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AdminManagementScreen()),
                    );
                  },
                ),
              ),
              const SizedBox(height: BallotSpace.gutterLg),
            ],

            // Duress & surveillance countermeasures section
            Card(
              color: c.surfaceContainerLowest,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(BallotRadius.md),
                side: BorderSide(color: c.surfaceBorder),
              ),
              child: ListTile(
                leading: const Icon(Icons.calculate_outlined, color: Color(0xFFD29922)),
                title: const Text('Duress PIN (Plausible Deniability)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text(
                  'If forced to unlock by authorities or hostile actors, typing Duress PIN opens a working Decoy Calculator.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF8B949E)),
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.warning.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(BallotRadius.sm),
                  ),
                  child: Text(
                    sec.isProvisioned ? 'CONFIGURED' : 'UNSET',
                    style: const TextStyle(color: Color(0xFFD29922), fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
                onTap: () {
                  _showDuressInfo(context);
                },
              ),
            ),

            const SizedBox(height: BallotSpace.gutterLg),

            // Admin-Controlled Safety Toggles
            Text(
              'Admin-Controlled Safety Toggles',
              style: TextStyle(
                fontFamily: 'Archivo',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.onSurface,
              ),
            ),
            const SizedBox(height: BallotSpace.gutterMd),
            BallotToggleRow(
              title: 'Hardware Screenshot Block',
              subtitle: 'Enforced by HQ Admin · Read-only',
              value: sec.screenSecurityEnabled,
              onChanged: (val) => sec.toggleScreenSecurity(val),
              enabled: false,
            ),
            const SizedBox(height: BallotSpace.gutterSm),
            BallotToggleRow(
              title: 'Remote Wipe Authorization',
              subtitle: 'Enforced by HQ Admin · Read-only',
              value: true,
              onChanged: (_) {},
              enabled: false,
            ),
            const SizedBox(height: BallotSpace.gutterSm),
            BallotToggleRow(
              title: 'Auto-Lock on Background',
              subtitle: 'Requires PIN after 30s inactive',
              value: _bgLock,
              onChanged: (val) => setState(() => _bgLock = val),
            ),

            const SizedBox(height: BallotSpace.gutterLg),

            // Hardware Permission Audit
            Text(
              'HARDWARE PERMISSION AUDIT',
              style: TextStyle(
                color: c.onSurfaceVariant,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: BallotSpace.gutterMd),
            ...[
              _permissionTile(
                icon: Icons.camera_alt,
                title: 'Camera Access',
                status: !policy.isCameraEnabled
                    ? 'BLOCKED BY ADMIN'
                    : hardware.isCameraActive
                        ? 'LIVE STREAMING TO HQ'
                        : (hardware.cameraPermission == PermissionStatus.granted
                            ? 'Standby (Allowed by Admin)'
                            : 'Denied'),
                isGranted: policy.isCameraEnabled && hardware.cameraPermission == PermissionStatus.granted,
              ),
              _permissionTile(
                icon: Icons.mic,
                title: 'Microphone Access',
                status: !policy.isMicEnabled
                    ? 'BLOCKED BY ADMIN'
                    : hardware.isMicActive
                        ? 'HOT-MIC ON (Streaming to HQ)'
                        : (hardware.micPermission == PermissionStatus.granted
                            ? 'Mic OFF (Allowed by Admin)'
                            : 'Denied'),
                isGranted: policy.isMicEnabled && hardware.micPermission == PermissionStatus.granted,
              ),
              _permissionTile(
                icon: Icons.location_on,
                title: 'GPS Location',
                status: !policy.isLocationEnabled
                    ? 'SUSPENDED BY ADMIN'
                    : hardware.isLocationBroadcasting
                        ? 'LIVE GPS ACTIVE (Broadcasting to HQ)'
                        : (hardware.locationPermission == PermissionStatus.granted
                            ? 'GPS Standby (Allowed by Admin)'
                            : 'Denied'),
                isGranted: policy.isLocationEnabled && hardware.locationPermission == PermissionStatus.granted,
              ),
            ],

            const SizedBox(height: BallotSpace.gutterLg),

            // Isolated Destructive Action: Panic Zeroize
            Container(
              padding: const EdgeInsets.all(BallotSpace.gutterLg),
              decoration: BoxDecoration(
                color: c.error.withOpacity(0.12),
                borderRadius: BorderRadius.circular(BallotRadius.md),
                border: Border.all(color: c.error.withOpacity(0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.dangerous, color: c.error, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        'EMERGENCY PANIC ZEROIZE',
                        style: TextStyle(color: c.error, fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: BallotSpace.gutterXs),
                  const Text(
                    'Immediately shreds all local keys, call logs, and cached evidence. Irreversible.',
                    style: TextStyle(color: Color(0xFF8B949E), fontSize: 11),
                  ),
                  const SizedBox(height: BallotSpace.gutterMd),
                  SizedBox(
                    width: double.infinity,
                    child: BallotDestructiveButton(
                      onPressed: () => _confirmPanicWipe(context),
                      child: const Text('PANIC ZEROIZE'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BallotBottomNav3(
        currentIndex: 2,
        onTap: (index) {},
      ),
    );
  }

  Widget _permissionTile({
    required IconData icon,
    required String title,
    required String status,
    required bool isGranted,
  }) {
    final c = ballotColorsOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: BallotSpace.gutterSm),
      padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterMd, vertical: BallotSpace.gutterMd),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(BallotRadius.md),
        border: Border.all(color: c.surfaceBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: isGranted ? c.primary : c.error, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFFF0F6FC))),
                Text(status, style: TextStyle(color: isGranted ? const Color(0xFF3FB950) : c.error, fontSize: 11)),
              ],
            ),
          ),
          Icon(isGranted ? Icons.check_circle : Icons.cancel, color: isGranted ? c.primary : c.error, size: 18),
        ],
      ),
    );
  }

  void _showDuressInfo(BuildContext context) {
    final c = ballotColorsOf(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: const Text('Duress Mode Instructions'),
        content: const Text(
          'During elections, field monitors may be questioned or detained at unauthorized checkpoints.\n\n'
          '• If compelled to unlock your device: Enter your configured Duress PIN.\n'
          '• The app instantly transforms into a normal functioning calculator with no evidence of political or observer activity.\n'
          '• To return to ElectGuard, long-press the v2.4.1 version text in the calculator header.',
          style: TextStyle(color: Color(0xFF8B949E), fontSize: 13),
        ),
        actions: [
          BallotPrimaryButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _confirmPanicWipe(BuildContext context) {
    final c = ballotColorsOf(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: const Text('Confirm Emergency Zeroize?'),
        content: const Text(
          'WARNING: All secret keys, observer messages, audio notes, and evidence photos will be permanently deleted and shredded from device flash memory.',
          style: TextStyle(color: Color(0xFFF85149), fontSize: 13),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(fontSize: 11)),
            onPressed: () => Navigator.pop(ctx),
          ),
          BallotDestructiveButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<SecurityService>().executePanicWipe();
              context.read<CommunicationService>().wipeAllData();
            },
            child: const Text('CONFIRM AND WIPE'),
          ),
        ],
      ),
    );
  }
}
