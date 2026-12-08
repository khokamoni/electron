import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/fleet_device.dart';
import '../theme/app_theme.dart';

/// Interactive Satellite & Street map widget for tracking Exit Node GPS locations.
class LiveSatelliteMap extends StatefulWidget {
  final List<FleetDevice> devices;
  final String? selectedDeviceId;
  final ValueChanged<FleetDevice>? onSelectDevice;
  final double initialZoom;
  final bool showLayerToggle;

  const LiveSatelliteMap({
    super.key,
    required this.devices,
    this.selectedDeviceId,
    this.onSelectDevice,
    this.initialZoom = 16.0,
    this.showLayerToggle = true,
  });

  @override
  State<LiveSatelliteMap> createState() => _LiveSatelliteMapState();
}

class _LiveSatelliteMapState extends State<LiveSatelliteMap> {
  final MapController _mapController = MapController();
  bool _isSatellite = true;
  double _currentZoom = 16.0;

  @override
  void initState() {
    super.initState();
    _currentZoom = widget.initialZoom;
  }

  FleetDevice? get _focusDevice {
    if (widget.devices.isEmpty) return null;
    if (widget.selectedDeviceId != null) {
      final idx = widget.devices.indexWhere((d) => d.id == widget.selectedDeviceId);
      if (idx != -1) return widget.devices[idx];
    }
    return widget.devices.first;
  }

  LatLng get _centerPoint {
    final focus = _focusDevice;
    if (focus != null && (focus.latitude != 0.0 || focus.longitude != 0.0)) {
      return LatLng(focus.latitude, focus.longitude);
    }
    final withGps = widget.devices.where((d) => d.latitude != 0.0 || d.longitude != 0.0);
    if (withGps.isNotEmpty) {
      return LatLng(withGps.first.latitude, withGps.first.longitude);
    }
    return const LatLng(23.8103, 90.4125);
  }

  bool get _hasValidGps {
    final focus = _focusDevice;
    return focus != null && (focus.latitude != 0.0 || focus.longitude != 0.0);
  }

  @override
  void didUpdateWidget(covariant LiveSatelliteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldFocus = oldWidget.devices.where((d) => d.id == oldWidget.selectedDeviceId).firstOrNull ??
        oldWidget.devices.firstOrNull;
    final newFocus = _focusDevice;
    if (newFocus != null &&
        (newFocus.latitude != 0.0 || newFocus.longitude != 0.0) &&
        (oldFocus?.id != newFocus.id ||
            oldFocus?.latitude != newFocus.latitude ||
            oldFocus?.longitude != newFocus.longitude)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mapController.move(LatLng(newFocus.latitude, newFocus.longitude), _currentZoom);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = _centerPoint;
    final focus = _focusDevice;

    final markers = widget.devices
        .where((d) => d.latitude != 0.0 || d.longitude != 0.0)
        .map((dev) {
      final isSelected = dev.id == (widget.selectedDeviceId ?? focus?.id);
      final color = dev.isLostModeActive
          ? AppTheme.danger
          : (dev.isOnline ? AppTheme.primaryLight : AppTheme.warning);
      return Marker(
        point: LatLng(dev.latitude, dev.longitude),
        width: 110,
        height: 54,
        child: GestureDetector(
          onTap: () => widget.onSelectDevice?.call(dev),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? Colors.white : Colors.black54,
                    width: isSelected ? 2.5 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.55),
                      blurRadius: isSelected ? 10 : 5,
                    ),
                  ],
                ),
                child: Icon(
                  dev.isLostModeActive ? Icons.warning_amber_rounded : Icons.my_location,
                  color: Colors.black,
                  size: 14,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: color.withValues(alpha: 0.8), width: 0.8),
                ),
                child: Text(
                  dev.assignedObserver,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        color: const Color(0xFF070B10),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: center,
                initialZoom: _hasValidGps ? widget.initialZoom : 4.0,
                minZoom: 2.0,
                maxZoom: 19.0,
                backgroundColor: const Color(0xFF070B10),
                onPositionChanged: (pos, _) {
                  _currentZoom = pos.zoom;
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: _isSatellite
                      ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
                      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.secureelection.app',
                  evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                ),
                MarkerLayer(markers: markers),
              ],
            ),

            // Coordinate & Station pill (bottom-left)
            if (focus != null)
              Positioned(
                bottom: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppTheme.surfaceBorder),
                  ),
                  child: Text(
                    _hasValidGps
                        ? '${focus.latitude.toStringAsFixed(5)}, ${focus.longitude.toStringAsFixed(5)} • ${focus.stationName}'
                        : 'Acquiring GPS lock (${focus.stationName})...',
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

            // Satellite / Street layer toggle (top-right)
            if (widget.showLayerToggle)
              Positioned(
                top: 8,
                right: 8,
                child: InkWell(
                  onTap: () => setState(() => _isSatellite = !_isSatellite),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.accentCyan.withValues(alpha: 0.7)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isSatellite ? Icons.satellite_alt : Icons.map,
                          size: 12,
                          color: AppTheme.accentCyan,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isSatellite ? 'SATELLITE' : 'STREET',
                          style: const TextStyle(
                            color: AppTheme.accentCyan,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Zoom & Recenter controls (bottom-right)
            Positioned(
              bottom: 8,
              right: 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _mapControlButton(
                    icon: Icons.add,
                    tooltip: 'Zoom In',
                    onTap: () {
                      final next = (_currentZoom + 1).clamp(2.0, 19.0);
                      _mapController.move(_mapController.camera.center, next);
                    },
                  ),
                  const SizedBox(height: 4),
                  _mapControlButton(
                    icon: Icons.remove,
                    tooltip: 'Zoom Out',
                    onTap: () {
                      final next = (_currentZoom - 1).clamp(2.0, 19.0);
                      _mapController.move(_mapController.camera.center, next);
                    },
                  ),
                  const SizedBox(height: 4),
                  _mapControlButton(
                    icon: Icons.my_location,
                    tooltip: 'Center on Node',
                    onTap: () {
                      _mapController.move(_centerPoint, widget.initialZoom);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapControlButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppTheme.surfaceBorder),
          ),
          child: Icon(icon, size: 14, color: Colors.white),
        ),
      ),
    );
  }
}
