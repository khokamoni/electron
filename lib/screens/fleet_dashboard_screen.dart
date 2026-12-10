import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/fleet_device.dart';
import '../services/fleet_management_service.dart';
import '../services/emergency_dispatch_service.dart';
import '../services/self_hosted_sync_service.dart';
import '../theme/ballot_theme.dart';
import '../widgets/ballot_components.dart';

class FleetDashboardScreen extends StatefulWidget {
  final String? initialDeviceId;

  const FleetDashboardScreen({super.key, this.initialDeviceId});

  @override
  State<FleetDashboardScreen> createState() => _FleetDashboardScreenState();
}

class _FleetDashboardScreenState extends State<FleetDashboardScreen> {
  String? _selectedDeviceId;

  @override
  void initState() {
    super.initState();
    _selectedDeviceId = widget.initialDeviceId;
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshFleetFromServer());
  }

  Future<void> _refreshFleetFromServer() async {
    final list = await SelfHostedSyncService.instance.fetchFleetTelemetry();
    if (!mounted) return;
    final fleet = context.read<FleetManagementService>();
    final dispatch = context.read<EmergencyDispatchService>();
    for (final data in list) {
      fleet.applyRemoteTelemetry(data);
      dispatch.autoRouteSensorFeed(
        deviceId: data['device_id'] as String? ?? '',
        observerName: data['observer_name'] as String? ?? 'Exit Node',
        stationName: data['station_name'] as String? ?? 'Field Node',
        latitude: (data['latitude'] as num?)?.toDouble() ?? 0.0,
        longitude: (data['longitude'] as num?)?.toDouble() ?? 0.0,
        isMicActive: data['is_mic_active'] as bool? ?? false,
        isCameraActive: data['is_camera_active'] as bool? ?? false,
        isWithinWorkingHours: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fleet = context.watch<FleetManagementService>();
    final dispatch = context.watch<EmergencyDispatchService>();
    final devices = fleet.devices;
    final FleetDevice? selectedDevice = devices.isEmpty
        ? null
        : (_selectedDeviceId != null
            ? devices.firstWhere((d) => d.id == _selectedDeviceId, orElse: () => devices.first)
            : devices.first);
    final c = ballotColorsOf(context);

    return Scaffold(
      backgroundColor: c.background,
      appBar: BallotAppBar(
        leading: const SizedBox(width: 40),
        title: 'Fleet Command',
        subtitle: '${devices.length} NODES · 1 SOS',
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterSm, vertical: BallotSpace.gutterXs),
            decoration: BoxDecoration(
              color: c.errorContainer,
              borderRadius: BorderRadius.circular(BallotRadius.sm),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(BallotIcon.emergencyShare, size: 16, color: c.onErrorContainer),
                const SizedBox(width: BallotSpace.gutterXs),
                Text(
                  'P-09 Alert',
                  style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'Lato',
                    fontWeight: FontWeight.w700,
                    color: c.onErrorContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Live GPS Satellite Map
          Container(
            margin: const EdgeInsets.all(BallotSpace.pageMargin),
            height: 150,
            decoration: BoxDecoration(
              color: const Color(0xFF051425),
              borderRadius: BorderRadius.circular(BallotRadius.md),
              border: Border.all(color: c.surfaceBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(BallotRadius.md),
              child: Stack(
                children: [
                  Image.network(
                    'https://lh3.googleusercontent.com/aida/ALJJyrAGYvEnRo_DEaoIvqEcrkTZlszST6SIFq3ZObG22cg7WfpFbCCaNQBWuiLBHIfL-dR6sM-oIFc5vfc_KQP1a39emVKIFFYUd4vKZy3u94_Chk70cggo7hJvq0fabgQKQURcbwCDYtKLvxB2Pw5fBLGSPb2-ovvX3_2Oo4Rv9Mi0KCNyJpoE8c9D4HvVp1Rnqkw-KtLfhS9qcJ5vAO2VbZ-q6SyC7ArJgVHnse_cCVCD5bWzIfKmfmyEF8vPAHkRY-aE',
                    width: double.infinity,
                    height: 150,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: const Color(0xFF051425),
                      child: const Center(
                        child: Text('MAP', style: TextStyle(color: Color(0xFF30363D), fontSize: 10)),
                      ),
                    ),
                  ),
                  // Map Pin Overlays
                  Positioned(
                    top: 24,
                    left: 40,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterXs, vertical: BallotSpace.gutterXs),
                      decoration: BoxDecoration(
                        color: c.primary,
                        borderRadius: BorderRadius.circular(BallotRadius.sm),
                      ),
                      child: Text(
                        'N-041',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'Source Code Pro',
                          color: c.onPrimary,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 64,
                    right: 48,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterXs, vertical: BallotSpace.gutterXs),
                      decoration: BoxDecoration(
                        color: c.secondary,
                        borderRadius: BorderRadius.circular(BallotRadius.sm),
                      ),
                      child: Text(
                        'N-018',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'Source Code Pro',
                          color: c.onSecondary,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 32,
                    left: 96,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterXs, vertical: BallotSpace.gutterXs),
                      decoration: BoxDecoration(
                        color: c.error,
                        borderRadius: BorderRadius.circular(BallotRadius.sm),
                      ),
                      child: Text(
                        'SOS N-009',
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
          ),

          // Per-Node Remote Control Deck
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(BallotSpace.pageMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Per-Node Remote Control Deck',
                        style: TextStyle(
                          fontFamily: 'Archivo',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.onSurface,
                        ),
                      ),
                      Text(
                        'HQ AUTH',
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'Source Code Pro',
                          color: c.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: BallotSpace.gutterMd),

                  // Node Card 1: SOS Alert Node
                  if (devices.isNotEmpty) ...[
                    BallotCard(
                      child: Column(
                        children: [
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterLg, vertical: BallotSpace.gutterMd),
                            title: Text(
                              'NODE-009 · Precinct-09',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: c.onSurface),
                            ),
                            subtitle: Text(
                              'SOS ACTIVE · 38.8951° N, 77.0364° W',
                              style: TextStyle(
                                fontSize: 11,
                                fontFamily: 'Source Code Pro',
                                color: c.error,
                              ),
                            ),
                            trailing: BallotPrimaryButton(
                              onPressed: () {},
                              child: const Text('Inspect'),
                            ),
                          ),
                          const SizedBox(height: BallotSpace.gutterMd),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 6,
                              childAspectRatio: 0.8,
                              crossAxisSpacing: BallotSpace.gutterXs,
                              mainAxisSpacing: BallotSpace.gutterXs,
                            ),
                            itemCount: 6,
                            itemBuilder: (context, index) {
                              final actions = [
                                {'icon': Icons.videocam_off, 'label': 'Kill Cam', 'color': c.surfaceContainerLow, 'textColor': c.onSurface},
                                {'icon': Icons.mic_off, 'label': 'Kill Mic', 'color': c.surfaceContainerLow, 'textColor': c.onSurface},
                                {'icon': Icons.my_location, 'label': 'Ping GPS', 'color': c.surfaceContainerLow, 'textColor': c.onSurface},
                                {'icon': Icons.radio_button_checked, 'label': 'Record', 'color': c.secondaryContainer, 'textColor': c.onSecondaryContainer},
                                {'icon': Icons.lock, 'label': 'Lock', 'color': c.tertiaryContainer, 'textColor': c.onTertiaryContainer},
                                {'icon': Icons.delete_forever, 'label': 'Wipe', 'color': c.error, 'textColor': c.onError},
                              ];
                              final action = actions[index];
                              return Container(
                                padding: const EdgeInsets.symmetric(vertical: BallotSpace.gutterSm),
                                decoration: BoxDecoration(
                                  color: action['color'] as Color,
                                  borderRadius: BorderRadius.circular(BallotRadius.md),
                                  border: action['color'] == c.surfaceContainerLow
                                      ? Border.all(color: c.outlineVariant, width: 1)
                                      : null,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(action['icon'] as IconData, size: 20, color: action['textColor'] as Color),
                                    const SizedBox(height: BallotSpace.gutterXs),
                                    Text(
                                      action['label'] as String,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.3,
                                        color: action['textColor'] as Color,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: BallotSpace.gutterMd),

                    // Node Card 2: Normal Node
                    BallotCard(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: BallotSpace.gutterLg, vertical: BallotSpace.gutterMd),
                        title: Text(
                          'NODE-041 · Precinct-14 North',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: c.onSurface),
                        ),
                        subtitle: Text(
                          'VERIFIED · BATTERY 84%',
                          style: TextStyle(
                            fontSize: 11,
                            fontFamily: 'Source Code Pro',
                            color: c.onSurfaceVariant,
                          ),
                        ),
                        trailing: OutlinedButton(
                          onPressed: () {},
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.primary,
                            side: BorderSide(color: c.outlineVariant),
                            padding: const EdgeInsets.symmetric(vertical: BallotSpace.gutterXs),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BallotRadius.sm)),
                          ),
                          child: const Text('Control', style: TextStyle(fontSize: 11)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
