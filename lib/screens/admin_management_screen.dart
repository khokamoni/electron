import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/enterprise_policy.dart';
import '../models/user_profile.dart';
import '../services/enterprise_policy_service.dart';
import '../services/fleet_management_service.dart';
import '../services/security_service.dart';
import '../services/firebase_sync_service.dart';
import '../services/self_hosted_sync_service.dart';
import '../services/android_mdm_service.dart';
import '../theme/app_theme.dart';
import '../widgets/server_settings_dialog.dart';
import 'fleet_dashboard_screen.dart';
import 'node_detail_control_screen.dart';

class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({super.key});

  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen> with SingleTickerProviderStateMixin {
  bool _isAuthenticated = false;
  final TextEditingController _adminPinController = TextEditingController();
  String? _error;
  late AnimationController _pinPulseController;

  void _verifyAdmin() {
    final sec = context.read<SecurityService>();
    if (sec.verifyAdminPin(_adminPinController.text.trim())) {
      setState(() {
        _isAuthenticated = true;
        _error = null;
      });
    } else {
      setState(() {
        _error = 'Invalid Organization Admin Key. Action logged.';
        // Pulse error state
        _pinPulseController.reset();
        _pinPulseController.forward();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _pinPulseController = AnimationController(
      vsync: this,
      duration: AppTheme.motionFast,
    )..repeat(reverse: true);

    // Load users from backend so previously created exit nodes appear here
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final sec = context.read<SecurityService>();
      if (sec.isAdmin) {
        await sec.loadUsersFromServer();
      }
    });
  }

  @override
  void dispose() {
    _adminPinController.dispose();
    _pinPulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sec = context.watch<SecurityService>();
    if (!sec.isAdmin) {
      return _buildNoAdminContext();
    }

    if (!_isAuthenticated && !sec.isAdmin) {
      return _buildAdminAuthGate();
    }

    final policyService = context.watch<EnterprisePolicyService>();
    final policy = policyService.policy;
    final auditLogs = policyService.auditLog;
    final timeStr = DateFormat('yyyy-MM-dd HH:mm:ss').format(policy.lastSync);

    return _buildAuthenticatedView(context, sec, policyService, policy, auditLogs, timeStr);
  }

  Widget _buildNoAdminContext() {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('ADMIN PORTAL')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_person_outlined, size: 48, color: AppTheme.danger),
              SizedBox(height: 12),
              Text(
                'ADMIN ROLE REQUIRED',
                style: TextStyle(color: AppTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 6),
              Text(
                'Exit Node users cannot access the Admin Management & Monitoring Portal.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdminAuthGate() {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('ADMIN AUTHENTICATION')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.accentCyan),
                ),
                child: const Icon(Icons.admin_panel_settings, size: 36, color: AppTheme.accentCyan),
              ),
              const SizedBox(height: 18),
              const Text(
                'ORGANIZATION ADMIN CONSOLE',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.textPrimary, letterSpacing: 1),
              ),
              const SizedBox(height: 6),
              const Text(
                'Enter Organization Administrator PIN to access device policy, hardware lockout controls, and compliance overrides.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
              ),
              const SizedBox(height: 20),
              Tooltip(
                message: 'Enter Organization Admin PIN',
                child: TextField(
                  controller: _adminPinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, letterSpacing: 4, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    hintText: 'Enter Organization Admin PIN',
                  ),
                  onSubmitted: (_) => _verifyAdmin(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                // Pulse error text
                FadeTransition(
                  opacity: Tween<double>(begin: 1, end: 0.7).animate(_pinPulseController),
                  child: Text(_error!,
                      style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _verifyAdmin,
                  child: const Text('ACCESS MDM DASHBOARD'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAuthenticatedView(
      BuildContext context,
      SecurityService sec,
      EnterprisePolicyService policyService,
      EnterprisePolicy policy,
      List<dynamic> auditLogs,
      String timeStr,
      ) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: _buildAppBar(context, sec, policyService, policy),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),

                // Exit Node & Admin User Management Portal
                _buildExitNodeUsersSection(context, sec),

                const SizedBox(height: 16),

                Card(
                  child: ListTile(
                    leading: const Icon(Icons.radar, color: AppTheme.accentCyan),
                    title: const Text('Fleet GPS & Sensor Command', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: const Text('Open live satellite map, passive feeds, and fleet controls', style: TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                    trailing: const Icon(Icons.chevron_right, color: AppTheme.accentCyan),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const FleetDashboardScreen()),
                    ),
                  ),
                ),

                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  AppBar _buildAppBar(
      BuildContext context,
      SecurityService sec,
      EnterprisePolicyService policyService,
      EnterprisePolicy policy,
      ) {
    return AppBar(
      title: const Text('ORGANIZATION MDM CONSOLE'),
      actions: [
        IconButton(
          tooltip: 'Configure Server & LiveKit URLs',
          icon: const Icon(Icons.dns_outlined, color: AppTheme.accentCyan, size: 20),
          onPressed: () {
            showDialog(
              context: context,
              builder: (_) => const ServerSettingsDialog(),
            );
          },
        ),
        IconButton(
          tooltip: 'Sync Policy Heartbeat with Commission Central',
          icon: const Icon(Icons.sync, color: AppTheme.accentCyan, size: 20),
          onPressed: () {
            policyService.syncPolicyNow();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Synced policy with Commission Central Server.'),
                backgroundColor: AppTheme.primary,
              ),
            );
          },
        ),
        IconButton(
          tooltip: 'Exit Admin Console',
          icon: const Icon(Icons.exit_to_app, color: AppTheme.danger, size: 20),
          onPressed: () {
            setState(() {
              _isAuthenticated = false;
              _adminPinController.clear();
            });
          },
        ),
      ],
    );
  }

  Widget _buildExitNodeUsersSection(BuildContext context, SecurityService sec) {
    final users = sec.registeredUsers;
    final exitNodes = users.where((u) => u.accountType == UserAccountType.exitNode).toList();
    final admins = users.where((u) => u.accountType == UserAccountType.admin).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.accentCyan.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'EXIT NODE & USER PORTAL',
                style: TextStyle(color: AppTheme.accentCyan, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.6),
              ),
              Tooltip(
                message: 'Add Exit Node user',
                child: TextButton.icon(
                  icon: const Icon(Icons.person_add, size: 16, color: AppTheme.primaryLight),
                  label: const Text('Add Exit Node', style: TextStyle(color: AppTheme.primaryLight, fontSize: 11)),
                  onPressed: () => _showCreateExitNodeDialog(context, sec),
                ),
              ),
            ],
          ),
          Text(
            'Admins: ${admins.length}  •  Exit Node Users: ${exitNodes.length}',
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppTheme.primaryLight),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.security_update_good, size: 14, color: AppTheme.primaryLight),
                  label: const Text('OS Device Admin', style: TextStyle(fontSize: 10, color: AppTheme.primaryLight)),
                  onPressed: () => AndroidMdmService.requestDeviceAdmin(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.danger,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.campaign, size: 14),
                  label: const Text('Broadcast Alert', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  onPressed: () => _showBroadcastDialog(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentCyan,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  icon: const Icon(Icons.tune, size: 14),
                  label: const Text('Node Control Panel', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const FleetDashboardScreen()),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (users.isEmpty)
            const Text(
              'No provisioned users yet.',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            )
          else
            ...users.map((u) {
              final isCurrent = sec.currentUser?.id == u.id;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                onTap: !u.isAdmin
                    ? () {
                        final devId = context.read<FleetManagementService>().ensureNodeEntry(u);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => NodeDetailControlScreen(deviceId: devId),
                          ),
                        );
                      }
                    : null,
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: u.isAdmin
                      ? AppTheme.accentCyan.withValues(alpha: 0.2)
                      : AppTheme.primary.withValues(alpha: 0.2),
                  child: Text(
                    u.avatarInitials,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: u.isAdmin ? AppTheme.accentCyan : AppTheme.primaryLight,
                    ),
                  ),
                ),
                title: Text(
                  '${u.name}${isCurrent ? " (You)" : ""}',
                  style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${u.entity} • ${u.isAdmin ? "ADMIN" : "EXIT NODE"}',
                  style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Reset User PIN',
                      icon: const Icon(Icons.key_outlined, size: 18, color: AppTheme.accentCyan),
                      onPressed: () => _showResetPinDialog(context, sec, u),
                    ),
                    if (isCurrent)
                      const Icon(Icons.verified_user, size: 16, color: AppTheme.primaryLight)
                    else
                      IconButton(
                        tooltip: 'Revoke User',
                        icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.danger),
                        onPressed: () {
                          sec.deleteRegisteredUser(u.id);
                          SelfHostedSyncService.instance.revokeUser(u.id);
                        },
                      ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  void _showResetPinDialog(BuildContext context, SecurityService sec, UserProfile user) {
    final pinCtrl = TextEditingController();
    final duressCtrl = TextEditingController();
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: Text('Reset PIN: ${user.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(labelText: 'New 4-Digit Access PIN'),
            ),
            TextField(
              controller: duressCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(labelText: 'New Duress PIN (Optional)'),
            ),
            if (errorMsg != null) ...[
              const SizedBox(height: 6),
              Text(errorMsg!, style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              final err = await sec.resetUserPin(
                userId: user.id,
                newPin: pinCtrl.text,
                newDuressPin: duressCtrl.text,
              );
              if (err != null) {
                setState(() => errorMsg = err);
                return;
              }
              await SelfHostedSyncService.instance.resetUserPinByAdmin(
                userId: user.id,
                newPin: pinCtrl.text.trim(),
                newDuressPin: duressCtrl.text.trim().isNotEmpty ? duressCtrl.text.trim() : null,
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('PIN updated for ${user.name}'), backgroundColor: AppTheme.primary),
                );
              }
            },
            child: const Text('RESET PIN'),
          ),
        ],
      ),
    );
  }

  void _showBroadcastDialog(BuildContext context) {
    final titleCtrl = TextEditingController(text: 'URGENT HQ DIRECTIVE');
    final msgCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Broadcast Emergency Alert'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Alert Title'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: msgCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Message to All Exit Nodes'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () async {
              if (msgCtrl.text.trim().isEmpty) return;
              await context.read<FleetManagementService>().sendBroadcastAlert(
                title: titleCtrl.text.trim(),
                message: msgCtrl.text.trim(),
              );
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Emergency broadcast sent to all nodes.'), backgroundColor: AppTheme.danger),
                );
              }
            },
            child: const Text('SEND BROADCAST'),
          ),
        ],
      ),
    );
  }

  void _showCreateExitNodeDialog(BuildContext context, SecurityService sec) {
    final nameCtrl = TextEditingController();
    final entityCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final duressCtrl = TextEditingController();
    UserAccountType roleType = UserAccountType.exitNode;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Provision Exit Node / User PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Exit Node', style: TextStyle(fontSize: 11)),
                    selected: roleType == UserAccountType.exitNode,
                    onSelected: (_) => setState(() => roleType = UserAccountType.exitNode),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    label: const Text('Admin', style: TextStyle(fontSize: 11)),
                    selected: roleType == UserAccountType.admin,
                    onSelected: (_) => setState(() => roleType = UserAccountType.admin),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'User Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: entityCtrl,
              decoration: const InputDecoration(labelText: 'Entity / Station'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(labelText: '4-Digit Login PIN'),
            ),
            TextField(
              controller: duressCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(labelText: 'Duress PIN (Optional, 4 digits)'),
            ),
            if (errorMsg != null) ...[
              const SizedBox(height: 6),
              Text(errorMsg!, style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
          ),
          ElevatedButton(
            onPressed: () async {
              final err = await sec.createUserWithPin(
                name: nameCtrl.text,
                entity: entityCtrl.text,
                accountType: roleType,
                pin: pinCtrl.text,
                duressPin: duressCtrl.text,
              );
              if (err != null) {
                setState(() => errorMsg = err);
                return;
              }
              if (sec.registeredUsers.isNotEmpty) {
                await FirebaseSyncService.instance.syncUserProfile(sec.registeredUsers.last);
                await SelfHostedSyncService.instance.createUserByAdmin(
                  name: nameCtrl.text.trim(),
                  entity: entityCtrl.text.trim(),
                  accountType: roleType.name,
                  pin: pinCtrl.text.trim(),
                  duressPin: duressCtrl.text.trim(),
                );
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('CREATE'),
          ),
        ],
      ),
    );
  }
}