class EnterprisePolicy {
  final bool isEnrolled;
  final String organizationName;
  final String deviceId;
  final String policyVersion;
  final DateTime lastSync;

  // Feature Toggles (Controllable by Organization)
  final bool isCameraEnabled;
  final bool isMicEnabled;
  final bool isLocationEnabled;
  final bool isVoiceCallingEnabled;
  final bool isVideoCallingEnabled;
  final bool isGroupChatEnabled;
  final bool isFileExportEnabled;
  final bool isScreenshotsBlocked;
  final bool isBackgroundKeepAliveRequired;
  final int autoLockTimeoutSeconds;

  const EnterprisePolicy({
    this.isEnrolled = true,
    this.organizationName = "National Election Supervisory Commission",
    this.deviceId = "DEV-OBS-2026-904",
    this.policyVersion = "v2.1-SECURE",
    required this.lastSync,
    this.isCameraEnabled = true,
    this.isMicEnabled = true,
    this.isLocationEnabled = true,
    this.isVoiceCallingEnabled = true,
    this.isVideoCallingEnabled = true,
    this.isGroupChatEnabled = true,
    this.isFileExportEnabled = false,
    this.isScreenshotsBlocked = true,
    this.isBackgroundKeepAliveRequired = true,
    this.autoLockTimeoutSeconds = 120,
  });

  EnterprisePolicy copyWith({
    bool? isEnrolled,
    String? organizationName,
    String? deviceId,
    String? policyVersion,
    DateTime? lastSync,
    bool? isCameraEnabled,
    bool? isMicEnabled,
    bool? isLocationEnabled,
    bool? isVoiceCallingEnabled,
    bool? isVideoCallingEnabled,
    bool? isGroupChatEnabled,
    bool? isFileExportEnabled,
    bool? isScreenshotsBlocked,
    bool? isBackgroundKeepAliveRequired,
    int? autoLockTimeoutSeconds,
  }) {
    return EnterprisePolicy(
      isEnrolled: isEnrolled ?? this.isEnrolled,
      organizationName: organizationName ?? this.organizationName,
      deviceId: deviceId ?? this.deviceId,
      policyVersion: policyVersion ?? this.policyVersion,
      lastSync: lastSync ?? this.lastSync,
      isCameraEnabled: isCameraEnabled ?? this.isCameraEnabled,
      isMicEnabled: isMicEnabled ?? this.isMicEnabled,
      isLocationEnabled: isLocationEnabled ?? this.isLocationEnabled,
      isVoiceCallingEnabled: isVoiceCallingEnabled ?? this.isVoiceCallingEnabled,
      isVideoCallingEnabled: isVideoCallingEnabled ?? this.isVideoCallingEnabled,
      isGroupChatEnabled: isGroupChatEnabled ?? this.isGroupChatEnabled,
      isFileExportEnabled: isFileExportEnabled ?? this.isFileExportEnabled,
      isScreenshotsBlocked: isScreenshotsBlocked ?? this.isScreenshotsBlocked,
      isBackgroundKeepAliveRequired: isBackgroundKeepAliveRequired ?? this.isBackgroundKeepAliveRequired,
      autoLockTimeoutSeconds: autoLockTimeoutSeconds ?? this.autoLockTimeoutSeconds,
    );
  }
}
