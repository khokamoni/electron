import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/communication_service.dart';
import '../models/call_session.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';

class IncomingCallScreen extends StatefulWidget {
  const IncomingCallScreen({super.key});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  Timer? _ringTimer;
  int _remainingSeconds = 30;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    // Ring for 30 seconds then auto-decline
    _ringTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
      } else {
        _declineCall();
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _ringTimer?.cancel();
    super.dispose();
  }

  void _acceptCall() {
    _ringTimer?.cancel();
    context.read<CommunicationService>().acceptIncomingCall();
  }

  void _declineCall() {
    _ringTimer?.cancel();
    context.read<CommunicationService>().declineIncomingCall();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final comms = context.watch<CommunicationService>();
    final invite = comms.incomingCall;
    final c = ballotColorsOf(context);

    if (invite == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
      return const SizedBox.shrink();
    }

    final isVideo = invite.callType == CallType.video;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Priority Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: BallotSpace.pageMargin, vertical: BallotSpace.gutterMd),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterMd, vertical: BallotSpace.gutterXs),
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: BorderRadius.circular(BallotRadius.sm),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(BallotIcon.lock, size: 16, color: c.onPrimaryContainer),
                    const SizedBox(width: BallotSpace.gutterXs),
                    Text(
                      'INCOMING E2EE VOICE CALL',
                      style: TextStyle(
                        fontSize: 11,
                        fontFamily: 'Lato',
                        fontWeight: FontWeight.w700,
                        color: c.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Caller Identity & Auto-Decline Ring Timer
            Expanded(
              child: Column(
                children: [
                  const SizedBox(height: BallotSpace.gutterMd),
                  Column(
                    children: [
                      Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.primary,
                          border: Border.all(color: const Color(0xFFA2D1B5), width: 4),
                        ),
                        child: Center(
                          child: Text(
                            invite.callerName.isNotEmpty ? invite.callerName[0].toUpperCase() : 'HQ',
                            style: const TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: BallotSpace.gutterMd),
                      Text(
                        invite.callerName,
                        style: const TextStyle(
                          color: Color(0xFFF0F6FC),
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isVideo ? 'Incoming Video Call' : 'Incoming Voice Call',
                        style: const TextStyle(
                          color: Color(0xFF8B949E),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        invite.callerEntity,
                        style: const TextStyle(
                          color: Color(0xFF8B949E),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: BallotSpace.gutterMd),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterSm, vertical: BallotSpace.gutterXs),
                        decoration: BoxDecoration(
                          color: c.secondaryContainer,
                          borderRadius: BorderRadius.circular(BallotRadius.sm),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(BallotIcon.verifiedUser, size: 16, color: c.onSecondaryContainer),
                            const SizedBox(width: BallotSpace.gutterXs),
                            Text(
                              'KEY VERIFIED',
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
                    ],
                  ),
                  const SizedBox(height: BallotSpace.gutterXl),

                  // 30-Second Auto-Decline Ring Timer
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: BallotSpace.pageMargin),
                    padding: const EdgeInsets.all(BallotSpace.gutterMd),
                    decoration: BoxDecoration(
                      color: const Color(0xFF21262D),
                      borderRadius: BorderRadius.circular(BallotRadius.md),
                      border: Border.all(color: const Color(0xFF30363D)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'AUTO-DECLINE TIMER',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.25,
                                color: c.onSurfaceVariant,
                                fontFamily: 'Lato',
                              ),
                            ),
                            Text(
                              '$_remainingSecondss / 30s',
                              style: const TextStyle(
                                fontSize: 24,
                                fontFamily: 'Source Code Pro',
                                fontWeight: FontWeight.w500,
                                color: Color(0xFFFFB68E),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: BallotSpace.gutterMd),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(BallotRadius.full),
                          child: LinearProgressIndicator(
                            value: _remainingSeconds / 30,
                            backgroundColor: const Color(0xFF283648),
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFFB68E)),
                            minHeight: 4,
                          ),
                        ),
                        const SizedBox(height: BallotSpace.gutterSm),
                        Text(
                          'Unanswered calls auto-decline at 30 seconds to prevent silent microphone exposure.',
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontSize: 11,
                            fontFamily: 'Lato',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Accept / Decline Controls
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(BallotSpace.pageMargin),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: _declineCall,
                          child: Container(
                            height: 88,
                            decoration: BoxDecoration(
                              color: c.error,
                              borderRadius: BorderRadius.circular(BallotRadius.xl),
                              boxShadow: [
                                BoxShadow(
                                  color: c.error.withOpacity(0.6),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.call_end, color: Colors.white, size: 28),
                                SizedBox(height: 8),
                                Text(
                                  'Decline Call',
                                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: BallotSpace.gutterLg),
                      Expanded(
                        child: GestureDetector(
                          onTap: _acceptCall,
                          child: Container(
                            height: 88,
                            decoration: BoxDecoration(
                              color: const Color(0xFF3B6750),
                              borderRadius: BorderRadius.circular(BallotRadius.xl),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF3B6750).withOpacity(0.6),
                                  blurRadius: 20,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.call, color: Colors.white, size: 28),
                                SizedBox(height: 8),
                                Text(
                                  'Accept Call',
                                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
