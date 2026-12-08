import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/hardware_access_service.dart';
import '../services/communication_service.dart';
import '../services/emergency_dispatch_service.dart';
import '../services/fleet_management_service.dart';
import '../theme/app_theme.dart';

class LiveRadarScreen extends StatefulWidget {
  const LiveRadarScreen({super.key});

  @override
  State<LiveRadarScreen> createState() => _LiveRadarScreenState();
}

class _LiveRadarScreenState extends State<LiveRadarScreen> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  bool _highPrecision = true;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HardwareAccessService>().toggleLocationBroadcast(true);
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _triggerEmergencySos() {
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

    // Ensure device sensors are auto-routed directly to Admin Dashboard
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
        backgroundColor: AppTheme.danger,
        duration: Duration(seconds: 4),
      ),
    );
  }

  void _checkInStation() {
    final hardware = context.read<HardwareAccessService>();
    final comms = context.read<CommunicationService>();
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
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hardware = context.watch<HardwareAccessService>();
    final loc = hardware.currentLocation;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('TACTICAL RADAR & GPS'),
        actions: [
          Row(
            children: [
              Text(
                _highPrecision ? 'GPS: ±3m' : 'COARSE: ±500m',
                style: const TextStyle(fontSize: 10, color: AppTheme.accentCyan, fontWeight: FontWeight.bold),
              ),
              Switch(
                value: _highPrecision,
                activeColor: AppTheme.accentCyan,
                onChanged: (val) {
                  setState(() {
                    _highPrecision = val;
                  });
                },
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Current Location & Geofence Status Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.surfaceBorder),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.my_location, color: AppTheme.primaryLight, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.stationName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textPrimary),
                        ),
                        Text(
                          '${loc.district} • Lat: ${loc.latitude.toStringAsFixed(4)}, Lng: ${loc.longitude.toStringAsFixed(4)}',
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      minimumSize: Size.zero,
                    ),
                    onPressed: _checkInStation,
                    child: const Text('Check In', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),

            // Tactical Radar Display
            Expanded(
              flex: 5,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF070B10),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.surfaceBorder),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Concentric Radar Rings & Crosshairs
                      CustomPaint(
                        size: Size.infinite,
                        painter: RadarGridPainter(animation: _pulseController),
                      ),

                      // Center User Beacon (Observer)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: AppTheme.accentCyan,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.accentCyan.withOpacity(0.8),
                                  blurRadius: 10,
                                  spreadRadius: 3,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.8),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'YOU (OBSERVER-01)',
                              style: TextStyle(color: AppTheme.accentCyan, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),

                      // Live Fleet Nodes on Radar
                      ...context.watch<FleetManagementService>().devices.take(4).toList().asMap().entries.map((entry) {
                        final idx = entry.key;
                        final d = entry.value;
                        final offsets = [
                          const Offset(60, 50),
                          const Offset(210, 80),
                          const Offset(50, 170),
                          const Offset(200, 180),
                        ];
                        final pos = offsets[idx % offsets.length];
                        return _radarPoint(
                          top: pos.dy,
                          left: pos.dx,
                          label: '${d.assignedObserver} (${d.stationName})',
                          icon: d.isLostModeActive ? Icons.warning_amber : Icons.cell_tower,
                          color: d.isLostModeActive ? AppTheme.danger : AppTheme.primaryLight,
                        );
                      }),

                      // Geofence status tag
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppTheme.primary.withOpacity(0.5)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.verified_user, color: AppTheme.primaryLight, size: 12),
                              SizedBox(width: 4),
                              Text('INSIDE AUTHORIZED OBSERVER ZONE', style: TextStyle(color: AppTheme.primaryLight, fontSize: 9, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Emergency SOS Panic Trigger Section
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: [
                  GestureDetector(
                    onTap: () {
                      _showSosConfirmation(context);
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppTheme.danger,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.danger.withOpacity(0.4),
                            blurRadius: 14,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.warning, color: Colors.white, size: 24),
                          SizedBox(width: 10),
                          Text(
                            'EMERGENCY SOS PANIC BROADCAST',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Immediately transmits coordinates & triggers audio beacon to HQ response unit.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _radarPoint({
    double? top,
    double? bottom,
    double? left,
    double? right,
    required String label,
    required IconData icon,
    required Color color,
  }) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
              border: Border.all(color: color),
            ),
            child: Icon(icon, color: color, size: 14),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              label,
              style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showSosConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Row(
          children: [
            Icon(Icons.warning, color: AppTheme.danger),
            SizedBox(width: 8),
            Text('Broadcast SOS Alert?'),
          ],
        ),
        content: const Text(
          'This will trigger high-priority alerts to Legal Counsel, Rapid Response Teams, and Polling Supervisors with your exact real-time GPS coordinates.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
            onPressed: () => Navigator.pop(ctx),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            child: const Text('BROADCAST SOS NOW'),
            onPressed: () {
              Navigator.pop(ctx);
              _triggerEmergencySos();
            },
          ),
        ],
      ),
    );
  }
}

class RadarGridPainter extends CustomPainter {
  final Animation<double> animation;

  RadarGridPainter({required this.animation}) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width < size.height ? size.width * 0.44 : size.height * 0.44;

    final linePaint = Paint()
      ..color = const Color(0xFF1E2836)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    // Crosshairs
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), linePaint);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), linePaint);

    // Concentric rings
    for (int i = 1; i <= 4; i++) {
      final r = (maxRadius / 4) * i;
      canvas.drawCircle(center, r, linePaint);
    }

    // Animated sweeping radar wave
    final sweepPaint = Paint()
      ..color = AppTheme.accentCyan.withOpacity(0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final currentSweepRadius = maxRadius * animation.value;
    canvas.drawCircle(center, currentSweepRadius, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant RadarGridPainter oldDelegate) => true;
}
