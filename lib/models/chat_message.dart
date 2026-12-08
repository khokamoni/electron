enum MessageType {
  text,
  voice,
  image,
  location,
  incidentAlert,
}

enum MessageStatus {
  sending,
  sent,
  delivered,
  read,
}

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final MessageType type;
  final String content; // Text or description
  final DateTime timestamp;
  final MessageStatus status;
  final bool isMe;

  // Voice message properties
  final int? voiceDurationSeconds;
  final List<double>? waveformAmplitudes;

  // Media / Photo evidence properties
  final String? mediaPath;
  final String? tamperSha256;
  final String? watermarkMeta;

  // Location beacon properties
  final double? latitude;
  final double? longitude;
  final String? locationLabel;

  // Ephemeral / Disappearing message settings
  final int? ttlSeconds;
  final DateTime? expiresAt;

  // Cryptographic flag
  final bool isEncrypted;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.type,
    required this.content,
    required this.timestamp,
    this.status = MessageStatus.delivered,
    required this.isMe,
    this.voiceDurationSeconds,
    this.waveformAmplitudes,
    this.mediaPath,
    this.tamperSha256,
    this.watermarkMeta,
    this.latitude,
    this.longitude,
    this.locationLabel,
    this.ttlSeconds,
    this.expiresAt,
    this.isEncrypted = true,
  });

  bool get isExpired {
    if (expiresAt == null) return false;
    return DateTime.now().isAfter(expiresAt!);
  }

  ChatMessage copyWith({
    String? id,
    String? senderId,
    String? senderName,
    MessageType? type,
    String? content,
    DateTime? timestamp,
    MessageStatus? status,
    bool? isMe,
    int? voiceDurationSeconds,
    List<double>? waveformAmplitudes,
    String? mediaPath,
    String? tamperSha256,
    String? watermarkMeta,
    double? latitude,
    double? longitude,
    String? locationLabel,
    int? ttlSeconds,
    DateTime? expiresAt,
    bool? isEncrypted,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      type: type ?? this.type,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      isMe: isMe ?? this.isMe,
      voiceDurationSeconds: voiceDurationSeconds ?? this.voiceDurationSeconds,
      waveformAmplitudes: waveformAmplitudes ?? this.waveformAmplitudes,
      mediaPath: mediaPath ?? this.mediaPath,
      tamperSha256: tamperSha256 ?? this.tamperSha256,
      watermarkMeta: watermarkMeta ?? this.watermarkMeta,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationLabel: locationLabel ?? this.locationLabel,
      ttlSeconds: ttlSeconds ?? this.ttlSeconds,
      expiresAt: expiresAt ?? this.expiresAt,
      isEncrypted: isEncrypted ?? this.isEncrypted,
    );
  }
}
