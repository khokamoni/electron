import 'user_profile.dart';

enum CallType {
  voice,
  video,
}

enum CallState {
  dialing,
  incoming,
  connected,
  ended,
}

class CallParticipant {
  final UserProfile profile;
  final bool isMuted;
  final bool isVideoEnabled;
  final bool isSpeaking;
  final double audioLevel; // 0.0 to 1.0 for audio wave visualization

  CallParticipant({
    required this.profile,
    this.isMuted = false,
    this.isVideoEnabled = true,
    this.isSpeaking = false,
    this.audioLevel = 0.0,
  });

  CallParticipant copyWith({
    UserProfile? profile,
    bool? isMuted,
    bool? isVideoEnabled,
    bool? isSpeaking,
    double? audioLevel,
  }) {
    return CallParticipant(
      profile: profile ?? this.profile,
      isMuted: isMuted ?? this.isMuted,
      isVideoEnabled: isVideoEnabled ?? this.isVideoEnabled,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      audioLevel: audioLevel ?? this.audioLevel,
    );
  }
}

class CallSession {
  final String id;
  final String title;
  final CallType type;
  final bool isGroup;
  final CallState state;
  final DateTime startTime;
  final int durationSeconds;
  final List<CallParticipant> participants;
  final bool isLocalMicMuted;
  final bool isLocalVideoEnabled;
  final bool isFrontCamera;
  final bool isSpeakerOn;
  final String encryptionSasCode; // e.g. "8391 0284 1172"
  final bool isE2eeVerified;

  CallSession({
    required this.id,
    required this.title,
    required this.type,
    required this.isGroup,
    required this.state,
    required this.startTime,
    this.durationSeconds = 0,
    required this.participants,
    this.isLocalMicMuted = false,
    this.isLocalVideoEnabled = true,
    this.isFrontCamera = true,
    this.isSpeakerOn = true,
    required this.encryptionSasCode,
    this.isE2eeVerified = true,
  });

  CallSession copyWith({
    String? id,
    String? title,
    CallType? type,
    bool? isGroup,
    CallState? state,
    DateTime? startTime,
    int? durationSeconds,
    List<CallParticipant>? participants,
    bool? isLocalMicMuted,
    bool? isLocalVideoEnabled,
    bool? isFrontCamera,
    bool? isSpeakerOn,
    String? encryptionSasCode,
    bool? isE2eeVerified,
  }) {
    return CallSession(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      isGroup: isGroup ?? this.isGroup,
      state: state ?? this.state,
      startTime: startTime ?? this.startTime,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      participants: participants ?? this.participants,
      isLocalMicMuted: isLocalMicMuted ?? this.isLocalMicMuted,
      isLocalVideoEnabled: isLocalVideoEnabled ?? this.isLocalVideoEnabled,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      encryptionSasCode: encryptionSasCode ?? this.encryptionSasCode,
      isE2eeVerified: isE2eeVerified ?? this.isE2eeVerified,
    );
  }
}
