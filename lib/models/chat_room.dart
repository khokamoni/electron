import 'chat_message.dart';
import 'user_profile.dart';

enum RoomType {
  direct,
  group,
  emergencySos,
}

class ChatRoom {
  final String id;
  final String name;
  final RoomType type;
  final String description;
  final List<UserProfile> participants;
  final List<ChatMessage> messages;
  final int unreadCount;
  final int disappearingMessagesTtl; // 0 = off, else seconds (e.g. 30, 300, 3600, 86400)
  final bool isEncrypted;
  final String? pinnedNotice;
  final DateTime updatedAt;

  ChatRoom({
    required this.id,
    required this.name,
    required this.type,
    required this.description,
    required this.participants,
    required this.messages,
    this.unreadCount = 0,
    this.disappearingMessagesTtl = 0,
    this.isEncrypted = true,
    this.pinnedNotice,
    required this.updatedAt,
  });

  ChatMessage? get lastMessage => messages.isNotEmpty ? messages.last : null;

  ChatRoom copyWith({
    String? id,
    String? name,
    RoomType? type,
    String? description,
    List<UserProfile>? participants,
    List<ChatMessage>? messages,
    int? unreadCount,
    int? disappearingMessagesTtl,
    bool? isEncrypted,
    String? pinnedNotice,
    DateTime? updatedAt,
  }) {
    return ChatRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      description: description ?? this.description,
      participants: participants ?? this.participants,
      messages: messages ?? this.messages,
      unreadCount: unreadCount ?? this.unreadCount,
      disappearingMessagesTtl: disappearingMessagesTtl ?? this.disappearingMessagesTtl,
      isEncrypted: isEncrypted ?? this.isEncrypted,
      pinnedNotice: pinnedNotice ?? this.pinnedNotice,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
