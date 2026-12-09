/// Centralized constants for ElectGuard so magic strings/numbers live in one
/// place and can be audited for security compliance (retention timers, sensor
/// policies, channel names, API paths).
library elect_guard.core.app_constants;

class AppConstants {
  AppConstants._();

  // -------------------------------------------------------------------------
  // Application identity
  // -------------------------------------------------------------------------
  static const String appName = 'ElectGuard';
  static const String packageId = 'com.secureelection.app';

  // -------------------------------------------------------------------------
  // Security / PIN policy
  // -------------------------------------------------------------------------
  static const int pinLength = 4;
  static const int pinAttemptsLockoutThreshold = 5;
  static const Duration pinLockoutDuration = Duration(minutes: 15);

  // -------------------------------------------------------------------------
  // Disappearing message defaults (seconds)
  // -------------------------------------------------------------------------
  static const int disappearingTtlOff = 0;
  static const int disappearingTtl30s = 30;
  static const int disappearingTtl5m = 300;
  static const int disappearingTtl1h = 3600;
  static const int disappearingTtl24h = 86400;
  static const int disappearingTtlDefault = disappearingTtl5m;

  // -------------------------------------------------------------------------
  // Operational hours boundary (Election Commission monitoring window)
  // -------------------------------------------------------------------------
  static const int operatingStartHour = 6;
  static const int operatingEndHour = 22;

  // -------------------------------------------------------------------------
  // Well-known room / channel identifiers
  // -------------------------------------------------------------------------
  static const String hqCommandRoomId = 'room_hq_command';
  static const String hqCommandRoomName = 'HQ Command Broadcast';
  static const String sosRoomId = 'room_sos_alerts';

  // -------------------------------------------------------------------------
  // Remote command actions (must match the FastAPI backend contract)
  // -------------------------------------------------------------------------
  static const String cmdRemoteCameraLockout = 'REMOTE_CAMERA_LOCKOUT';
  static const String cmdRemoteCameraRestored = 'REMOTE_CAMERA_RESTORED';
  static const String cmdRemoteMicLockout = 'REMOTE_MIC_LOCKOUT';
  static const String cmdRemoteMicRestored = 'REMOTE_MIC_RESTORED';
  static const String cmdRemoteHotMicOn = 'REMOTE_HOT_MIC_ON';
  static const String cmdRemoteHotMicOff = 'REMOTE_HOT_MIC_OFF';
  static const String cmdRemoteRecordAudioStart = 'REMOTE_RECORD_AUDIO_START';
  static const String cmdRemoteRecordAudioStop = 'REMOTE_RECORD_AUDIO_STOP';
  static const String cmdRemoteRecordVideoFrontStart = 'REMOTE_RECORD_VIDEO_FRONT_START';
  static const String cmdRemoteRecordVideoBackStart = 'REMOTE_RECORD_VIDEO_BACK_START';
  static const String cmdRemoteRecordVideoStop = 'REMOTE_RECORD_VIDEO_STOP';
  static const String cmdRemoteLiveCamOn = 'REMOTE_LIVE_CAM_ON';
  static const String cmdRemoteLiveCamOff = 'REMOTE_LIVE_CAM_OFF';
  static const String cmdRemoteSwitchCamera = 'REMOTE_SWITCH_CAMERA';
  static const String cmdRemoteGpsActivated = 'REMOTE_GPS_ACTIVATED';
  static const String cmdRemoteGpsSuspended = 'REMOTE_GPS_SUSPENDED';
  static const String cmdRemoteLockDevice = 'REMOTE_LOCK_DEVICE';
  static const String cmdRemoteWipe = 'REMOTE_WIPE';
  static const String cmdLostModeActivated = 'LOST_MODE_ACTIVATED';
  static const String cmdLostModeDeactivated = 'LOST_MODE_DEACTIVATED';
  static const String cmdRemoteScreenSecOn = 'REMOTE_SCREEN_SEC_ON';
  static const String cmdRemoteScreenSecOff = 'REMOTE_SCREEN_SEC_OFF';
  static const String cmdRemoteBiometricOn = 'REMOTE_BIOMETRIC_ON';
  static const String cmdRemoteBiometricOff = 'REMOTE_BIOMETRIC_OFF';
  static const String cmdRemoteVoiceCallOn = 'REMOTE_VOICE_CALL_ON';
  static const String cmdRemoteVoiceCallOff = 'REMOTE_VOICE_CALL_OFF';
  static const String cmdRemoteVideoCallOn = 'REMOTE_VIDEO_CALL_ON';
  static const String cmdRemoteVideoCallOff = 'REMOTE_VIDEO_CALL_OFF';
  static const String cmdRemoteGroupChatOn = 'REMOTE_GROUP_CHAT_ON';
  static const String cmdRemoteGroupChatOff = 'REMOTE_GROUP_CHAT_OFF';
  static const String cmdRemoteTtlPrefix = 'REMOTE_TTL_';

  // -------------------------------------------------------------------------
  // WebSocket / signal events
  // -------------------------------------------------------------------------
  static const String eventRoomCreated = 'ROOM_CREATED';
  static const String eventIncomingCall = 'INCOMING_CALL';
  static const String eventCallAccepted = 'CALL_ACCEPTED';
  static const String eventCallDeclined = 'CALL_DECLINED';
  static const String eventCallEnded = 'CALL_ENDED';
}
