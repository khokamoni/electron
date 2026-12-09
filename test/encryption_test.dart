import 'package:test/test.dart';
import 'package:elect_guard/services/encryption_service.dart';

void main() {
  const roomId = 'room_hq_command';
  const secret = 'Ballot box #42A sealed and verified at 2026-11-05T14:30Z.';

  test('AES-256 encrypts and decrypts payloads per room with random IV', () {
    final cipher1 = EncryptionService.encryptPayload(plaintext: secret, roomId: roomId);
    final cipher2 = EncryptionService.encryptPayload(plaintext: secret, roomId: roomId);

    expect(cipher1, isNot(equals(secret)));
    expect(cipher1, isNot(equals(cipher2))); // Random IV per message
    expect(EncryptionService.decryptPayload(payload: cipher1, roomId: roomId), equals(secret));
    expect(EncryptionService.decryptPayload(payload: cipher2, roomId: roomId), equals(secret));
  });

  test('Different rooms produce different ciphertext for the same plaintext', () {
    final cipherA = EncryptionService.encryptPayload(plaintext: secret, roomId: 'room_a');
    final cipherB = EncryptionService.encryptPayload(plaintext: secret, roomId: 'room_b');

    expect(EncryptionService.decryptPayload(payload: cipherA, roomId: 'room_a'), equals(secret));
    expect(EncryptionService.decryptPayload(payload: cipherB, roomId: 'room_b'), equals(secret));
    // Wrong room key must not decrypt correctly (padding/garbage or exception → fallback).
    final wrong = EncryptionService.decryptPayload(payload: cipherA, roomId: 'room_b');
    expect(wrong, isNot(equals(secret)));
  });

  test('Non-envelope payloads pass through unchanged', () {
    expect(EncryptionService.decryptPayload(payload: 'plain text', roomId: roomId), equals('plain text'));
    expect(EncryptionService.decryptPayload(payload: 'no:colon:here', roomId: roomId), equals('no:colon:here'));
  });

  test('Empty plaintext round-trips', () {
    final cipher = EncryptionService.encryptPayload(plaintext: '', roomId: roomId);
    expect(EncryptionService.decryptPayload(payload: cipher, roomId: roomId), equals(''));
  });
}
