import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_profile.dart';
import '../services/security_service.dart';
import '../services/communication_service.dart';
import '../services/firebase_sync_service.dart';
import '../services/self_hosted_sync_service.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _enteredPin = '';
  String? _errorMessage;
  bool _showErrorPulse = false;

  void _onDigit(String d) {
    if (_enteredPin.length < 6) {
      setState(() {
        _enteredPin += d;
        _errorMessage = null;
        _showErrorPulse = false;
      });
      if (_enteredPin.length == 6) {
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
      });
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) setState(() => _showErrorPulse = false);
      });
    }
  }

  void _showPanicWipeConfirm(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ballotColorsOf(context).surface,
        title: Row(
          children: [
            Icon(BallotIcon.deleteForever, color: ballotColorsOf(context).error),
            const SizedBox(width: 8),
            const Text('Zeroize Memory?'),
          ],
        ),
        content: const Text(
          'This will immediately shred all cryptographic keys, chat transcripts, voice messages, and evidence photos. This cannot be undone.',
          style: TextStyle(fontSize: 12),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(fontSize: 11)),
            onPressed: () => Navigator.pop(ctx),
          ),
          BallotDestructiveButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<SecurityService>().executePanicWipe();
              if (context.mounted) {
                context.read<CommunicationService>().wipeAllData();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Cryptographic keys and data destroyed.'),
                    backgroundColor: Color(0xFFFFB4AB),
                  ),
                );
              }
            },
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(BallotIcon.deleteForever, size: 20),
                SizedBox(width: 8),
                Text('PANIC WIPE TRIGGER'),
              ],
            ),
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
      builder: (ctx) => AlertDialog(
        backgroundColor: ballotColorsOf(context).surface,
        title: const Text('Initial Admin Setup', style: TextStyle(fontSize: 15)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Provision the primary Admin account. Additional Exit Node & Admin PINs can only be created inside the Admin Panel.',
                style: TextStyle(fontSize: 11, color: Color(0xFF43474E)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Admin Identity / Name', hintText: 'e.g. Chief Administrator'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: entityCtrl,
                decoration: const InputDecoration(labelText: 'Entity / Organization', hintText: 'e.g. HQ Command'),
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
                decoration: const InputDecoration(labelText: 'Duress PIN (Optional, 4 digits)'),
              ),
              if (dialogError != null) ...[
                const SizedBox(height: 8),
                Text(dialogError!, style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 11)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(fontSize: 11)),
          ),
          BallotPrimaryButton(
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
                // ignore: use_build_context_synchronously
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(error), backgroundColor: ballotColorsOf(context).error),
                );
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
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('CREATE ADMIN', style: TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ballotColorsOf(context);
    final sec = context.watch<SecurityService>();

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Security Status & First-Boot Provisioning
            Container(
              padding: const EdgeInsets.symmetric(horizontal: BallotSpace.pageMargin, vertical: BallotSpace.gutterSm),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterSm, vertical: BallotSpace.gutterXs),
                    decoration: BoxDecoration(
                      color: c.secondaryContainer,
                      borderRadius: BorderRadius.circular(BallotRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(BallotIcon.shieldLock, size: 16, color: c.onSecondaryContainer),
                        const SizedBox(width: BallotSpace.gutterXs),
                        Text(
                          'KEYSTORE LOCKED',
                          style: TextStyle(
                            fontSize: 12,
                            fontFamily: 'Source Code Pro',
                            fontWeight: FontWeight.w500,
                            color: c.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: () => _showProvisionDialog(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.primary,
                      side: BorderSide(color: c.outlineVariant, width: 1),
                      padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterSm, vertical: BallotSpace.gutterXs),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.sm)),
                    ),
                    child: const Text('First-Boot Provision', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),

            // PIN Gate & Biometric Unlock
            Expanded(
              child: Column(
                children: [
                  const SizedBox(height: BallotSpace.gutterXl),
                  Column(
                    children: [
                      Text(
                        'BallotGuard',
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
                        'Enter Observer PIN or Duress PIN',
                        style: TextStyle(
                          fontSize: 14,
                          color: c.onSurfaceVariant,
                          fontFamily: 'Lato',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: BallotSpace.gutterXl),
                  // 6-Digit PIN Indicator
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(6, (index) {
                      final isFilled = index < _enteredPin.length;
                      return Container(
                        width: 20,
                        height: 20,
                        margin: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterMd / 2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isFilled ? c.primary : Colors.transparent,
                          border: Border.all(
                            color: isFilled ? c.primary : c.outline,
                            width: 1,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: BallotSpace.gutterXl),
                  // Numeric Keypad
                  Container(
                    constraints: const BoxConstraints(maxWidth: 296),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        childAspectRatio: 1,
                        crossAxisSpacing: BallotSpace.gutterMd,
                        mainAxisSpacing: BallotSpace.gutterMd,
                      ),
                      itemCount: 10,
                      itemBuilder: (context, index) {
                        final digit = index == 9 ? '0' : (index + 1).toString();
                        return _KeypadButtonRedesign(
                          label: digit,
                          onTap: () => _onDigit(digit),
                          color: c.surfaceContainerLow,
                          borderColor: c.outlineVariant,
                          textColor: c.onSurface,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: BallotSpace.gutterMd),
                  Row(
                    children: [
                      // Biometrics button
                      Expanded(
                        child: BallotIconButton(
                          icon: BallotIcon.fingerprint,
                          iconColor: c.secondary,
                          backgroundColor: c.surfaceContainer,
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
                          size: 56,
                          iconSize: 26,
                        ),
                      ),
                      const SizedBox(width: BallotSpace.gutterMd),
                      // Zero
                      Expanded(
                        child: _KeypadButtonRedesign(
                          label: '0',
                          onTap: () => _onDigit('0'),
                          color: c.surfaceContainerLow,
                          borderColor: c.outlineVariant,
                          textColor: c.onSurface,
                        ),
                      ),
                      const SizedBox(width: BallotSpace.gutterMd),
                      // Backspace
                      Expanded(
                        child: BallotIconButton(
                          icon: BallotIcon.backspace,
                          iconColor: c.onSurfaceVariant,
                          backgroundColor: c.surfaceContainer,
                          onPressed: _onBackspace,
                          size: 56,
                          iconSize: 22,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: BallotSpace.gutterLg),
                  if (_errorMessage != null)
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 100),
                      transitionBuilder: (Widget child, Animation<double> animation) {
                        return ScaleTransition(scale: animation, child: child);
                      },
                      child: Padding(
                        key: ValueKey(_errorMessage),
                        padding: const EdgeInsets.only(bottom: BallotSpace.gutterMd),
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: c.error,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Lato',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Panic Wipe Trigger
            Container(
              padding: const EdgeInsets.symmetric(horizontal: BallotSpace.pageMargin, vertical: BallotSpace.gutterSm),
              child: BallotDestructiveButton(
                onPressed: () => _showPanicWipeConfirm(context),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisSize.center,
                  children: [
                    Icon(BallotIcon.deleteForever, size: 20),
                    SizedBox(width: BallotSpace.gutterSm),
                    Text('PANIC WIPE TRIGGER'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable keypad button matching design: rounded-full circle, border,
/// Archivo title-lg text.
class _KeypadButtonRedesign extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color borderColor;
  final Color textColor;

  const _KeypadButtonRedesign({
    required this.label,
    required this.onTap,
    required this.color,
    required this.borderColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Archivo',
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}
