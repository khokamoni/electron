import 'package:flutter_test/flutter_test.dart';
import 'package:elect_guard/models/user_profile.dart';
import 'package:elect_guard/services/security_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SecurityService provisions hashed PINs, verifies admin/duress, and wipes cleanly',
      (WidgetTester tester) async {
    final sec = SecurityService();
    await sec.provisionPins(masterPin: '4821', duressPin: '9110', adminPin: '8420');

    expect(sec.isProvisioned, isTrue);
    expect(sec.authenticateWithPin('0000'), isFalse);
    expect(sec.authenticateWithPin('4821'), isTrue);
    expect(sec.lockState, equals(AppLockState.unlocked));

    // Duress PIN switches to the decoy state.
    expect(sec.authenticateWithPin('9110'), isTrue);
    expect(sec.isDecoy, isTrue);

    // Admin PIN verification is independent of the session PIN.
    expect(sec.verifyAdminPin('8420'), isTrue);
    expect(sec.verifyAdminPin('1337'), isFalse);

    await sec.executePanicWipe();
    expect(sec.isWiped, isTrue);
    expect(sec.isProvisioned, isFalse);
    expect(sec.isLocked, isTrue);
  });

  testWidgets('Creates Admin and Exit Node users, prevents PIN collisions, and routes roles',
      (WidgetTester tester) async {
    final sec = SecurityService();

    final errAdmin = await sec.createUserWithPin(
      name: 'HQ Director',
      entity: 'Central Command',
      accountType: UserAccountType.admin,
      pin: '1122',
    );
    expect(errAdmin, isNull);

    final errExit = await sec.createUserWithPin(
      name: 'Field Observer',
      entity: 'Booth #19',
      accountType: UserAccountType.exitNode,
      pin: '3344',
    );
    expect(errExit, isNull);

    // Duplicate PIN must be rejected.
    final errDup = await sec.createUserWithPin(
      name: 'Duplicate User',
      entity: 'Booth #20',
      accountType: UserAccountType.exitNode,
      pin: '3344',
    );
    expect(errDup, isNotNull);

    // Duress PIN equal to access PIN must be rejected.
    final errDuress = await sec.createUserWithPin(
      name: 'Duress User',
      entity: 'Booth #21',
      accountType: UserAccountType.exitNode,
      pin: '5555',
      duressPin: '5555',
    );
    expect(errDuress, isNotNull);

    // Sign in as Exit Node user.
    expect(sec.authenticateWithPin('3344'), isTrue);
    expect(sec.currentUser?.name, equals('Field Observer'));
    expect(sec.currentUser?.entity, equals('Booth #19'));
    expect(sec.isAdmin, isFalse);

    // Sign in as Admin user.
    expect(sec.authenticateWithPin('1122'), isTrue);
    expect(sec.currentUser?.name, equals('HQ Director'));
    expect(sec.currentUser?.entity, equals('Central Command'));
    expect(sec.isAdmin, isTrue);

    // Admin can reset another user's PIN without learning plaintext.
    final nodeUser = sec.registeredUsers.firstWhere((u) => !u.isAdmin);
    final resetErr = await sec.resetUserPin(userId: nodeUser.id, newPin: '7788');
    expect(resetErr, isNull);
    expect(sec.authenticateWithPin('3344'), isFalse);
    expect(sec.authenticateWithPin('7788'), isTrue);
  });

  testWidgets('generateSafetyNumber is deterministic and generateEvidenceHash is fixed-length',
      (WidgetTester tester) async {
    final a = SecurityService.generateSafetyNumber('usr_1', 'DEV-X');
    final b = SecurityService.generateSafetyNumber('usr_1', 'DEV-X');
    expect(a, equals(b));
    expect(a.split(' ').length, 6);

    final hash = SecurityService.generateEvidenceHash(
      rawContent: 'evidence',
      stationId: 'station-1',
      agentId: 'agent-1',
      timestamp: DateTime(2026, 11, 5),
    );
    expect(hash.length, 32);
    expect(hash, equals(hash.toUpperCase()));
  });
}
