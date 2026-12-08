import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/enterprise_policy.dart';
import '../models/user_profile.dart';
import '../services/security_service.dart';
import '../services/communication_service.dart';
import '../services/enterprise_policy_service.dart';
import '../services/hardware_access_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import '../widgets/security_badge.dart';
import 'admin_management_screen.dart';

class SafetyVaultScreen extends StatelessWidget {
  const SafetyVaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sec = context.watch<SecurityService>();
    final hardware = context.watch<HardwareAccessService>();
    final policy = context.watch<EnterprisePolicyService>().policy;
    final user = sec.currentUser ?? MockDataService.currentUser;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _buildAppBar(context, sec),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: AppTheme.paddingScreen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Security Status Card with gradient and subtle animation
                _buildSecurityStatusCard(context, sec, policy, user),

                const SizedBox(height: 18),

                // Organization Device Administration Entry (Admin Role Only)
                if (sec.isAdmin) ...[
                  _buildAdminEntryCard(context, sec),

                  const SizedBox(height: 18),
                ],

                // Pinned Safety Features for Election
                _buildDuressSection(context, sec),

                // Admin-managed Safety Controls (Admin only; Exit Nodes are controlled per-device from HQ)
                if (sec.isAdmin) ...[
                  _buildAdminSafetyControls(context, sec, policy),
                ] else ...[
                  _buildExitNodeSafetySummary(context, sec, policy),
                ],

                const SizedBox(height: 16),

                // Hardware Permission Audit
                _buildHardwareAuditSection(context, sec, hardware, policy),

                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  AppBar _buildAppBar(BuildContext context, SecurityService sec) {
    return AppBar(
      title: const Text('SAFETY & CIPHER VAULT'),
      actions: [
        IconButton(
          tooltip: 'Switch User Account',
          icon: const Icon(Icons.switch_account_outlined, color: AppTheme.accentCyan, size: 20),
          onPressed: () {
            sec.switchUserLock();
          },
        ),
        IconButton(
          tooltip: 'Lock App Immediately',
          icon: const Icon(Icons.lock, color: AppTheme.primaryLight, size: 20),
          onPressed: () {
            sec.lockApp();
          },
        ),
      ],
    );
  }

  // Security Status Card - enhanced with better typography and gradient
  Widget _buildSecurityStatusCard(
      BuildContext context,
      SecurityService sec,
      EnterprisePolicy policy,
      UserProfile user,
      ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.surfaceElevated, AppTheme.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SecurityBadge(
                label: 'PROTOCOL: DOUBLE RATCHET E2EE',
                icon: Icons.shield,
                color: AppTheme.primaryLight,
              ),
              // Status pill - verified/paused
              Tooltip(
                message: sec.isProvisioned ? 'Provisioned and active' : 'Not yet provisioned',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: sec.isProvisioned ? AppTheme.primary.withValues(alpha: 0.15) : AppTheme.warning.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    sec.isProvisioned ? 'STATUS: VERIFIED' : 'STATUS: NOT PROVISIONED',
                    style: TextStyle(
                      color: sec.isProvisioned ? AppTheme.primaryLight : AppTheme.warning,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Identity: ${user.name}',
            style: const TextStyle(color: AppTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          Text(
            'Entity: ${user.entity} • Role: ${sec.isAdmin ? "ADMIN USER" : "EXIT NODE USER"}',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 12),
          const Text(
            'YOUR CRYPTOGRAPHIC SAFETY NUMBER (FINGERPRINT):',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppTheme.surfaceBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.fingerprint, color: AppTheme.accentCyan, size: 16),
                const SizedBox(width: 6),
                Text(
                  user.safetyNumber,
                  style: const TextStyle(color: AppTheme.accentCyan, fontSize: 12, fontFamily: 'monospace', letterSpacing: 1),
                ),
                Tooltip(
                  message: 'Copy safety number',
                  child: IconButton(
                    icon: const Icon(Icons.copy, color: AppTheme.accentCyan, size: 16),
                    onPressed: () {
                      // Copy to clipboard - would use Clipboard.setData in implementation
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Safety number copied')),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Admin entry card - shows when admin is logged in
  Widget _buildAdminEntryCard(BuildContext context, SecurityService sec) {
    return Card(
      color: AppTheme.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: const BorderSide(color: AppTheme.accentCyan, width: 1.5),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.accentCyan.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.admin_panel_settings, color: AppTheme.accentCyan),
        ),
        title: const Text(
          'Organization MDM & Admin Console',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textPrimary),
        ),
        subtitle: const Text(
          'Manage Exit Node users, remote camera/mic access, feature toggles, and fleet monitoring.',
          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppTheme.accentCyan),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminManagementScreen()),
          );
        },
      ),
    );
  }

  // Duress & surveillance countermeasures section
  Widget _buildDuressSection(BuildContext context, SecurityService sec) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.calculate_outlined, color: AppTheme.warning),
        title: const Text('Duress PIN (Plausible Deniability)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: const Text(
          'If forced to unlock by authorities or hostile actors, typing Duress PIN opens a working Decoy Calculator.',
          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.warning.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            sec.isProvisioned ? 'CONFIGURED' : 'UNSET',
            style: const TextStyle(color: AppTheme.warning, fontWeight: FontWeight.bold, fontSize: 11),
          ),
        ),
        onTap: () {
          _showDuressInfo(context);
        },
      ),
    );
  }

  // Admin-managed safety controls
  Widget _buildAdminSafetyControls(
      BuildContext context,
      SecurityService sec,
      EnterprisePolicy policy,
      ) {
    return Card(
      child: Column(
        children: [
          // Screen Capture & Screenshot Blocker (FLAG_SECURE)
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.no_photography_outlined, color: AppTheme.accentCyan),
              title: const Text('Anti-Screenshot & Recording Shield', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: const Text('Blocks OS screenshots and blurs app switcher window to prevent background capture.', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
              value: sec.screenSecurityEnabled,
              activeColor: AppTheme.accentCyan,
              onChanged: (val) => sec.toggleScreenSecurity(val),
            ),
          ),

          // Biometric Fingerprint Lock
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.fingerprint, color: AppTheme.primaryLight),
              title: const Text('Biometric Authentication', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: const Text('Unlock with Fingerprint or Face ID when app loses focus.', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
              value: sec.biometricEnabled,
              activeColor: AppTheme.primaryLight,
              onChanged: (val) => sec.toggleBiometrics(val),
            ),
          ),

          const SizedBox(height: 16),

          // Global Disappearing Messages
          const Text(
            'DATA RETENTION & EPHEMERAL SHREDDER',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),

          Card(
            child: ListTile(
              leading: const Icon(Icons.auto_delete_outlined, color: AppTheme.accentCyan),
              title: const Text('Global Disappearing Messages', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: Text(
                'Default auto-shred timer: ${_formatSeconds(sec.globalDisappearingTimerSeconds)}',
                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
              trailing: DropdownButton<int>(
                value: sec.globalDisappearingTimerSeconds,
                dropdownColor: AppTheme.surfaceElevated,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 30, child: Text('30 sec', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 300, child: Text('5 min', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 3600, child: Text('1 hour', style: TextStyle(fontSize: 12))),
                  DropdownMenuItem(value: 86400, child: Text('24 hours', style: TextStyle(fontSize: 12))),
                ],
                onChanged: (val) {
                  if (val != null) sec.setGlobalDisappearingTimer(val);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Exit node managed safety summary (read-only)
  Widget _buildExitNodeSafetySummary(
      BuildContext context,
      SecurityService sec,
      EnterprisePolicy policy,
      ) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.admin_panel_settings_outlined, color: AppTheme.accentCyan),
        title: const Text('HQ Managed Safety Policy', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        subtitle: Text(
          'Anti-Screenshot: ${sec.screenSecurityEnabled ? "ON" : "OFF"} • '
          'Biometrics: ${sec.biometricEnabled ? "ON" : "OFF"} • '
          'Voice: ${policy.isVoiceCallingEnabled ? "ON" : "OFF"} • '
          'Video: ${policy.isVideoCallingEnabled ? "ON" : "OFF"} • '
          'Group Chat: ${policy.isGroupChatEnabled ? "ON" : "OFF"} • '
          'Auto-Shred: ${_formatSeconds(sec.globalDisappearingTimerSeconds)}',
          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
      ),
    );
  }

  // Hardware Permission Audit section
  Widget _buildHardwareAuditSection(
      BuildContext context,
      SecurityService sec,
      HardwareAccessService hardware,
      EnterprisePolicy policy,
      ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'HARDWARE ACCESS AUDIT',
          style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8),
        ),
        const SizedBox(height: 8),

        // Permission tiles with better status indicators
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
          title: 'Location / GPS Access',
          status: !policy.isLocationEnabled
              ? 'SUSPENDED BY ADMIN'
              : hardware.isLocationBroadcasting
                  ? 'LIVE GPS ACTIVE (Broadcasting to HQ)'
                  : (hardware.locationPermission == PermissionStatus.granted
                      ? 'GPS Standby (Allowed by Admin)'
                      : 'Denied'),
          isGranted: policy.isLocationEnabled && hardware.locationPermission == PermissionStatus.granted,
        ),

        const SizedBox(height: 24),

        // Panic Wipe Button - prominent but distinct
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.danger.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.danger.withValues(alpha: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.dangerous, color: AppTheme.danger, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'EMERGENCY PANIC ZEROIZE',
                    style: TextStyle(color: AppTheme.danger, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Instantly and permanently overwrites cryptographic keys, deletes all chat logs, media, contacts, and resets local database to zero. Use when facing imminent seizure.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.danger,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () => _confirmPanicWipe(context),
                  child: const Text(
                    'EXECUTE ZERO-TRACE WIPE NOW',
                    style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 0.8),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Permission tile widget
  Widget _permissionTile({
    required IconData icon,
    required String title,
    required String status,
    required bool isGranted,
    }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: isGranted ? AppTheme.primaryLight : AppTheme.danger, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppTheme.textPrimary)),
                Text(status, style: TextStyle(color: isGranted ? AppTheme.primaryLight : AppTheme.danger, fontSize: 11)),
              ],
            ),
          ),
          Icon(isGranted ? Icons.check_circle : Icons.cancel, color: isGranted ? AppTheme.primaryLight : AppTheme.danger, size: 18),
        ],
      ),
    );
  }

  // Info dialog - duress mode instructions
  void _showDuressInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Duress Mode Instructions'),
        content: const Text(
          'During elections, field monitors may be questioned or detained at unauthorized checkpoints.\n\n'
          '• If compelled to unlock your device: Enter your configured Duress PIN.\n'
          '• The app instantly transforms into a normal functioning calculator with no evidence of political or observer activity.\n'
          '• To return to ElectGuard, long-press the v2.4.1 version text in the calculator header.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        ),
        actions: [
          ElevatedButton(
            child: const Text('Got it'),
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }

  // Panic wipe confirmation dialog
  void _confirmPanicWipe(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Confirm Emergency Zeroize?'),
        content: const Text(
          'WARNING: All secret keys, observer messages, audio notes, and evidence photos will be permanently deleted and shredded from device flash memory.',
          style: TextStyle(color: AppTheme.danger, fontSize: 13),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            child: const Text('CONFIRM AND WIPE'),
            onPressed: () {
              Navigator.pop(ctx);
              context.read<SecurityService>().executePanicWipe();
              context.read<CommunicationService>().wipeAllData();
            },
          ),
        ],
      ),
    );
  }

  // Format seconds into human readable
  String _formatSeconds(int sec) {
    if (sec < 60) return '$sec seconds';
    if (sec < 3600) return '${sec ~/ 60} minutes';
    return '${sec ~/ 3600} hours';
  }
}