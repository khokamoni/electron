import 'android_mdm_service.dart';
import 'communication_service.dart';
import 'enterprise_policy_service.dart';
import 'hardware_access_service.dart';
import 'security_service.dart';

/// Executes administrative remote control commands received over WebSocket,
/// offline command catch-up queue, or Firestore on the local Exit Node device.
class RemoteCommandHandler {
  RemoteCommandHandler._();

  static Future<void> applyCommand({
    required String action,
    required String justification,
    required EnterprisePolicyService policyService,
    required HardwareAccessService hardwareService,
    required SecurityService securityService,
    required CommunicationService communicationService,
  }) async {
    switch (action) {
      case 'REMOTE_CAMERA_LOCKOUT':
        policyService.setCameraPolicy(false, admin: 'RemoteAdmin');
        hardwareService.setCameraActive(false);
        await AndroidMdmService.setCameraDisabledOS(true);
        break;
      case 'REMOTE_CAMERA_RESTORED':
        policyService.setCameraPolicy(true, admin: 'RemoteAdmin');
        await AndroidMdmService.setCameraDisabledOS(false);
        break;
      case 'REMOTE_MIC_LOCKOUT':
        policyService.setMicrophonePolicy(false, admin: 'RemoteAdmin');
        hardwareService.setMicActive(false);
        break;
      case 'REMOTE_MIC_RESTORED':
        policyService.setMicrophonePolicy(true, admin: 'RemoteAdmin');
        break;
      case 'REMOTE_HOT_MIC_ON':
        policyService.setMicrophonePolicy(true, admin: 'RemoteAdmin');
        await hardwareService.requestMicPermission();
        hardwareService.setMicActive(true);
        break;
      case 'REMOTE_HOT_MIC_OFF':
        hardwareService.setMicActive(false);
        break;
      case 'REMOTE_RECORD_AUDIO_START':
        policyService.setMicrophonePolicy(true, admin: 'RemoteAdmin');
        await hardwareService.requestMicPermission();
        await hardwareService.startRemoteAudioRecording();
        break;
      case 'REMOTE_RECORD_AUDIO_STOP':
        await hardwareService.stopRemoteAudioRecordingAndUpload(securityService.deviceId);
        break;
      case 'REMOTE_RECORD_VIDEO_FRONT_START':
        policyService.setCameraPolicy(true, admin: 'RemoteAdmin');
        policyService.setMicrophonePolicy(true, admin: 'RemoteAdmin');
        await hardwareService.requestCameraPermission();
        await hardwareService.requestMicPermission();
        await hardwareService.startRemoteVideoRecording(useFrontCamera: true);
        break;
      case 'REMOTE_RECORD_VIDEO_BACK_START':
        policyService.setCameraPolicy(true, admin: 'RemoteAdmin');
        policyService.setMicrophonePolicy(true, admin: 'RemoteAdmin');
        await hardwareService.requestCameraPermission();
        await hardwareService.requestMicPermission();
        await hardwareService.startRemoteVideoRecording(useFrontCamera: false);
        break;
      case 'REMOTE_RECORD_VIDEO_STOP':
        await hardwareService.stopRemoteVideoRecordingAndUpload(securityService.deviceId);
        break;
      case 'REMOTE_LIVE_CAM_ON':
        policyService.setCameraPolicy(true, admin: 'RemoteAdmin');
        await AndroidMdmService.setCameraDisabledOS(false);
        await hardwareService.requestCameraPermission();
        hardwareService.setCameraActive(true);
        break;
      case 'REMOTE_LIVE_CAM_OFF':
        hardwareService.setCameraActive(false);
        break;
      case 'REMOTE_SWITCH_CAMERA':
        hardwareService.toggleCameraLens();
        break;
      case 'REMOTE_GPS_ACTIVATED':
        policyService.setLocationPolicy(true, admin: 'RemoteAdmin');
        hardwareService.toggleLocationBroadcast(true);
        await hardwareService.refreshCurrentLocation();
        break;
      case 'REMOTE_GPS_SUSPENDED':
        policyService.setLocationPolicy(false, admin: 'RemoteAdmin');
        hardwareService.toggleLocationBroadcast(false);
        break;
      case 'REMOTE_LOCK_DEVICE':
        securityService.lockApp();
        await AndroidMdmService.lockScreenNow();
        break;
      case 'LOST_MODE_ACTIVATED':
        policyService.setCameraPolicy(false, admin: 'RemoteAdmin');
        policyService.setMicrophonePolicy(false, admin: 'RemoteAdmin');
        policyService.setLocationPolicy(true, admin: 'RemoteAdmin');
        hardwareService.setCameraActive(false);
        hardwareService.setMicActive(false);
        hardwareService.toggleLocationBroadcast(true);
        await hardwareService.refreshCurrentLocation();
        await AndroidMdmService.setCameraDisabledOS(true);
        securityService.lockApp();
        await AndroidMdmService.lockScreenNow();
        break;
      case 'LOST_MODE_DEACTIVATED':
        policyService.setCameraPolicy(true, admin: 'RemoteAdmin');
        policyService.setMicrophonePolicy(true, admin: 'RemoteAdmin');
        await AndroidMdmService.setCameraDisabledOS(false);
        break;
      case 'REMOTE_WIPE':
        await securityService.executePanicWipe();
        communicationService.wipeAllData();
        await AndroidMdmService.wipeDeviceOS();
        break;
      case 'REMOTE_SCREEN_SEC_ON':
        await securityService.toggleScreenSecurity(true);
        break;
      case 'REMOTE_SCREEN_SEC_OFF':
        await securityService.toggleScreenSecurity(false);
        break;
      case 'REMOTE_BIOMETRIC_ON':
        await securityService.toggleBiometrics(true);
        break;
      case 'REMOTE_BIOMETRIC_OFF':
        await securityService.toggleBiometrics(false);
        break;
      case 'REMOTE_VOICE_CALL_ON':
        policyService.setCallingPolicy(voice: true, admin: 'RemoteAdmin');
        break;
      case 'REMOTE_VOICE_CALL_OFF':
        policyService.setCallingPolicy(voice: false, admin: 'RemoteAdmin');
        break;
      case 'REMOTE_VIDEO_CALL_ON':
        policyService.setCallingPolicy(video: true, admin: 'RemoteAdmin');
        break;
      case 'REMOTE_VIDEO_CALL_OFF':
        policyService.setCallingPolicy(video: false, admin: 'RemoteAdmin');
        break;
      case 'REMOTE_GROUP_CHAT_ON':
        policyService.setGroupChatPolicy(true, admin: 'RemoteAdmin');
        break;
      case 'REMOTE_GROUP_CHAT_OFF':
        policyService.setGroupChatPolicy(false, admin: 'RemoteAdmin');
        break;
      default:
        if (action.startsWith('REMOTE_TTL_')) {
          final secs = int.tryParse(action.replaceFirst('REMOTE_TTL_', ''));
          if (secs != null) {
            securityService.setGlobalDisappearingTimer(secs);
          }
        }
        break;
    }
  }
}
