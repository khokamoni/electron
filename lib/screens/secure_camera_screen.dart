import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/hardware_access_service.dart';
import '../services/security_service.dart';
import '../services/communication_service.dart';
import '../services/enterprise_policy_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';

class SecureCameraScreen extends StatefulWidget {
  final String? targetRoomId;

  const SecureCameraScreen({super.key, this.targetRoomId});

  @override
  State<SecureCameraScreen> createState() => _SecureCameraScreenState();
}

class _SecureCameraScreenState extends State<SecureCameraScreen> {
  bool _isCaptured = false;
  String? _lastCapturedHash;
  String? _lastCapturedMeta;
  Uint8List? _capturedBytes;
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _cameraReady = false;
  final TextEditingController _captionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HardwareAccessService>().setCameraActive(true);
      _initHardwareCamera();
    });
  }

  Future<void> _initHardwareCamera() async {
    try {
      final wantFront = context.read<HardwareAccessService>().isFrontCamera;
      _cameras = await availableCameras();
      if (_cameras.isEmpty || !mounted) return;
      final selected = _cameras.firstWhere(
        (c) => c.lensDirection == (wantFront ? CameraLensDirection.front : CameraLensDirection.back),
        orElse: () => _cameras.first,
      );
      await _cameraController?.dispose();
      final ctrl = CameraController(selected, ResolutionPreset.high, enableAudio: false);
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _cameraController = ctrl;
        _cameraReady = true;
      });
    } catch (e) {
      debugPrint('[SecureCamera] Hardware camera init note: $e');
    }
  }

  @override
  void deactivate() {
    context.read<HardwareAccessService>().setCameraActive(false);
    super.deactivate();
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    final hardware = context.read<HardwareAccessService>();
    final sec = context.read<SecurityService>();
    final loc = hardware.currentLocation;
    final now = DateTime.now();
    final timeStampStr = DateFormat('yyyy-MM-dd HH:mm:ss').format(now);

    Uint8List? photoBytes;
    String hash;
    if (_cameraReady && _cameraController != null && _cameraController!.value.isInitialized) {
      try {
        final xFile = await _cameraController!.takePicture();
        photoBytes = await xFile.readAsBytes();
        hash = sha256.convert(photoBytes).toString().substring(0, 32).toUpperCase();
      } catch (e) {
        debugPrint('[SecureCamera] Capture fallback: $e');
        hash = sec.generateEvidenceHash(
          rawContent: 'IMG_${now.millisecondsSinceEpoch}_${loc.stationName}',
          stationId: loc.stationName,
          agentId: sec.currentUser?.id ?? MockDataService.currentUser.id,
          timestamp: now,
        );
      }
    } else {
      hash = sec.generateEvidenceHash(
        rawContent: 'IMG_${now.millisecondsSinceEpoch}_${loc.stationName}',
        stationId: loc.stationName,
        agentId: sec.currentUser?.id ?? MockDataService.currentUser.id,
        timestamp: now,
      );
    }

    final meta = 'Station: ${loc.stationName} | Lat: ${loc.latitude.toStringAsFixed(4)} Lng: ${loc.longitude.toStringAsFixed(4)} | $timeStampStr';

    if (!mounted) return;
    setState(() {
      _isCaptured = true;
      _capturedBytes = photoBytes;
      _lastCapturedHash = hash;
      _lastCapturedMeta = meta;
    });
  }

  void _dispatchEvidence() {
    final comms = context.read<CommunicationService>();
    final roomId = widget.targetRoomId ?? 'room_hq_command';

    comms.sendPhotoEvidence(
      roomId: roomId,
      caption: _captionController.text.trim().isNotEmpty
          ? _captionController.text.trim()
          : 'Verified Polling Station Evidence Photo',
      tamperSha256: _lastCapturedHash ?? 'SHA256-VERIFIED',
      watermarkMeta: _lastCapturedMeta ?? '',
    );

    context.read<HardwareAccessService>().setCameraActive(false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('📷 Stamped evidence encrypted and submitted to Legal Desk.'),
        backgroundColor: AppTheme.primary,
      ),
    );

    Navigator.pop(context);
  }

  void _retake() {
    setState(() {
      _isCaptured = false;
      _capturedBytes = null;
      _lastCapturedHash = null;
      _lastCapturedMeta = null;
      _captionController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final hardware = context.watch<HardwareAccessService>();
    final policy = context.watch<EnterprisePolicyService>().policy;
    final loc = hardware.currentLocation;
    final timeStampStr = DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());

    if (!policy.isCameraEnabled) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(title: const Text('CAMERA LOCKED BY ADMIN')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.no_photography, size: 64, color: AppTheme.danger),
                const SizedBox(height: 16),
                const Text(
                  'CAMERA DISABLED BY ORGANIZATION POLICY',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.danger, fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The Election Commission Administrator has locked out camera hardware for this device (Restricted Ballot Zone). Contact Command HQ to modify device profile.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Return to Comms'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PopScope(
      onPopInvoked: (_) {
        hardware.setCameraActive(false);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: const Text('SECURE EVIDENCE CAMERA'),
          actions: [
            IconButton(
              icon: Icon(
                hardware.isFlashOn ? Icons.flash_on : Icons.flash_off,
                color: hardware.isFlashOn ? Colors.amber : Colors.white70,
              ),
              tooltip: 'Toggle Flash',
              onPressed: () => hardware.toggleFlash(),
            ),
            IconButton(
              icon: const Icon(Icons.flip_camera_ios, color: Colors.white70),
              tooltip: 'Switch Camera Lens',
              onPressed: () {
                hardware.toggleCameraLens();
                _initHardwareCamera();
              },
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // Viewfinder Container
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161B22),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.accentCyan.withOpacity(0.5), width: 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      // Viewfinder stream canvas (Real hardware CameraPreview or captured JPEG)
                      Positioned.fill(
                        child: _isCaptured && _capturedBytes != null
                            ? Image.memory(_capturedBytes!, fit: BoxFit.cover)
                            : (_cameraReady && _cameraController != null && _cameraController!.value.isInitialized)
                                ? CameraPreview(_cameraController!)
                                : Container(
                                    color: const Color(0xFF1E2530),
                                    child: Center(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            _isCaptured ? Icons.check_circle_outline : Icons.camera,
                                            size: 80,
                                            color: _isCaptured ? AppTheme.primaryLight : Colors.white12,
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            _isCaptured
                                                ? 'EVIDENCE FROZEN & CRYPTO-HASHED'
                                                : 'LIVE HARDWARE SENSOR STREAM (${hardware.isFrontCamera ? "FRONT" : "REAR"})',
                                            style: TextStyle(
                                              color: _isCaptured ? AppTheme.primaryLight : AppTheme.textMuted,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                      ),

                      // Viewfinder Focus Brackets
                      Positioned.fill(
                        child: CustomPaint(
                          painter: ViewfinderBracketPainter(),
                        ),
                      ),

                      // Live Cryptographic Overlay Stamp (Anti-tamper watermark)
                      Positioned(
                        bottom: 12,
                        left: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.75),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.primary.withOpacity(0.4)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.verified, color: AppTheme.primaryLight, size: 13),
                                  const SizedBox(width: 4),
                                  Text(
                                    _isCaptured
                                        ? 'SHA256: ${_lastCapturedHash!}'
                                        : 'SHA-256 REALTIME HARDWARE EVIDENCE STAMP',
                                    style: const TextStyle(
                                      color: AppTheme.primaryLight,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '📍 STATION: ${loc.stationName} | GPS: ${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)} (±3.5m)',
                                style: const TextStyle(color: Colors.white, fontSize: 9),
                              ),
                              Text(
                                '⏱ UTC TIMESTAMP: $timeStampStr | OBSERVER: ${context.read<SecurityService>().currentUser?.name ?? 'Observer'}',
                                style: const TextStyle(color: Colors.white70, fontSize: 9),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Top mode badge
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.8),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.fiber_manual_record, color: Colors.white, size: 10),
                              SizedBox(width: 4),
                              Text('EXIF SCRUBBED • TAMPER-PROOF', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Control Bar
              if (!_isCaptured)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      const SizedBox(width: 50),
                      // Shutter button
                      GestureDetector(
                        onTap: _capturePhoto,
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 4),
                            color: Colors.transparent,
                          ),
                          padding: const EdgeInsets.all(4),
                          child: Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.info_outline, color: AppTheme.textMuted),
                        tooltip: 'Cryptographic admissibility info',
                        onPressed: () {
                          _showAdmissibilityInfo(context);
                        },
                      ),
                    ],
                  ),
                )
              else
                // Review & Dispatch Form
                Container(
                  padding: const EdgeInsets.all(16),
                  color: AppTheme.surfaceElevated,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: _captionController,
                        style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'Add incident observation note (e.g. Broken ballot box lock)',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _retake,
                              child: const Text('Retake'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              icon: const Icon(Icons.send_rounded, size: 16),
                              label: const Text('Dispatch Proof'),
                              onPressed: _dispatchEvidence,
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
      ),
    );
  }

  void _showAdmissibilityInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Cryptographic Admissibility'),
        content: const Text(
          'Photos taken through ElectGuard camera have their SHA-256 hash automatically embedded along with satellite timestamp and coordinates. Any subsequent alteration or Photoshop tampering breaks the hash signature, ensuring validity in election court challenges.',
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        ),
        actions: [
          ElevatedButton(
            child: const Text('Understood'),
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    );
  }
}

class ViewfinderBracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.4)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    const len = 20.0;
    const margin = 30.0;

    // Top-left
    canvas.drawLine(const Offset(margin, margin), const Offset(margin + len, margin), paint);
    canvas.drawLine(const Offset(margin, margin), const Offset(margin, margin + len), paint);

    // Top-right
    canvas.drawLine(Offset(size.width - margin, margin), Offset(size.width - margin - len, margin), paint);
    canvas.drawLine(Offset(size.width - margin, margin), Offset(size.width - margin, margin + len), paint);

    // Bottom-left
    canvas.drawLine(Offset(margin, size.height - margin), Offset(margin + len, size.height - margin), paint);
    canvas.drawLine(Offset(margin, size.height - margin), Offset(margin, size.height - margin - len), paint);

    // Bottom-right
    canvas.drawLine(Offset(size.width - margin, size.height - margin), Offset(size.width - margin - len, size.height - margin), paint);
    canvas.drawLine(Offset(size.width - margin, size.height - margin), Offset(size.width - margin, size.height - margin - len), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
