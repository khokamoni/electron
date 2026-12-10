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
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';
import 'fleet_dashboard_screen.dart';
import 'node_detail_control_screen.dart';

class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({super.key});

  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen> {
  bool _isAuthenticated = false;
  final TextEditingController _adminPinController = TextEditingController();
  String? _error;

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
      });
    }
  }

  @override
  void initState() {
    super.initState();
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sec = context.watch<SecurityService>();
    final c = ballotColorsOf(context);

    if (!sec.isAdmin) {
      return Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(title: const Text('ADMIN PORTAL'), backgroundColor: c.surface),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_person_outlined, size: 48, color: Color(0xFFF85149)),
                SizedBox(height: 12),
                Text(
                  'ADMIN ROLE REQUIRED',
                  style: TextStyle(color: Color(0xFFF0F6FC), fontSize: 16, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 6),
                Text(
                  'Exit Node users cannot access the Admin Management & Monitoring Portal.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFF8B949E), fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_isAuthenticated) {
      return _buildAdminAuthGate(context, c);
    }

    final policyService = context.watch<EnterprisePolicyService>();
    final policy = policyService.policy;
    final timeStr = DateFormat('yyyy-MM-dd HH:mm:ss').format(policy.lastSync);

    return Scaffold(
      backgroundColor: c.background,
      appBar: BallotAppBar(
        leading: Icon(BallotIcon.adminPanelSettings, color: c.primary, size: 22),
        title: 'Admin Portal',
        subtitle: 'HQ COMMAND · DISTRICT 4',
        actions: [
          BallotSecondaryButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FleetDashboardScreen()),
            ),
            child: const Text('Fleet Map'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(BallotSpace.pageMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Broadcast Alert Card
            Container(
              padding: const EdgeInsets.all(BallotSpace.gutterLg),
              decoration: BoxDecoration(
                color: c.surfaceContainerLow,
                borderRadius: BorderRadius.circular(BallotRadius.md),
                border: Border.all(color: c.outlineVariant, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Broadcast Alert',
                        style: TextStyle(
                          fontFamily: 'Archivo',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.onSurface,
                        ),
                      ),
                      Text(
                        '18 NODES',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'Source Code Pro',
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: BallotSpace.gutterMd),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: 'Priority directive to all precincts...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(BallotRadius.md),
                              borderSide: BorderSide(color: c.outlineVariant),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(BallotRadius.md),
                              borderSide: BorderSide(color: c.outlineVariant),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(BallotRadius.md),
                              borderSide: BorderSide(color: c.primary, width: 1.5),
                            ),
                            filled: true,
                            fillColor: c.surfaceContainerLowest,
                            contentPadding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterMd, vertical: BallotSpace.gutterSm),
                          ),
                        ),
                      ),
                      const SizedBox(width: BallotSpace.gutterSm),
                      BallotPrimaryButton(
                        onPressed: () {},
                        child: const Text('Broadcast'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: BallotSpace.gutterLg),

            // Provision Observer Action
            Row(
              children: [
                Text(
                  'Provisioned Observers',
                  style: TextStyle(
                    fontFamily: 'Archivo',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.onSurface,
                  ),
                ),
                const Spacer(),
                BallotSecondaryButton(
                  onPressed: () => _showCreateExitNodeDialog(context, sec),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person_add, size: 16),
                      SizedBox(width: 8),
                      Text('Provision User'),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: BallotSpace.gutterMd),

            // Observer Directory with Reset PIN & Revoke
            ...sec.registeredUsers.map((u) {
              final isCurrent = sec.currentUser?.id == u.id;
              return BallotObserverListItem(
                name: u.name,
                subtitle: '${u.entity} • ${u.accountType.toString().split('.').last.toUpperCase()}',
                role: u.isAdmin ? 'ADMIN' : 'EXIT NODE',
                onResetPin: () => _showResetPinDialog(context, sec, u),
                onRevoke: () {
                  if (isCurrent) return;
                  sec.deleteRegisteredUser(u.id);
                  SelfHostedSyncService.instance.revokeUser(u.id);
                },
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminAuthGate(BuildContext context, Color c) {
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(title: const Text('ADMIN AUTHENTICATION'), backgroundColor: c.surface),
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
                  color: c.surfaceElevated,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.primary),
                ),
                child: const Icon(Icons.admin_panel_settings, size: 36, color: Color(0xFF58A6FF)),
              ),
              const SizedBox(height: 18),
              const Text(
                'ORGANIZATION ADMIN CONSOLE',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFFF0F6FC), letterSpacing: 1),
              ),
              const SizedBox(height: 6),
              const Text(
                'Enter Organization Administrator PIN to access device policy, hardware lockout controls, and compliance overrides.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF8B949E)),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _adminPinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, letterSpacing: 4, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  hintText: 'Enter Organization Admin PIN',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BallotRadius.md),
                    borderSide: BorderSide(color: c.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BallotRadius.md),
                    borderSide: BorderSide(color: c.outlineVariant),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(BallotRadius.md),
                    borderSide: BorderSide(color: c.primary, width: 1.5),
                  ),
                  filled: true,
                  fillColor: c.surfaceElevated,
                ),
                onSubmitted: (_) => _verifyAdmin(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFF85149), fontSize: 12),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: BallotPrimaryButton(
                  onPressed: _verifyAdmin,
                  child: const Text('ACCESS MDM DASHBOARD'),
                ),
              ),
            ],
          ),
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
        backgroundColor: ballotColorsOf(context).surface,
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
              Text(errorMsg!, style: const TextStyle(color: Color(0xFFF85149), fontSize: 12)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(fontSize: 11)),
          ),
          BallotPrimaryButton(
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
                  SnackBar(content: Text('PIN updated for ${user.name}'), backgroundColor: c.primary),
                );
              }
            },
            child: const Text('RESET PIN'),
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
    var roleType = UserAccountType.exitNode;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ballotColorsOf(context).surface,
        title: const Text('Provision Exit Node / User PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: FilterChip(
                    label: const Text('Exit Node', style: TextStyle(fontSize: 11)),
                    selected: roleType == UserAccountType.exitNode,
                    onSelected: (_) => setState(() => roleType = UserAccountType.exitNode),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilterChip(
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
              Text(errorMsg!, style: const TextStyle(color: Color(0xFFF85149), fontSize: 12)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(fontSize: 11)),
          ),
          BallotPrimaryButton(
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
