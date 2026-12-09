import 'package:flutter_test/flutter_test.dart';
import 'package:elect_guard/models/chat_message.dart';
import 'package:elect_guard/models/chat_room.dart';
import 'package:elect_guard/models/incident_report.dart';
import 'package:elect_guard/models/user_profile.dart';
import 'package:elect_guard/services/communication_service.dart';

void main() {
  UserProfile _me(String id, String name) => UserProfile(
        id: id,
        name: name,
        role: 'Exit Node User',
        accountType: UserAccountType.exitNode,
        entity: 'Booth',
        avatarInitials: name.isNotEmpty ? name[0].toUpperCase() : 'X',
        safetyNumber: 'SAFETY',
        isOnline: true,
        lastSeen: DateTime.now(),
      );

  test('Sends text, voice, evidence, and location messages', () {
    final comms = CommunicationService();
    final me = _me('usr_me', 'Me');
    comms.setActiveUser(me);

    final room = comms.createGroupChat(name: 'Ops Channel', members: []);

    final sent = comms.sendTextMessage(roomId: room.id, text: 'Hello HQ');
    expect(sent, isFalse); // No backend configured in test

    final updatedRoom = comms.getRoomById(room.id);
    expect(updatedRoom?.messages.length, 1);
    expect(updatedRoom?.messages.first.content, 'Hello HQ');
    expect(updatedRoom?.messages.first.isMe, isTrue);
    expect(updatedRoom?.messages.first.status, MessageStatus.sent);

    comms.sendVoiceMessage(
      roomId: room.id,
      durationSeconds: 7,
      waveform: [0.2, 0.5, 0.8],
    );
    expect(comms.getRoomById(room.id)?.messages.length, 2);

    comms.sendPhotoEvidence(
      roomId: room.id,
      caption: 'Sealed ballot box',
      tamperSha256: 'ABC123',
      watermarkMeta: 'Booth #7 • 2026-11-05',
    );
    expect(comms.getRoomById(room.id)?.messages.length, 3);

    comms.shareLocationBeacon(
      roomId: room.id,
      latitude: 23.8103,
      longitude: 90.4125,
      label: 'Central Booth',
    );
    expect(comms.getRoomById(room.id)?.messages.length, 4);

    comms.dispose();
  });

  testWidgets('Disappearing messages are shred after their TTL elapses', (tester) async {
    final comms = CommunicationService();
    final me = _me('usr_me', 'Me');
    comms.setActiveUser(me);

    final room = comms.createGroupChat(name: 'Burn Channel', members: []);
    comms.updateRoomDisappearingTimer(room.id, 1); // 1 second TTL

    comms.sendTextMessage(roomId: room.id, text: 'Ephemeral');
    expect(comms.getRoomById(room.id)?.messages.length, 1);

    // Let the 1-second shredder timer fire.
    await tester.pump(const Duration(seconds: 2));
    expect(comms.getRoomById(room.id)?.messages, isEmpty);

    comms.dispose();
  });

  testWidgets('Direct and group chat rooms are created and deduplicated', (tester) async {
    final comms = CommunicationService();
    final me = _me('usr_me', 'Me');
    final peer = _me('usr_peer', 'Peer');
    comms.setActiveUser(me);

    final r1 = comms.startDirectChat(peer);
    final r2 = comms.startDirectChat(peer); // same pair → same room
    expect(r1.id, r2.id);
    expect(comms.rooms.length, 1);

    final g1 = comms.createGroupChat(name: 'Ward 14', members: [peer]);
    expect(g1.type, RoomType.group);
    expect(comms.rooms.length, 2);
    expect(comms.getRoomById(g1.id)?.participants.length, 2);

    comms.dispose();
  });

  test('markRoomAsRead no-ops gracefully on unknown room', () {
    final comms = CommunicationService();
    comms.markRoomAsRead('no_such_room'); // must not throw
    comms.dispose();
  });

  testWidgets('Emergency SOS broadcast posts to every room and records an incident',
      (tester) async {
    final comms = CommunicationService();
    final me = _me('usr_me', 'Me');
    comms.setActiveUser(me);
    comms.createGroupChat(name: 'G1', members: []);
    comms.createGroupChat(name: 'G2', members: []);

    comms.broadcastEmergencySos(
      lat: 23.8103,
      lng: 90.4125,
      currentStation: 'Booth #7',
      reason: 'Voter intimidation observed',
    );

    for (final room in comms.rooms) {
      expect(
        room.messages.any((m) => m.type == MessageType.incidentAlert),
        isTrue,
      );
    }
    expect(comms.incidents.length, 1);
    expect(comms.incidents.first.severity, IncidentSeverity.critical);
    comms.dispose();
  });

  test('wipeAllData zeroizes communications', () {
    final comms = CommunicationService();
    final me = _me('usr_me', 'Me');
    comms.setActiveUser(me);
    comms.createGroupChat(name: 'G1', members: []);
    comms.sendTextMessage(roomId: comms.rooms.first.id, text: 'x');
    expect(comms.rooms.isNotEmpty, isTrue);

    comms.wipeAllData();
    expect(comms.rooms, isEmpty);
    expect(comms.incidents, isEmpty);
    expect(comms.activeCall, isNull);
    comms.dispose();
  });
}
