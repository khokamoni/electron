import '../models/user_profile.dart';
import '../models/chat_message.dart';
import '../models/chat_room.dart';
import '../models/incident_report.dart';

class MockDataService {
  static final UserProfile currentUser = UserProfile(
    id: 'user_observer_chief',
    name: 'Election Monitor 01',
    role: 'Chief Election Observer',
    avatarInitials: 'EM',
    safetyNumber: '4821 9023 1184 7291 3349 8812',
    stationId: 'BOOTH-42A',
    lastSeen: DateTime.now(),
  );

  static final List<UserProfile> teamMembers = [
    UserProfile(
      id: 'user_legal_hq',
      name: 'Advocate Farhana (Legal Desk)',
      role: 'Lead Election Counsel',
      avatarInitials: 'AF',
      safetyNumber: '9201 4411 7732 6092 1845 2201',
      stationId: 'HQ-COMMAND',
      lastSeen: DateTime.now().subtract(const Duration(minutes: 2)),
    ),
    UserProfile(
      id: 'user_field_lead',
      name: 'Tariq Rahman (Field Team)',
      role: 'Rapid Response Coordinator',
      avatarInitials: 'TR',
      safetyNumber: '3190 7741 8829 0042 5591 6310',
      stationId: 'SECTOR-7',
      lastSeen: DateTime.now().subtract(const Duration(minutes: 5)),
    ),
    UserProfile(
      id: 'user_booth_12',
      name: 'Kamal Hossain (Polling Agent)',
      role: 'Station Observer #12',
      avatarInitials: 'KH',
      safetyNumber: '8821 0049 2210 9941 6632 7701',
      stationId: 'STATION-12',
      lastSeen: DateTime.now().subtract(const Duration(minutes: 12)),
    ),
    UserProfile(
      id: 'user_tech_security',
      name: 'Dr. Zeeshan (Cyber Sec)',
      role: 'Comms Security Specialist',
      avatarInitials: 'DZ',
      safetyNumber: '1102 9931 4452 7780 2314 9081',
      stationId: 'HQ-SECURITY',
      lastSeen: DateTime.now().subtract(const Duration(minutes: 1)),
    ),
  ];

  static List<ChatRoom> getInitialRooms() {
    final now = DateTime.now();

    return [
      ChatRoom(
        id: 'room_hq_command',
        name: '🛡️ HQ Rapid Response & Legal',
        type: RoomType.group,
        description: 'Verified emergency comms for ballot irregularities, court injunctions, and legal dispatch.',
        participants: [currentUser, ...teamMembers],
        unreadCount: 2,
        disappearingMessagesTtl: 3600, // 1 hour
        updatedAt: now.subtract(const Duration(minutes: 3)),
        pinnedNotice: 'ATTENTION: Preserving photographic evidence requires cryptographic timestamp hash before submission.',
        messages: [
          ChatMessage(
            id: 'm1',
            senderId: teamMembers[0].id,
            senderName: teamMembers[0].name,
            type: MessageType.text,
            content: 'All legal desks in District 4 are on standby. Any unlawful interference should be logged immediately.',
            timestamp: now.subtract(const Duration(minutes: 30)),
            isMe: false,
            status: MessageStatus.read,
          ),
          ChatMessage(
            id: 'm2',
            senderId: teamMembers[1].id,
            senderName: teamMembers[1].name,
            type: MessageType.voice,
            content: 'Voice memo from Sector 7 checkpoint',
            timestamp: now.subtract(const Duration(minutes: 15)),
            isMe: false,
            voiceDurationSeconds: 18,
            waveformAmplitudes: [0.3, 0.5, 0.8, 0.9, 0.4, 0.6, 0.8, 0.9, 0.7, 0.3, 0.5, 0.8, 0.4],
            status: MessageStatus.read,
          ),
          ChatMessage(
            id: 'm3',
            senderId: currentUser.id,
            senderName: currentUser.name,
            type: MessageType.text,
            content: 'Polling booth #42 opened on time at 08:00 AM. 350 voters queued peacefully.',
            timestamp: now.subtract(const Duration(minutes: 10)),
            isMe: true,
            status: MessageStatus.delivered,
          ),
          ChatMessage(
            id: 'm4',
            senderId: teamMembers[0].id,
            senderName: teamMembers[0].name,
            type: MessageType.incidentAlert,
            content: 'SECTOR-7 ALERT: Minor disruption reported outside gate 2. Mobile police unit en route.',
            timestamp: now.subtract(const Duration(minutes: 3)),
            isMe: false,
            status: MessageStatus.delivered,
          ),
        ],
      ),
      ChatRoom(
        id: 'room_booth_monitors',
        name: '🗳️ Sector 7 Polling Monitors',
        type: RoomType.group,
        description: 'Field observation team for Booths 35 through 50.',
        participants: [currentUser, teamMembers[1], teamMembers[2]],
        unreadCount: 0,
        disappearingMessagesTtl: 300, // 5 minutes
        updatedAt: now.subtract(const Duration(minutes: 8)),
        pinnedNotice: 'Ensure your GPS beacons are active during counting.',
        messages: [
          ChatMessage(
            id: 'bm1',
            senderId: teamMembers[2].id,
            senderName: teamMembers[2].name,
            type: MessageType.text,
            content: 'Ballot boxes were sealed with verified serial numbers: #BX-90412 and #BX-90413.',
            timestamp: now.subtract(const Duration(minutes: 40)),
            isMe: false,
            status: MessageStatus.read,
          ),
          ChatMessage(
            id: 'bm2',
            senderId: currentUser.id,
            senderName: currentUser.name,
            type: MessageType.location,
            content: 'Station Check-in at Booth #42A',
            timestamp: now.subtract(const Duration(minutes: 25)),
            isMe: true,
            latitude: 23.8103,
            longitude: 90.4125,
            locationLabel: 'Central High School Polling Center',
            status: MessageStatus.read,
          ),
        ],
      ),
      ChatRoom(
        id: 'room_dm_legal',
        name: 'Advocate Farhana (Legal Desk)',
        type: RoomType.direct,
        description: 'Confidential 1-on-1 direct channel with Legal Counsel.',
        participants: [currentUser, teamMembers[0]],
        unreadCount: 1,
        disappearingMessagesTtl: 0, // Off
        updatedAt: now.subtract(const Duration(minutes: 1)),
        messages: [
          ChatMessage(
            id: 'dm1',
            senderId: teamMembers[0].id,
            senderName: teamMembers[0].name,
            type: MessageType.text,
            content: 'Do you need any additional affidavit forms or observer credential copies?',
            timestamp: now.subtract(const Duration(minutes: 1)),
            isMe: false,
            status: MessageStatus.delivered,
          ),
        ],
      ),
      ChatRoom(
        id: 'room_dm_security',
        name: 'Dr. Zeeshan (Cyber Sec)',
        type: RoomType.direct,
        description: 'E2EE key rotation, secure mesh relay, and communication defense.',
        participants: [currentUser, teamMembers[3]],
        unreadCount: 0,
        disappearingMessagesTtl: 86400, // 24 hours
        updatedAt: now.subtract(const Duration(hours: 2)),
        messages: [
          ChatMessage(
            id: 'ds1',
            senderId: teamMembers[3].id,
            senderName: teamMembers[3].name,
            type: MessageType.text,
            content: 'Safety numbers verified. No rogue IMSI-catchers detected within 3km radius.',
            timestamp: now.subtract(const Duration(hours: 2)),
            isMe: false,
            status: MessageStatus.read,
          ),
        ],
      ),
    ];
  }

  static List<IncidentReport> getInitialIncidents() {
    final now = DateTime.now();
    return [
      IncidentReport(
        id: 'INC-2026-0089',
        title: 'EV Machine Seal Misalignment',
        category: IncidentCategory.votingMachineFailure,
        severity: IncidentSeverity.high,
        description: 'Machine #04 tag was torn prior to voting commencement. Returning officer notified.',
        pollingStation: 'Booth 12 - Model School',
        latitude: 23.8130,
        longitude: 90.4150,
        reporterId: 'user_booth_12',
        reporterName: 'Kamal Hossain',
        timestamp: now.subtract(const Duration(minutes: 45)),
        tamperSha256: '9A77F8B12C091244E39B0182C9441B09',
        hasPhotoEvidence: true,
        isDispatched: true,
      ),
      IncidentReport(
        id: 'INC-2026-0091',
        title: 'Crowd Gathering Outside 100m Perimeter',
        category: IncidentCategory.voterIntimidation,
        severity: IncidentSeverity.medium,
        description: 'Unidentified party cadres congregating near voter queue. Additional security requested.',
        pollingStation: 'Booth 42A - Central Center',
        latitude: 23.8103,
        longitude: 90.4125,
        reporterId: 'user_observer_chief',
        reporterName: 'Election Monitor 01',
        timestamp: now.subtract(const Duration(minutes: 18)),
        tamperSha256: '71C4B9014E2909A11FF47214BC0092AA',
        hasPhotoEvidence: false,
        isDispatched: false,
      ),
    ];
  }
}
