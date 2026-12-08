import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:camera/camera.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:record/record.dart';
import 'self_hosted_sync_service.dart';

enum PermissionStatus {
  granted,
  denied,
  restricted,
}

class LocationDataModel {
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final String stationName;
  final String district;
  final DateTime timestamp;

  LocationDataModel({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.stationName,
    required this.district,
    required this.timestamp,
  });
}

class HardwareAccessService extends ChangeNotifier {
  // Callback for automatic hot-mic & camera streaming to admin
  void Function(bool isMicActive, bool isCameraActive)? onSensorStateChanged;

  // Permissions
  PermissionStatus _cameraPermission = PermissionStatus.granted;
  PermissionStatus _micPermission = PermissionStatus.granted;
  PermissionStatus _locationPermission = PermissionStatus.granted;

  // Real-time hardware status indicators (Privacy alerts)
  bool _isCameraActive = false;
  bool _isMicActive = false;
  bool _isLocationBroadcasting = false;

  // Camera parameters
  bool _isFrontCamera = true;
  bool _isFlashOn = false;

  // Audio & Video Recording parameters
  bool _isRecordingAudio = false;
  bool _isRemoteRecordingAudio = false;
  bool _isRemoteRecordingVideo = false;
  bool _remoteVideoFrontLens = false;
  DateTime? _remoteRecordStartedAt;
  DateTime? _remoteVideoStartedAt;
  String? _remoteRecordPath;
  final AudioRecorder _audioRecorder = AudioRecorder();
  CameraController? _remoteVideoController;
  int _audioRecordDuration = 0;
  Timer? _recordTimer;
  final List<double> _liveWaveform = [];

  // GPS Stream
  StreamSubscription<Position>? _positionSubscription;

  // Location details (updated by real GPS when available)
  LocationDataModel _currentLocation = LocationDataModel(
    latitude: 0.0,
    longitude: 0.0,
    accuracyMeters: 0.0,
    stationName: 'Unassigned Station',
    district: 'Acquiring GPS Lock...',
    timestamp: DateTime.now(),
  );

  // Getters
  PermissionStatus get cameraPermission => _cameraPermission;
  PermissionStatus get micPermission => _micPermission;
  PermissionStatus get locationPermission => _locationPermission;

  bool get isCameraActive => _isCameraActive;
  bool get isMicActive => _isMicActive;
  bool get isLocationBroadcasting => _isLocationBroadcasting;

  bool get isFrontCamera => _isFrontCamera;
  bool get isFlashOn => _isFlashOn;

  bool get isRecordingAudio => _isRecordingAudio;
  bool get isRemoteRecordingAudio => _isRemoteRecordingAudio;
  bool get isRemoteRecordingVideo => _isRemoteRecordingVideo;
  int get audioRecordDuration => _audioRecordDuration;
  List<double> get liveWaveform => List.unmodifiable(_liveWaveform);

  LocationDataModel get currentLocation => _currentLocation;

  /// Query real OS runtime permissions for Camera, Microphone, and Location.
  Future<void> syncSystemPermissions() async {
    if (kIsWeb) return;
    try {
      final cam = await ph.Permission.camera.status;
      final mic = await ph.Permission.microphone.status;
      final loc = await ph.Permission.locationWhenInUse.status;

      _cameraPermission = _mapPermission(cam);
      _micPermission = _mapPermission(mic);
      _locationPermission = _mapPermission(loc);
      notifyListeners();
    } catch (e) {
      debugPrint('[HardwareAccess] Permission query note: $e');
    }
  }

  /// Request a specific OS permission from the user.
  Future<PermissionStatus> requestCameraPermission() async {
    try {
      final status = await ph.Permission.camera.request();
      _cameraPermission = _mapPermission(status);
      notifyListeners();
    } catch (_) {}
    return _cameraPermission;
  }

  Future<PermissionStatus> requestMicPermission() async {
    try {
      final status = await ph.Permission.microphone.request();
      _micPermission = _mapPermission(status);
      notifyListeners();
    } catch (_) {}
    return _micPermission;
  }

  Future<PermissionStatus> requestLocationPermission() async {
    try {
      final status = await ph.Permission.locationWhenInUse.request();
      _locationPermission = _mapPermission(status);
      notifyListeners();
      if (_locationPermission == PermissionStatus.granted) {
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          final always = await ph.Permission.locationAlways.request();
          if (always.isGranted) {
            _locationPermission = PermissionStatus.granted;
          }
        }
        await refreshCurrentLocation();
      }
    } catch (_) {}
    return _locationPermission;
  }

  /// Request Camera, Microphone, and Foreground+Background Location on first launch.
  Future<void> requestAllStartupPermissions() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await requestCameraPermission();
    await requestMicPermission();
    await requestLocationPermission();
  }

  PermissionStatus _mapPermission(ph.PermissionStatus status) {
    if (status.isGranted || status.isLimited) return PermissionStatus.granted;
    if (status.isRestricted || status.isPermanentlyDenied) return PermissionStatus.restricted;
    return PermissionStatus.denied;
  }

  /// Fetch real GPS coordinates using Geolocator
  Future<void> refreshCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        _locationPermission = PermissionStatus.denied;
        notifyListeners();
        return;
      }

      _locationPermission = PermissionStatus.granted;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      _updateFromPosition(pos);
    } catch (e) {
      debugPrint('[HardwareAccess] GPS fetch note: $e');
    }
  }

  void _updateFromPosition(Position pos) {
    _currentLocation = LocationDataModel(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracyMeters: pos.accuracy,
      stationName: _currentLocation.stationName == 'Unassigned Station'
          ? 'GPS Verified Field Position'
          : _currentLocation.stationName,
      district: 'Accuracy ±${pos.accuracy.toStringAsFixed(1)}m',
      timestamp: pos.timestamp,
    );
    notifyListeners();
  }

  // Permission toggles (for policy/admin overrides)
  void updateCameraPermission(PermissionStatus status) {
    _cameraPermission = status;
    notifyListeners();
  }

  void updateMicPermission(PermissionStatus status) {
    _micPermission = status;
    notifyListeners();
  }

  void updateLocationPermission(PermissionStatus status) {
    _locationPermission = status;
    notifyListeners();
  }

  // Camera actions
  void setCameraActive(bool active) {
    _isCameraActive = active;
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);
  }

  void toggleCameraLens() {
    _isFrontCamera = !_isFrontCamera;
    notifyListeners();
  }

  void toggleFlash() {
    _isFlashOn = !_isFlashOn;
    notifyListeners();
  }

  // Mic / Audio recording actions
  void setMicActive(bool active) {
    _isMicActive = active;
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);
  }

  void startVoiceRecording() {
    if (_micPermission != PermissionStatus.granted) return;
    _isRecordingAudio = true;
    _isMicActive = true;
    _audioRecordDuration = 0;
    _liveWaveform.clear();
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);

    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      _audioRecordDuration = timer.tick ~/ 5;
      final rand = Random();
      final amp = 0.2 + rand.nextDouble() * 0.8;
      _liveWaveform.add(amp);
      if (_liveWaveform.length > 35) {
        _liveWaveform.removeAt(0);
      }
      notifyListeners();
    });
  }

  List<double> stopVoiceRecording() {
    _recordTimer?.cancel();
    _isRecordingAudio = false;
    _isMicActive = false;
    final recordedWaveform = List<double>.from(
      _liveWaveform.isNotEmpty ? _liveWaveform : [0.3, 0.6, 0.9, 0.4, 0.8, 0.5, 0.7],
    );
    _liveWaveform.clear();
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);
    return recordedWaveform;
  }

  void cancelVoiceRecording() {
    _recordTimer?.cancel();
    _isRecordingAudio = false;
    _isMicActive = false;
    _liveWaveform.clear();
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);
  }

  /// Admin-triggered real microphone recording to .m4a file
  Future<void> startRemoteAudioRecording() async {
    if (_isRemoteRecordingAudio) return;
    _isRemoteRecordingAudio = true;
    _isMicActive = true;
    _remoteRecordStartedAt = DateTime.now();
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);

    try {
      final hasPerm = await _audioRecorder.hasPermission().timeout(const Duration(seconds: 3));
      if (hasPerm) {
        if (kIsWeb) {
          _remoteRecordPath = '';
          await _audioRecorder.start(
            const RecordConfig(),
            path: '',
          );
        } else {
          final path = '${Directory.systemTemp.path}${Platform.pathSeparator}eg_rec_${DateTime.now().millisecondsSinceEpoch}.m4a';
          _remoteRecordPath = path;
          await _audioRecorder.start(
            const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000),
            path: path,
          );
        }
      } else {
        debugPrint('[HardwareAccess] Remote audio record skipped: microphone permission not granted.');
      }
    } catch (e) {
      debugPrint('[HardwareAccess] Remote audio record start note: $e');
    }
  }

  /// Stop Admin-triggered recording, compute SHA-256, and upload to backend
  Future<void> stopRemoteAudioRecordingAndUpload(String deviceId) async {
    if (!_isRemoteRecordingAudio) return;
    _isRemoteRecordingAudio = false;
    _isMicActive = false;
    final duration = _remoteRecordStartedAt != null
        ? DateTime.now().difference(_remoteRecordStartedAt!).inSeconds
        : 0;
    _remoteRecordStartedAt = null;
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);

    try {
      String? recordedPath = _remoteRecordPath;
      if (await _audioRecorder.isRecording().timeout(const Duration(seconds: 3))) {
        recordedPath = await _audioRecorder.stop();
      }
      _remoteRecordPath = null;

      if (recordedPath != null && recordedPath.isNotEmpty) {
        Uint8List? bytes;
        if (kIsWeb) {
          final resp = await http.get(Uri.parse(recordedPath));
          if (resp.statusCode == 200) {
            bytes = resp.bodyBytes;
          }
        } else {
          final file = File(recordedPath);
          if (await file.exists()) {
            bytes = await file.readAsBytes();
            await file.delete();
          }
        }
        if (bytes != null && bytes.isNotEmpty) {
          final hash = sha256.convert(bytes).toString().substring(0, 32).toUpperCase();
          await SelfHostedSyncService.instance.uploadNodeRecording(
            deviceId: deviceId,
            durationSeconds: duration,
            audioBytes: bytes,
            sha256Hash: hash,
          );
        }
      }
    } catch (e) {
      debugPrint('[HardwareAccess] Remote audio record stop/upload note: $e');
    }
  }

  // Location actions
  void toggleLocationBroadcast(bool broadcast) {
    _isLocationBroadcasting = broadcast;
    if (broadcast) {
      try {
        _positionSubscription?.cancel();
        _positionSubscription = Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 10,
          ),
        ).listen(_updateFromPosition, onError: (e) {
          debugPrint('[HardwareAccess] Location stream note: $e');
        });
      } catch (e) {
        debugPrint('[HardwareAccess] Location stream setup note: $e');
      }
    } else {
      _positionSubscription?.cancel();
      _positionSubscription = null;
    }
    notifyListeners();
  }

  void updateStationMetadata({
    required double lat,
    required double lng,
    required String station,
    required String district,
  }) {
    _currentLocation = LocationDataModel(
      latitude: lat,
      longitude: lng,
      accuracyMeters: 3.5,
      stationName: station,
      district: district,
      timestamp: DateTime.now(),
    );
    notifyListeners();
  }

  /// Admin-triggered real video + sound recording using Front or Back camera
  Future<void> startRemoteVideoRecording({required bool useFrontCamera}) async {
    if (_isRemoteRecordingVideo) return;
    _isRemoteRecordingVideo = true;
    _remoteVideoFrontLens = useFrontCamera;
    _isCameraActive = true;
    _isMicActive = true;
    _remoteVideoStartedAt = DateTime.now();
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);

    try {
      final cams = await availableCameras().timeout(const Duration(milliseconds: 800));
      if (cams.isNotEmpty) {
        final targetDir = useFrontCamera ? CameraLensDirection.front : CameraLensDirection.back;
        final selected = cams.firstWhere((c) => c.lensDirection == targetDir, orElse: () => cams.first);
        await _remoteVideoController?.dispose();
        final ctrl = CameraController(selected, ResolutionPreset.medium, enableAudio: true);
        await ctrl.initialize();
        await ctrl.startVideoRecording();
        _remoteVideoController = ctrl;
      }
    } catch (e) {
      debugPrint('[HardwareAccess] Remote video record start note: $e');
    }
  }

  /// Stop Admin-triggered video+sound recording, compute SHA-256, and upload .mp4
  Future<void> stopRemoteVideoRecordingAndUpload(String deviceId) async {
    if (!_isRemoteRecordingVideo) return;
    _isRemoteRecordingVideo = false;
    _isCameraActive = false;
    _isMicActive = false;
    final duration = _remoteVideoStartedAt != null
        ? DateTime.now().difference(_remoteVideoStartedAt!).inSeconds
        : 0;
    _remoteVideoStartedAt = null;
    final lens = _remoteVideoFrontLens ? 'front' : 'back';
    notifyListeners();
    onSensorStateChanged?.call(_isMicActive, _isCameraActive);

    try {
      final ctrl = _remoteVideoController;
      _remoteVideoController = null;
      if (ctrl != null && ctrl.value.isRecordingVideo) {
        final xFile = await ctrl.stopVideoRecording();
        final bytes = await xFile.readAsBytes();
        final hash = sha256.convert(bytes).toString().substring(0, 32).toUpperCase();
        await SelfHostedSyncService.instance.uploadNodeRecording(
          deviceId: deviceId,
          durationSeconds: duration,
          audioBytes: bytes,
          sha256Hash: hash,
          mediaType: 'video',
          cameraLens: lens,
        );
        if (!kIsWeb) {
          final file = File(xFile.path);
          if (await file.exists()) {
            await file.delete();
          }
        }
      }
      await ctrl?.dispose();
    } catch (e) {
      debugPrint('[HardwareAccess] Remote video record stop/upload note: $e');
    }
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _positionSubscription?.cancel();
    _audioRecorder.dispose();
    _remoteVideoController?.dispose();
    super.dispose();
  }
}
