import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/hardware_access_service.dart';
import '../services/communication_service.dart';
import '../services/emergency_dispatch_service.dart';
import '../services/fleet_management_service.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';

class LiveRadarScreen extends StatefulWidget {
  const LiveRadarScreen({super.key});

  @override
  State<LiveRadarScreen> createState() => _LiveRadarScreenState();
}

class _LiveRadarScreenState extends State<LiveRadarScreen> {
  bool _highPrecision = true;

  @override
  Widget build(BuildContext context) {
    final hardware = context.watch<HardwareAccessService>();
    final comms = context.watch<CommunicationService>();
    final dispatch = context.watch<EmergencyDispatchService>();
    final fleet = context.watch<FleetManagementService>();
    final loc = hardware.currentLocation;
    final c = ballotColorsOf(context);

    return Scaffold(
      backgroundColor: c.background,
      appBar: BallotAppBar(
        leading: const SizedBox(width: 40),
        title: 'Tactical Radar',
        subtitle: '${loc.latitude.toStringAsFixed(4)}° N, ${loc.longitude.toStringAsFixed(4)}° W · ±4M',
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterSm, vertical: BallotSpace.gutterXs),
            decoration: BoxDecoration(
              color: c.secondaryContainer,
              borderRadius: BorderRadius.circular(BallotRadius.sm),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(BallotIcon.satelliteAlt, size: 16, color: c.onSecondaryContainer),
                const SizedBox(width: BallotSpace.gutterXs),
                Text(
                  'LOCKED',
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
      body: Column(
        children: [
          // Radar Scope & Nearby Nodes
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 220,
                  height: 220,
                  margin: const EdgeInsets.all(BallotSpace.pageMargin),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: c.secondary.withOpacity(0.6), width: 1),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Concentric rings
                      for (int i = 1; i <= 4; i++)
                        Container(
                          width: 220 * (i / 4),
                          height: 220 * (i / 4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: c.secondary.withOpacity(0.3), width: 1),
                          ),
                        ),
                      // Crosshairs
                      CustomPaint(
                        size: const Size.square(220),
                        painter: RadarCrosshairPainter(color: c.secondary.withOpacity(0.4)),
                      ),
                      // Self node
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: c.secondary,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.surface, width: 2),
                        ),
                      ),
                      // Nearby observer pings
                      Positioned(
                        top: 13,
                        right: 35,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterXs, vertical: BallotSpace.gutterXs),
                          decoration: BoxDecoration(
                            color: c.primary.withOpacity(0.9),
                            borderRadius: BorderRadius.circular(BallotRadius.sm),
                            border: Border.all(color: c.primary, width: 1),
                          ),
                          child: Text(
                            'P-12',
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'Source Code Pro',
                              color: c.onPrimary,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 32,
                        left: 32,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterXs, vertical: BallotSpace.gutterXs),
                          decoration: BoxDecoration(
                            color: c.error.withOpacity(0.9),
                            borderRadius: BorderRadius.circular(BallotRadius.sm),
                            border: Border.all(color: c.error, width: 1),
                          ),
                          child: Text(
                            'SOS P-09',
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'Source Code Pro',
                              color: c.onError,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: BallotSpace.gutterLg),

                // Proximity Nodes Summary
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: BallotSpace.pageMargin),
                  padding: const EdgeInsets.all(BallotSpace.gutterMd),
                  decoration: BoxDecoration(
                    color: const Color(0xFF21262D),
                    borderRadius: BorderRadius.circular(BallotRadius.md),
                    border: Border.all(color: const Color(0xFF30363D)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'NEARBY OBSERVERS (2KM)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.25,
                              color: c.onSurfaceVariant,
                              fontFamily: 'Lato',
                            ),
                          ),
                          Text(
                            'Last Check-In 14:15',
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'Source Code Pro',
                              color: c.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: BallotSpace.gutterMd),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Precinct-12 · 0.6 km NE',
                            style: const TextStyle(color: Color(0xFFF0F6FC), fontSize: 14),
                          ),
                          Text(
                            'ONLINE',
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'Source Code Pro',
                              color: const Color(0xFFA2D1B5),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: BallotSpace.gutterSm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Precinct-09 · 1.4 km SW',
                            style: const TextStyle(color: Color(0xFFFFB4AB), fontSize: 14),
                          ),
                          Text(
                            'SOS ACTIVE',
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'Source Code Pro',
                              color: c.error,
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

          // Check-In & Emergency SOS Panic Broadcast
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: BallotSpace.pageMargin, vertical: BallotSpace.gutterSm),
            child: Column(
              children: [
                BallotPrimaryButton(
                  onPressed: () {
                    final loc = hardware.currentLocation;
                    comms.shareLocationBeacon(
                      roomId: 'room_hq_command',
                      latitude: loc.latitude,
                      longitude: loc.longitude,
                      label: 'CHECK-IN VERIFIED: ${loc.stationName}',
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('✅ Checked in at ${loc.stationName}. Coordinates logged to HQ audit ledger.'),
                        backgroundColor: c.primary,
                      ),
                    );
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisSize.center,
                    children: [
                      Icon(Icons.where_to_vote, size: 20),
                      SizedBox(width: 8),
                      Text('Send Precinct Check-In'),
                    ],
                  ),
                ),
                const SizedBox(height: BallotSpace.gutterMd),
                BallotDestructiveButton(
                  onPressed: () {
                    _showSosConfirmation(context);
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisSize.center,
                    children: [
                      Icon(Icons.emergency_share, size: 20),
                      SizedBox(width: 8),
                      Text('Broadcast Emergency SOS to HQ'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSosConfirmation(BuildContext context) {
    final c = ballotColorsOf(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Row(
          children: [
            Icon(BallotIcon.emergencyShare, color: c.error),
            const SizedBox(width: 8),
            const Text('Broadcast SOS Alert?'),
          ],
        ),
        content: const Text(
          'This will trigger high-priority alerts to Legal Counsel, Rapid Response Teams, and Polling Supervisors with your exact real-time GPS coordinates.',
          style: TextStyle(color: Color(0xFF8B949E), fontSize: 13),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(fontSize: 11)),
            onPressed: () => Navigator.pop(ctx),
          ),
          BallotDestructiveButton(
            onPressed: () {
              Navigator.pop(ctx);
              final hardware = context.read<HardwareAccessService>();
              final comms = context.read<CommunicationService>();
              final dispatch = context.read<EmergencyDispatchService>();
              final loc = hardware.currentLocation;

              comms.broadcastEmergencySos(
                lat: loc.latitude,
                lng: loc.longitude,
                currentStation: loc.stationName,
                reason: 'CRITICAL DISTRESS: Emergency SOS triggered from Tactical Radar.',
              );

              dispatch.autoRouteSensorFeed(
                deviceId: 'DEV-OBS-2026-904',
                observerName: 'Election Monitor 01 (Chief)',
                stationName: loc.stationName,
                latitude: loc.latitude,
                longitude: loc.longitude,
                isMicActive: true,
                isCameraActive: true,
                isWithinWorkingHours: true,
              );

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('🚨 SOS DISPATCHED: Live audio & video stream auto-routed to Command Desk.'),
                  backgroundColor: Color(0xFFF85149),
                  duration: Duration(seconds: 4),
                ),
              );
            },
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.emergency_share, size: 20),
                SizedBox(width: 8),
                Text('BROADCAST SOS NOW'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RadarCrosshairPainter extends CustomPainter {
  final Color color;
  RadarCrosshairPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), paint);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
