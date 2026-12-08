import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_profile.dart';
import '../services/security_service.dart';
import '../services/communication_service.dart';
import '../services/firebase_sync_service.dart';
import '../services/self_hosted_sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/security_badge.dart';
import '../widgets/server_settings_dialog.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> with SingleTickerProviderStateMixin {
  String _enteredPin = '';
  String? _errorMessage;
  late AnimationController _pulseController;
  bool _showErrorPulse = false;

  void _onDigit(String d) {
    if (_enteredPin.length < 4) {
      setState(() {
        _enteredPin += d;
        _errorMessage = null;
        _showErrorPulse = false;
      });

      if (_enteredPin.length == 4) {
        _verifyPin();
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
        _errorMessage = null;
        _showErrorPulse = false;
      });
    }
  }

  Future<void> _verifyPin() async {
    final sec = context.read<SecurityService>();
    final success = await sec.authenticateWithPinAsync(_enteredPin);

    if (!success && mounted) {
      setState(() {
        _enteredPin = '';
        _errorMessage = 'Invalid Security Key. Attempts logged.';
        _showErrorPulse = true;
        // Pulse error state for 1.5s then reset
        Future.delayed(AppTheme.motionSlow, () {
          if (mounted) setState(() => _showErrorPulse = false);
        });
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sec = context.watch<SecurityService>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              // Security Header + Server Settings
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SizedBox(width: 36),
                  const SecurityBadge(
                    label: 'AES-256 E2EE SHIELDED',
                    icon: Icons.shield_outlined,
                    color: AppTheme.primary,
                  ),
                  IconButton(
                    icon: const Icon(Icons.dns_outlined, color: AppTheme.accentCyan, size: 20),
                    tooltip: 'Server & LiveKit URL Config',
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => const ServerSettingsDialog(),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // App Icon & Title
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.primary.withValues(alpha: 0.5), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.2),
                      blurRadius: 18,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.how_to_vote_rounded,
                  color: AppTheme.primaryLight,
                  size: 34,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'ELECTGUARD',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Election Confidential Comms & Field Observer Vault',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),

              // Wipe Notification if zeroized
              if (sec.isWiped)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.danger.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.danger),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AppTheme.danger, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'DATA ZEROIZED: Device is in blank forensic state.',
                          style: TextStyle(color: AppTheme.danger, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          sec.resetWipeState();
                          _showProvisionDialog(context);
                        },
                        child: const Text('RE-PROVISION', style: TextStyle(fontSize: 10, color: Colors.white)),
                      ),
                    ],
                  ),
                ),

              // PIN Indicator dots with subtle pulse on error
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final isFilled = index < _enteredPin.length;
                  return AnimatedContainer(
                    duration: AppTheme.motionFast,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: isFilled ? AppTheme.accentCyan : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isFilled ? AppTheme.accentCyan : AppTheme.surfaceBorder,
                        width: 2,
                      ),
                      boxShadow: isFilled && _showErrorPulse && index == _enteredPin.length - 1
                          ? [
                              BoxShadow(
                                color: AppTheme.accentCyan.withOpacity(0.5),
                                blurRadius: 8,
                              )
                            ]
                          : null,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),

              // Error feedback with pulse animation
              if (_errorMessage != null)
                AnimatedSwitcher(
                  duration: AppTheme.motionFast,
                  transitionBuilder: (Widget child, Animation<double> animation) {
                    return ScaleTransition(
                      scale: animation,
                      child: child,
                    );
                  },
                  child: Padding(
                    key: ValueKey(_errorMessage),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Tooltip(
                      message: _errorMessage!,
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppTheme.danger,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
              else
                const Text(
                  'Enter 4-Digit Security PIN',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                ),

              // Initial Admin bootstrap only when neither this device nor the server has an Admin yet.
              if (sec.showInitialAdminSetup)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.accentCyan),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.admin_panel_settings_outlined, size: 16, color: AppTheme.accentCyan),
                    label: const Text(
                      'Initial Admin Setup (First Boot)',
                      style: TextStyle(color: AppTheme.accentCyan, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    onPressed: () => _showProvisionDialog(context),
                  ),
                ),

              const SizedBox(height: 16),

              // Numeric Keypad
              _buildKeypad(),

              const SizedBox(height: 16),

              // Biometric or emergency wipe triggers
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Tooltip(
                    message: 'Unlock with Fingerprint or Face ID',
                    child: TextButton.icon(
                      icon: const Icon(Icons.fingerprint, color: AppTheme.accentCyan, size: 20),
                      label: const Text('Biometric ID', style: TextStyle(color: AppTheme.accentCyan, fontSize: 12)),
                      onPressed: () async {
                        final ok = await sec.authenticateWithBiometrics();
                        if (!ok && mounted) {
                          setState(() {
                            _errorMessage = sec.isProvisioned
                                ? 'Biometric authentication failed or unavailable.'
                                : 'Provision device PINs before using Biometric ID.';
                          });
                        }
                      },
                    ),
                  ),
                  Tooltip(
                    message: 'Permanently shred all cryptographic keys and data',
                    child: TextButton.icon(
                      icon: const Icon(Icons.delete_forever, color: AppTheme.danger, size: 18),
                      label: const Text('Panic Wipe', style: TextStyle(color: AppTheme.danger, fontSize: 12)),
                      onPressed: () {
                        _showPanicWipeConfirm(context);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypad() {
    return Column(
      children: [
        _buildKeypadRow(['1', '2', '3']),
        const SizedBox(height: 12),
        _buildKeypadRow(['4', '5', '6']),
        const SizedBox(height: 12),
        _buildKeypadRow(['7', '8', '9']),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const SizedBox(width: 72, height: 56),
            _keypadButton('0'),
            SizedBox(
              width: 72,
              height: 56,
              child: IconButton(
                icon: const Icon(Icons.backspace_outlined, color: AppTheme.textSecondary),
                onPressed: _onBackspace,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKeypadRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map((d) => _keypadButton(d)).toList(),
    );
  }

  Widget _keypadButton(String digit) {
    return SizedBox(
      width: 72,
      height: 56,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppTheme.surfaceElevated,
          side: const BorderSide(color: AppTheme.surfaceBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: () => _onDigit(digit),
        child: Text(
          digit,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
    );
  }

  void _showPanicWipeConfirm(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Row(
          children: [
            Icon(Icons.warning, color: AppTheme.danger),
            SizedBox(width: 8),
            Text('Zeroize Memory?'),
          ],
        ),
        content: const Text(
          'This will immediately shred all cryptographic keys, chat transcripts, voice messages, and evidence photos. This cannot be undone.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            child: const Text('SHRED EVERYTHING'),
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<SecurityService>().executePanicWipe();
              if (context.mounted) {
                context.read<CommunicationService>().wipeAllData();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Cryptographic keys and data destroyed.'),
                    backgroundColor: AppTheme.danger,
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _showProvisionDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final entityCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final duressCtrl = TextEditingController();
    String? dialogError;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Initial Admin Setup'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Provision the primary Admin account. Additional Exit Node & Admin PINs can only be created inside the Admin Panel.',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Admin Identity / Name',
                    hintText: 'e.g. Chief Administrator',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: entityCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Entity / Organization',
                    hintText: 'e.g. HQ Command',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: pinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  decoration: const InputDecoration(labelText: '4-Digit Admin Access PIN'),
                ),
                TextField(
                  controller: duressCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 4,
                  decoration: const InputDecoration(labelText: 'Duress / Decoy PIN (Optional, 4 digits)'),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 8),
                  Text(dialogError!, style: const TextStyle(color: AppTheme.danger, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
            ),
            ElevatedButton(
              onPressed: () async {
                final sec = context.read<SecurityService>();
                final error = await sec.createUserWithPin(
                  name: nameCtrl.text,
                  entity: entityCtrl.text,
                  accountType: UserAccountType.admin,
                  pin: pinCtrl.text,
                  duressPin: duressCtrl.text,
                );

                if (error != null) {
                  setDialogState(() => dialogError = error);
                  return;
                }

                if (sec.registeredUsers.isNotEmpty) {
                  await FirebaseSyncService.instance.syncUserProfile(sec.registeredUsers.last);
                  await SelfHostedSyncService.instance.bootstrapAdmin(
                    name: nameCtrl.text.trim(),
                    entity: entityCtrl.text.trim(),
                    pin: pinCtrl.text.trim(),
                    duressPin: duressCtrl.text.trim(),
                  );
                }

                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Admin "${nameCtrl.text.trim()}" provisioned. Enter PIN to unlock.',
                      ),
                      backgroundColor: AppTheme.primary,
                    ),
                  );
                }
              },
              child: const Text('CREATE ADMIN'),
            ),
          ],
        ),
      ),
    );
  }
}