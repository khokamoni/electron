enum UserAccountType {
  admin,
  exitNode,
}

class UserProfile {
  final String id;
  final String name;
  final String role; // Display title, e.g. "HQ Admin" or "Exit Node Observer"
  final UserAccountType accountType;
  final String entity; // Organization, unit, or polling station entity
  final String avatarInitials;
  final String safetyNumber; // Cryptographic fingerprint
  final String stationId;
  final bool isOnline;
  final DateTime lastSeen;

  const UserProfile({
    required this.id,
    required this.name,
    required this.role,
    this.accountType = UserAccountType.exitNode,
    this.entity = 'Field Operations',
    required this.avatarInitials,
    required this.safetyNumber,
    required this.stationId,
    this.isOnline = true,
    required this.lastSeen,
  });

  bool get isAdmin => accountType == UserAccountType.admin;

  UserProfile copyWith({
    String? id,
    String? name,
    String? role,
    UserAccountType? accountType,
    String? entity,
    String? avatarInitials,
    String? safetyNumber,
    String? stationId,
    bool? isOnline,
    DateTime? lastSeen,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      accountType: accountType ?? this.accountType,
      entity: entity ?? this.entity,
      avatarInitials: avatarInitials ?? this.avatarInitials,
      safetyNumber: safetyNumber ?? this.safetyNumber,
      stationId: stationId ?? this.stationId,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }
}
