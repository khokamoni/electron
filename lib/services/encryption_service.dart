import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;

/// Provides AES-256-CBC encryption with per-message random IVs for
/// securing message payloads before they leave the device.
class EncryptionService {
  EncryptionService._();

  /// Derive room key from org secret and room ID.
  /// Org secret can be configured via build dart-define or environment variable.
  static enc.Key _deriveRoomKey(String roomId, String orgSecret) {
    final digest = sha256.convert(utf8.encode('$orgSecret:$roomId:ELECTGUARD_AES256'));
    return enc.Key(Uint8List.fromList(digest.bytes));
  }

  /// Get the organization secret from build config or fallback to default.
  /// Should be configured with: `--dart-define=ELECTGUARD_ORG_KEY=your-secret-key`
  static String _getOrgSecret() {
    // Try to read from build constants first
    const String defaultSecret = 'ELECTGUARD_ORG_KEY_V2';

    // Check if configured via Flutter build flag
    // This can be set at build time: flutter run --dart-define=ELECTGUARD_ORG_KEY=my-secret
    final String buildDefine = String.fromEnvironment('ELECTGUARD_ORG_KEY', defaultValue: '');

    if (buildDefine.isNotEmpty && buildDefine != defaultSecret) {
      return buildDefine;
    }

    // Fall back to default (should be replaced in production deployment)
    return defaultSecret;
  }

  /// Encrypts [plaintext] for [roomId] using the configured org secret.
  /// The org secret derives the AES-256 key via: sha256(orgSecret + ":" + roomId + ":ELECTGUARD_AES256")
  static String encryptPayload({
    required String plaintext,
    required String roomId,
  }) {
    final orgSecret = _getOrgSecret();
    final key = _deriveRoomKey(roomId, orgSecret);
    final iv = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encrypt(plaintext, iv: iv);
    return '${iv.base64}:${encrypted.base64}';
  }

  /// Decrypts `iv_base64:cipher_base64` for [roomId] using the configured org secret.
  /// Returns the original string if it is not in encrypted envelope format.
  static String decryptPayload({
    required String payload,
    required String roomId,
  }) {
    final parts = payload.split(':');
    if (parts.length != 2) return payload;
    try {
      final orgSecret = _getOrgSecret();
      final key = _deriveRoomKey(roomId, orgSecret);
      final iv = enc.IV.fromBase64(parts[0]);
      final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
      return encrypter.decrypt64(parts[1], iv: iv);
    } catch (_) {
      return payload;
    }
  }
}
