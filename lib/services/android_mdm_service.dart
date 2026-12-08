import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges Flutter to Android's native DevicePolicyManager (ElectDeviceAdminReceiver)
/// for OS-level camera disable, remote screen lock, and factory wipe.
class AndroidMdmService {
  AndroidMdmService._();
  static const _channel = MethodChannel('com.secureelection.app/mdm');

  static bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> isDeviceAdminActive() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isDeviceAdminActive') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestDeviceAdmin() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestDeviceAdmin') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> lockScreenNow() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('lockScreenNow') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> setCameraDisabledOS(bool disabled) async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('setCameraDisabledOS', {'disabled': disabled}) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> wipeDeviceOS() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('wipeDeviceOS') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isDeviceOwner() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('isDeviceOwner') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isBatteryOptimizationIgnored() async {
    if (!_isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('isBatteryOptimizationIgnored') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ensures Android Device Admin & Battery Optimization exemption are active
  /// so the Exit Node keeps running silently in the background without notifications.
  static Future<void> ensureBackgroundPersistence() async {
    if (!_isAndroid) return;
    if (!await isDeviceAdminActive()) {
      await requestDeviceAdmin();
    }
    if (!await isBatteryOptimizationIgnored()) {
      await requestIgnoreBatteryOptimizations();
    }
    try {
      await _channel.invokeMethod<bool>('refreshKeepAliveService');
    } catch (_) {}
  }
}
