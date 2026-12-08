import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:elect_guard/main.dart';
import 'package:elect_guard/models/user_profile.dart';
import 'package:elect_guard/models/live_device_feed.dart';
import 'package:elect_guard/screens/safety_vault_screen.dart';
import 'package:elect_guard/screens/admin_management_screen.dart';
import 'package:elect_guard/screens/fleet_dashboard_screen.dart';
import 'package:elect_guard/screens/node_detail_control_screen.dart';
import 'package:elect_guard/services/livekit_media_service.dart';
import 'package:elect_guard/services/emergency_dispatch_service.dart';
import 'package:elect_guard/services/hardware_access_service.dart';
import 'package:elect_guard/services/fleet_management_service.dart';
import 'package:elect_guard/services/security_service.dart';
import 'package:elect_guard/services/encryption_service.dart';
import 'package:elect_guard/services/enterprise_policy_service.dart';
import 'package:elect_guard/services/communication_service.dart';
import 'package:elect_guard/services/remote_command_handler.dart';

void main() {
  testWidgets('ElectGuard security lock screen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ElectGuardApp());
    await tester.pumpAndSettle();

    // Verify Lock Screen elements
    expect(find.text('ELECTGUARD'), findsOneWidget);
    expect(find.text('Enter 4-Digit Security PIN'), findsOneWidget);
    expect(find.text('AES-256 E2EE SHIELDED'), findsOneWidget);

    // Verify keypad presence
    expect(find.text('7'), findsWidgets);
    expect(find.text('3'), findsWidgets);
    expect(find.text('9'), findsWidgets);
    expect(find.text('1'), findsWidgets);
  });

  group('Passive Live Safety Feed Auto-Routing Tests (Zero SOS Trigger)', () {
    test('auto-routes mic audio to admin dashboard when mic is on during working hours', () {
      final dispatch = EmergencyDispatchService();

      // Starts clean with no dummy feeds
      expect(dispatch.hasActiveFeeds, isFalse);

      // New device turns on mic during working hours
      dispatch.autoRouteSensorFeed(
        deviceId: 'DEV-OBS-2026-904',
        observerName: 'Election Monitor 01',
        stationName: 'Central Booth #42',
        latitude: 23.8103,
        longitude: 90.4125,
        isMicActive: true,
        isCameraActive: false,
        isWithinWorkingHours: true,
      );

      final feed = dispatch.activeFeeds.firstWhere((f) => f.deviceId == 'DEV-OBS-2026-904');
      expect(feed.feedType, equals(FeedType.audioOnly));
      expect(feed.isMicActive, isTrue);
      expect(feed.isCameraActive, isFalse);
      expect(feed.status, equals(FeedStatus.streaming));

      // Both mic and camera turn on -> audioAndVideo feed
      dispatch.autoRouteSensorFeed(
        deviceId: 'DEV-OBS-2026-904',
        observerName: 'Election Monitor 01',
        stationName: 'Central Booth #42',
        latitude: 23.8103,
        longitude: 90.4125,
        isMicActive: true,
        isCameraActive: true,
        isWithinWorkingHours: true,
      );

      final avFeed = dispatch.activeFeeds.firstWhere((f) => f.deviceId == 'DEV-OBS-2026-904');
      expect(avFeed.feedType, equals(FeedType.audioAndVideo));

      // Admin dispatches aid to device
      dispatch.dispatchAid('DEV-OBS-2026-904', 'Medical response squad deployed');
      final dispatchedFeed = dispatch.activeFeeds.firstWhere((f) => f.deviceId == 'DEV-OBS-2026-904');
      expect(dispatchedFeed.status, equals(FeedStatus.aidDispatched));
      expect(dispatchedFeed.dispatchNotes, contains('Medical response squad'));

      // Both mic and camera deactivated -> auto feed stops
      dispatch.autoRouteSensorFeed(
        deviceId: 'DEV-OBS-2026-904',
        observerName: 'Election Monitor 01',
        stationName: 'Central Booth #42',
        latitude: 23.8103,
        longitude: 90.4125,
        isMicActive: false,
        isCameraActive: false,
        isWithinWorkingHours: true,
      );

      expect(dispatch.activeFeeds.any((f) => f.deviceId == 'DEV-OBS-2026-904'), isFalse);
    });

    test('respects working hours boundary (no passive streaming outside working hours)', () {
      final dispatch = EmergencyDispatchService();

      // Observer turns on mic outside working hours
      dispatch.autoRouteSensorFeed(
        deviceId: 'DEV-OBS-TEST-01',
        observerName: 'Night Monitor',
        stationName: 'Booth 99',
        latitude: 23.8100,
        longitude: 90.4100,
        isMicActive: true,
        isCameraActive: true,
        isWithinWorkingHours: false, // OFF-DUTY
      );

      // Should not be added to active feeds
      expect(dispatch.activeFeeds.any((f) => f.deviceId == 'DEV-OBS-TEST-01'), isFalse);
    });

    test('hardware sensor service automatically updates dispatch feed via callback', () {
      final hardware = HardwareAccessService();
      final dispatch = EmergencyDispatchService();
      final fleet = FleetManagementService();
      fleet.togglePrivacyHoursEnforcement(false); // Deterministic regardless of wall-clock hour

      hardware.onSensorStateChanged = (mic, cam) {
        dispatch.autoRouteSensorFeed(
          deviceId: 'DEV-OBS-2026-904',
          observerName: 'Election Monitor 01 (Chief)',
          stationName: hardware.currentLocation.stationName,
          latitude: hardware.currentLocation.latitude,
          longitude: hardware.currentLocation.longitude,
          isMicActive: mic,
          isCameraActive: cam,
          isWithinWorkingHours: fleet.isWithinOperationalHours,
        );
      };

      // When camera opens
      hardware.setCameraActive(true);
      expect(dispatch.activeFeeds.any((f) => f.deviceId == 'DEV-OBS-2026-904' && f.isCameraActive), isTrue);

      // When camera closes
      hardware.setCameraActive(false);
      expect(dispatch.activeFeeds.any((f) => f.deviceId == 'DEV-OBS-2026-904'), isFalse);

      // When voice memo starts recording
      hardware.startVoiceRecording();
      expect(dispatch.activeFeeds.any((f) => f.deviceId == 'DEV-OBS-2026-904' && f.isMicActive), isTrue);

      // When voice memo finishes
      hardware.stopVoiceRecording();
      expect(dispatch.activeFeeds.any((f) => f.deviceId == 'DEV-OBS-2026-904'), isFalse);
    });
  });

  group('Production Security & AES-256 Encryption Tests', () {
    test('AES-256 encrypts and decrypts payloads per room with random IV', () {
      const roomId = 'room_hq_command';
      const secretMsg = 'Ballot box #42A sealed and verified.';

      final cipher1 = EncryptionService.encryptPayload(plaintext: secretMsg, roomId: roomId);
      final cipher2 = EncryptionService.encryptPayload(plaintext: secretMsg, roomId: roomId);

      expect(cipher1, isNot(equals(secretMsg)));
      expect(cipher1, isNot(equals(cipher2))); // Random IV per message
      expect(EncryptionService.decryptPayload(payload: cipher1, roomId: roomId), equals(secretMsg));
      expect(EncryptionService.decryptPayload(payload: cipher2, roomId: roomId), equals(secretMsg));
    });

    test('SecurityService provisions hashed PINs, verifies admin/duress, and wipes cleanly', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final sec = SecurityService();
      await sec.provisionPins(masterPin: '4821', duressPin: '9110', adminPin: '8420');

      expect(sec.isProvisioned, isTrue);
      expect(sec.authenticateWithPin('0000'), isFalse);
      expect(sec.authenticateWithPin('4821'), isTrue);
      expect(sec.lockState, equals(AppLockState.unlocked));

      expect(sec.authenticateWithPin('9110'), isTrue);
      expect(sec.isDecoy, isTrue);

      expect(sec.verifyAdminPin('8420'), isTrue);
      expect(sec.verifyAdminPin('1337'), isFalse);

      await sec.executePanicWipe();
      expect(sec.isWiped, isTrue);
      expect(sec.isProvisioned, isFalse);
      expect(sec.isLocked, isTrue);
    });
  });

  group('Role-Based Access Control (Admin vs Exit Node) & PIN User Creation', () {
    test('creates Admin and Exit Node users with PINs, prevents collisions, and routes roles', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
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

      // Duplicate PIN should be rejected
      final errDup = await sec.createUserWithPin(
        name: 'Duplicate User',
        entity: 'Booth #20',
        accountType: UserAccountType.exitNode,
        pin: '3344',
      );
      expect(errDup, isNotNull);

      // Sign in as Exit Node user
      expect(sec.authenticateWithPin('3344'), isTrue);
      expect(sec.currentUser?.name, equals('Field Observer'));
      expect(sec.currentUser?.entity, equals('Booth #19'));
      expect(sec.isAdmin, isFalse);

      // Sign in as Admin user
      expect(sec.authenticateWithPin('1122'), isTrue);
      expect(sec.currentUser?.name, equals('HQ Director'));
      expect(sec.currentUser?.entity, equals('Central Command'));
      expect(sec.isAdmin, isTrue);
    });

    testWidgets('SafetyVaultScreen and AdminManagementScreen enforce Admin vs Exit Node RBAC', (tester) async {
      final sec = SecurityService();
      await tester.runAsync(() async {
        await sec.createUserWithPin(
          name: 'Exit Node 1',
          entity: 'Booth #10',
          accountType: UserAccountType.exitNode,
          pin: '2468',
        );
        await sec.createUserWithPin(
          name: 'Admin 1',
          entity: 'HQ',
          accountType: UserAccountType.admin,
          pin: '1357',
        );
      });

      final hardware = HardwareAccessService();
      final policy = EnterprisePolicyService();

      // Login as Exit Node
      sec.authenticateWithPin('2468');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: sec),
            ChangeNotifierProvider.value(value: hardware),
            ChangeNotifierProvider.value(value: policy),
          ],
          child: const MaterialApp(home: SafetyVaultScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('Identity: Exit Node 1'), findsOneWidget);
      expect(find.text('Organization MDM & Admin Console'), findsNothing);

      // Switch to Admin user -> Admin Console card becomes visible
      sec.authenticateWithPin('1357');
      await tester.pump();

      expect(find.text('Identity: Admin 1'), findsOneWidget);
      expect(find.text('Organization MDM & Admin Console'), findsOneWidget);

      // Verify AdminManagementScreen blocks Exit Node and allows Admin
      sec.authenticateWithPin('2468');
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: sec),
            ChangeNotifierProvider.value(value: policy),
          ],
          child: const MaterialApp(home: AdminManagementScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('ADMIN ROLE REQUIRED'), findsOneWidget);

      sec.authenticateWithPin('1357');
      await tester.pump();
      expect(find.text('EXIT NODE & USER PORTAL'), findsOneWidget);
    });
  });

  group('Admin Remote Control Over Exit Node Devices', () {
    test('RemoteCommandHandler enforces Hot-Mic, Live Cam, Lockouts, Lost Mode, and Remote Wipe', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final sec = SecurityService();
      await sec.createUserWithPin(
        name: 'Node 1',
        entity: 'Booth #5',
        accountType: UserAccountType.exitNode,
        pin: '5555',
      );
      sec.authenticateWithPin('5555');

      final policy = EnterprisePolicyService();
      final hardware = HardwareAccessService();
      final comms = CommunicationService();

      // Admin remotely activates Hot-Mic & Live Camera
      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_HOT_MIC_ON',
        justification: 'Emergency listen',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(hardware.isMicActive, isTrue);

      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_LIVE_CAM_ON',
        justification: 'Emergency video',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(hardware.isCameraActive, isTrue);

      // Admin enforces kill-switches
      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_CAMERA_LOCKOUT',
        justification: 'Restricted zone',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(policy.policy.isCameraEnabled, isFalse);
      expect(hardware.isCameraActive, isFalse);

      // Admin triggers Lost Mode -> locks device & enables GPS
      await RemoteCommandHandler.applyCommand(
        action: 'LOST_MODE_ACTIVATED',
        justification: 'Device missing',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(sec.isLocked, isTrue);
      expect(hardware.isLocationBroadcasting, isTrue);

      // Admin triggers Remote Lock & Switch Camera
      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_SWITCH_CAMERA',
        justification: 'Flip lens',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(hardware.isFrontCamera, isFalse);

      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_LOCK_DEVICE',
        justification: 'Immediate lock',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(sec.isLocked, isTrue);

      // Admin resets Exit Node PIN (without reading plaintext)
      final nodeUser = sec.registeredUsers.first;
      final resetErr = await sec.resetUserPin(userId: nodeUser.id, newPin: '7788');
      expect(resetErr, isNull);
      expect(sec.authenticateWithPin('5555'), isFalse);
      expect(sec.authenticateWithPin('7788'), isTrue);

      // Admin triggers Remote Mic Recording Start & Stop
      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_RECORD_AUDIO_START',
        justification: 'Record ambient mic',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(hardware.isRemoteRecordingAudio, isTrue);

      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_RECORD_AUDIO_STOP',
        justification: 'Stop and upload',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(hardware.isRemoteRecordingAudio, isFalse);

      // Admin triggers Remote Front & Back Video + Sound Recording
      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_RECORD_VIDEO_FRONT_START',
        justification: 'Record front camera + mic',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(hardware.isRemoteRecordingVideo, isTrue);

      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_RECORD_VIDEO_STOP',
        justification: 'Stop and upload .mp4',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(hardware.isRemoteRecordingVideo, isFalse);

      // Admin controls per-device safety & feature settings
      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_SCREEN_SEC_OFF',
        justification: 'Per-device screen sec',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(sec.screenSecurityEnabled, isFalse);

      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_VOICE_CALL_OFF',
        justification: 'Per-device voice call',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(policy.policy.isVoiceCallingEnabled, isFalse);

      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_TTL_30',
        justification: 'Per-device shredder timer',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(sec.globalDisappearingTimerSeconds, equals(30));

      // Admin triggers Remote Wipe
      await RemoteCommandHandler.applyCommand(
        action: 'REMOTE_WIPE',
        justification: 'Device seized',
        policyService: policy,
        hardwareService: hardware,
        securityService: sec,
        communicationService: comms,
      );
      expect(sec.isWiped, isTrue);
      expect(comms.rooms, isEmpty);
    });

    testWidgets('FleetDashboardScreen renders node control deck without layout overflow or Spacer crash', (tester) async {
      final fleet = FleetManagementService();
      final dispatch = EmergencyDispatchService();
      final nodeUser = UserProfile(
        id: 'usr_node1',
        name: 'node1',
        role: 'Exit Node User',
        accountType: UserAccountType.exitNode,
        entity: 'eidgah',
        avatarInitials: 'NO',
        safetyNumber: '1234',
        stationId: 'eidgah',
        lastSeen: DateTime.now(),
      );
      final devId = fleet.ensureNodeEntry(nodeUser);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: fleet),
            ChangeNotifierProvider.value(value: dispatch),
          ],
          child: MaterialApp(
            home: FleetDashboardScreen(initialDeviceId: devId),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('PER-DEVICE SAFETY & FEATURE CONTROLS'), findsOneWidget);
      expect(find.text('Record Node Mic'), findsOneWidget);
      expect(find.text('Rec Front Video'), findsOneWidget);
      expect(find.text('Rec Back Video'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      dispatch.dispose();
      fleet.dispose();
    });

    testWidgets('NodeDetailControlScreen shows Live Camera, GPS Location, Mic/Sound toggles, and Per-Device Controls', (tester) async {
      final fleet = FleetManagementService();
      final dispatch = EmergencyDispatchService();
      final nodeUser = UserProfile(
        id: 'usr_node1',
        name: 'node1',
        role: 'Exit Node User',
        accountType: UserAccountType.exitNode,
        entity: 'eidgah',
        avatarInitials: 'NO',
        safetyNumber: '1234',
        stationId: 'eidgah',
        lastSeen: DateTime.now(),
      );
      final devId = fleet.ensureNodeEntry(nodeUser);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: fleet),
            ChangeNotifierProvider.value(value: dispatch),
            ChangeNotifierProvider.value(value: LiveKitMediaService.instance),
          ],
          child: MaterialApp(
            home: NodeDetailControlScreen(deviceId: devId),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('LIVE GPS LOCATION'), findsOneWidget);
      expect(find.text('Mic OFF'), findsOneWidget);
      expect(find.text('Sound ON'), findsWidgets);
      expect(find.text('Turn Cam ON'), findsOneWidget);
      expect(find.text('PER-DEVICE SAFETY & FEATURE SETTINGS'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      dispatch.dispose();
      fleet.dispose();
    });
  });
}
