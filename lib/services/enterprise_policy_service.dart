import 'package:flutter/foundation.dart';
import '../models/enterprise_policy.dart';
import 'firebase_sync_service.dart';
import 'self_hosted_sync_service.dart';

class AdminAuditEvent {
  final DateTime timestamp;
  final String action;
  final String adminUser;
  final String details;

  AdminAuditEvent({
    required this.timestamp,
    required this.action,
    required this.adminUser,
    required this.details,
  });
}

class EnterprisePolicyService extends ChangeNotifier {
  EnterprisePolicy _policy = EnterprisePolicy(
    lastSync: DateTime.now(),
  );

  final List<AdminAuditEvent> _auditLog = [];

  EnterprisePolicy get policy => _policy;
  List<AdminAuditEvent> get auditLog => List.unmodifiable(_auditLog);

  EnterprisePolicyService() {
    _logAction(
      action: "DEVICE_ENROLLED",
      details: "Device enrolled into Organization Device Policy Controller (DPC).",
    );
  }

  void _logAction({required String action, required String details, String admin = "HQ-SuperAdmin"}) {
    _auditLog.insert(
      0,
      AdminAuditEvent(
        timestamp: DateTime.now(),
        action: action,
        adminUser: admin,
        details: details,
      ),
    );
    FirebaseSyncService.instance.syncEnterprisePolicy(_policy);
    if (admin != 'RemoteAdmin') {
      SelfHostedSyncService.instance.syncEnterprisePolicy(_policy);
    }
    notifyListeners();
  }

  // Admin Remote Controls: Hardware Policies
  void setCameraPolicy(bool enabled, {String admin = "HQ-SuperAdmin"}) {
    _policy = _policy.copyWith(
      isCameraEnabled: enabled,
      lastSync: DateTime.now(),
    );
    _logAction(
      action: enabled ? "CAMERA_POLICY_ENABLED" : "CAMERA_POLICY_DISABLED",
      details: enabled
          ? "Admin enabled camera sensor access for evidence capture."
          : "Admin enforced restricted zone: Camera sensor locked out.",
      admin: admin,
    );
    notifyListeners();
  }

  void setMicrophonePolicy(bool enabled, {String admin = "HQ-SuperAdmin"}) {
    _policy = _policy.copyWith(
      isMicEnabled: enabled,
      lastSync: DateTime.now(),
    );
    _logAction(
      action: enabled ? "MIC_POLICY_ENABLED" : "MIC_POLICY_DISABLED",
      details: enabled
          ? "Admin enabled microphone access for encrypted calls/voice notes."
          : "Admin revoked microphone access: Audio recording locked out.",
      admin: admin,
    );
    notifyListeners();
  }

  void setLocationPolicy(bool enabled, {String admin = "HQ-SuperAdmin"}) {
    _policy = _policy.copyWith(
      isLocationEnabled: enabled,
      lastSync: DateTime.now(),
    );
    _logAction(
      action: enabled ? "LOCATION_POLICY_ENABLED" : "LOCATION_POLICY_DISABLED",
      details: enabled
          ? "Admin enabled real-time GPS telemetry for observer dispatch."
          : "Admin suspended GPS telemetry broadcast.",
      admin: admin,
    );
    notifyListeners();
  }

  void setCallingPolicy({bool? voice, bool? video, String admin = "HQ-SuperAdmin"}) {
    _policy = _policy.copyWith(
      isVoiceCallingEnabled: voice ?? _policy.isVoiceCallingEnabled,
      isVideoCallingEnabled: video ?? _policy.isVideoCallingEnabled,
      lastSync: DateTime.now(),
    );
    _logAction(
      action: "CALLING_POLICY_UPDATED",
      details: "Voice: ${_policy.isVoiceCallingEnabled}, Video: ${_policy.isVideoCallingEnabled}",
      admin: admin,
    );
    notifyListeners();
  }

  void setGroupChatPolicy(bool enabled, {String admin = "HQ-SuperAdmin"}) {
    _policy = _policy.copyWith(
      isGroupChatEnabled: enabled,
      lastSync: DateTime.now(),
    );
    _logAction(
      action: enabled ? "GROUP_CHAT_ENABLED" : "GROUP_CHAT_DISABLED",
      details: enabled ? "Operational broadcast channels unlocked." : "Group messaging locked to broadcast-only mode.",
      admin: admin,
    );
    notifyListeners();
  }

  void setBackgroundKeepAlive(bool enabled, {String admin = "HQ-SuperAdmin"}) {
    _policy = _policy.copyWith(
      isBackgroundKeepAliveRequired: enabled,
      lastSync: DateTime.now(),
    );
    _logAction(
      action: "BACKGROUND_PERSISTENCE_UPDATED",
      details: "Persistent background service requirement set to $enabled.",
      admin: admin,
    );
    notifyListeners();
  }

  void syncPolicyNow() {
    _policy = _policy.copyWith(lastSync: DateTime.now());
    _logAction(
      action: "POLICY_HEARTBEAT_SYNC",
      details: "Checked in with Organization Policy Distribution Server. State verified.",
    );
    notifyListeners();
  }
}
