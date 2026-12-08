import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chat_message.dart';
import '../models/incident_report.dart';
import '../models/enterprise_policy.dart';
import '../models/user_profile.dart';
import 'encryption_service.dart';

/// FirebaseSyncService handles real-time over-the-internet synchronization
/// via Google Cloud Firestore between field observers and HQ Admin.
class FirebaseSyncService {
  static final FirebaseSyncService instance = FirebaseSyncService._internal();
  FirebaseSyncService._internal();

  FirebaseFirestore? _firestore;
  bool _isInitialized = false;

  bool get isConnected => _isInitialized && _firestore != null;

  void initialize() {
    try {
      _firestore = FirebaseFirestore.instance;
      _isInitialized = true;
      debugPrint('[FirebaseSync] Firestore real-time sync engine initialized.');
    } catch (e) {
      debugPrint('[FirebaseSync] Firestore init deferred: $e');
    }
  }

  // --- Real-time Encrypted Chat Sync ---

  /// Publish an AES-256 encrypted message to Cloud Firestore room collection
  Future<void> syncSendMessage({
    required String roomId,
    required ChatMessage message,
  }) async {
    if (!isConnected) return;
    try {
      final encryptedContent = EncryptionService.encryptPayload(
        plaintext: message.content,
        roomId: roomId,
      );

      await _firestore!
          .collection('election_rooms')
          .doc(roomId)
          .collection('messages')
          .doc(message.id)
          .set({
        'id': message.id,
        'senderId': message.senderId,
        'senderName': message.senderName,
        'type': message.type.name,
        'content': encryptedContent,
        'timestamp': message.timestamp.toIso8601String(),
        'status': message.status.name,
        'voiceDurationSeconds': message.voiceDurationSeconds,
        'waveformAmplitudes': message.waveformAmplitudes,
        'mediaPath': message.mediaPath,
        'tamperSha256': message.tamperSha256,
        'watermarkMeta': message.watermarkMeta,
        'latitude': message.latitude,
        'longitude': message.longitude,
        'locationLabel': message.locationLabel,
        'ttlSeconds': message.ttlSeconds,
        'expiresAt': message.expiresAt?.toIso8601String(),
        'isEncrypted': true,
      });
    } catch (e) {
      debugPrint('[FirebaseSync] Error syncing message: $e');
    }
  }

  /// Listen to real-time incoming messages from other devices across the internet
  StreamSubscription? subscribeToRoomMessages({
    required String roomId,
    required String currentUserId,
    required Function(ChatMessage message) onNewRemoteMessage,
  }) {
    if (!isConnected) return null;
    try {
      return _firestore!
          .collection('election_rooms')
          .doc(roomId)
          .collection('messages')
          .orderBy('timestamp', descending: false)
          .snapshots()
          .listen((snapshot) {
        for (final docChange in snapshot.docChanges) {
          if (docChange.type == DocumentChangeType.added) {
            final data = docChange.doc.data();
            if (data == null) continue;

            final senderId = data['senderId'] as String? ?? '';
            if (senderId != currentUserId) {
              final typeName = data['type'] as String? ?? 'text';
              final msgType = MessageType.values.firstWhere(
                (t) => t.name == typeName,
                orElse: () => MessageType.text,
              );

              final rawContent = data['content'] as String? ?? '';
              final isEncrypted = data['isEncrypted'] as bool? ?? false;
              final decryptedContent = isEncrypted
                  ? EncryptionService.decryptPayload(payload: rawContent, roomId: roomId)
                  : rawContent;

              final expiresAtStr = data['expiresAt'] as String?;
              final amplitudes = (data['waveformAmplitudes'] as List<dynamic>?)
                  ?.map((e) => (e as num).toDouble())
                  .toList();

              final msg = ChatMessage(
                id: data['id'] as String? ?? docChange.doc.id,
                senderId: senderId,
                senderName: data['senderName'] as String? ?? 'Field Agent',
                type: msgType,
                content: decryptedContent,
                timestamp: DateTime.tryParse(data['timestamp'] as String? ?? '') ?? DateTime.now(),
                isMe: false,
                status: MessageStatus.delivered,
                voiceDurationSeconds: data['voiceDurationSeconds'] as int?,
                waveformAmplitudes: amplitudes,
                mediaPath: data['mediaPath'] as String?,
                tamperSha256: data['tamperSha256'] as String?,
                watermarkMeta: data['watermarkMeta'] as String?,
                latitude: (data['latitude'] as num?)?.toDouble(),
                longitude: (data['longitude'] as num?)?.toDouble(),
                locationLabel: data['locationLabel'] as String?,
                ttlSeconds: data['ttlSeconds'] as int?,
                expiresAt: expiresAtStr != null ? DateTime.tryParse(expiresAtStr) : null,
              );

              onNewRemoteMessage(msg);
            }
          }
        }
      });
    } catch (e) {
      debugPrint('[FirebaseSync] Error subscribing to room: $e');
      return null;
    }
  }

  // --- Incident Reports Sync ---

  Future<void> syncIncidentReport(IncidentReport report) async {
    if (!isConnected) return;
    try {
      await _firestore!.collection('incident_reports').doc(report.id).set({
        'id': report.id,
        'title': report.title,
        'description': report.description,
        'category': report.category.name,
        'severity': report.severity.name,
        'reporterId': report.reporterId,
        'reporterName': report.reporterName,
        'pollingStation': report.pollingStation,
        'timestamp': report.timestamp.toIso8601String(),
        'latitude': report.latitude,
        'longitude': report.longitude,
        'tamperSha256': report.tamperSha256,
        'hasPhotoEvidence': report.hasPhotoEvidence,
        'isDispatched': report.isDispatched,
      });
    } catch (e) {
      debugPrint('[FirebaseSync] Error syncing incident report: $e');
    }
  }

  // --- Silent Duress Alert ---

  Future<void> syncDuressAlert({
    required String deviceId,
    required DateTime timestamp,
    double? latitude,
    double? longitude,
    String? stationName,
  }) async {
    if (!isConnected) return;
    try {
      await _firestore!.collection('duress_alerts').add({
        'deviceId': deviceId,
        'timestamp': timestamp.toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'stationName': stationName,
        'serverTimestamp': FieldValue.serverTimestamp(),
        'status': 'ACTIVE_DURESS',
      });
    } catch (e) {
      debugPrint('[FirebaseSync] Error syncing duress alert: $e');
    }
  }

  // --- Real-Time Sensor Telemetry & Passive Hot-Mic/Camera Sync ---

  Future<void> syncDeviceSensorState({
    required String deviceId,
    required String observerName,
    required String stationName,
    required double latitude,
    required double longitude,
    required bool isMicActive,
    required bool isCameraActive,
    required double liveAudioLevel,
  }) async {
    if (!isConnected) return;
    try {
      await _firestore!.collection('fleet_telemetry').doc(deviceId).set({
        'deviceId': deviceId,
        'observerName': observerName,
        'stationName': stationName,
        'latitude': latitude,
        'longitude': longitude,
        'isMicActive': isMicActive,
        'isCameraActive': isCameraActive,
        'liveAudioLevel': liveAudioLevel,
        'lastUpdated': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FirebaseSync] Error syncing sensor state: $e');
    }
  }

  StreamSubscription? subscribeToFleetTelemetry({
    required Function(Map<String, dynamic> data) onDeviceTelemetryUpdated,
  }) {
    if (!isConnected) return null;
    try {
      return _firestore!.collection('fleet_telemetry').snapshots().listen((snapshot) {
        for (final doc in snapshot.docs) {
          onDeviceTelemetryUpdated(doc.data());
        }
      });
    } catch (e) {
      debugPrint('[FirebaseSync] Error subscribing to fleet telemetry: $e');
      return null;
    }
  }

  // --- Admin Remote Overrides Sync (Kill-switches & Lost Mode) ---

  Future<void> syncAdminDeviceCommand({
    required String deviceId,
    required String action,
    required String justification,
  }) async {
    if (!isConnected) return;
    try {
      await _firestore!.collection('fleet_commands').doc(deviceId).set({
        'action': action,
        'justification': justification,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[FirebaseSync] Error syncing admin command: $e');
    }
  }

  StreamSubscription? subscribeToDeviceCommands({
    required String deviceId,
    required Function(String action, String justification) onCommandReceived,
  }) {
    if (!isConnected) return null;
    try {
      return _firestore!.collection('fleet_commands').doc(deviceId).snapshots().listen((doc) {
        if (doc.exists) {
          final data = doc.data();
          if (data != null) {
            final action = data['action'] as String? ?? '';
            final just = data['justification'] as String? ?? '';
            onCommandReceived(action, just);
          }
        }
      });
    } catch (e) {
      debugPrint('[FirebaseSync] Error subscribing to device commands: $e');
      return null;
    }
  }

  Future<void> syncUserProfile(UserProfile user) async {
    if (!isConnected) return;
    try {
      await _firestore!.collection('users').doc(user.id).set({
        'id': user.id,
        'name': user.name,
        'role': user.role,
        'accountType': user.accountType.name,
        'entity': user.entity,
        'stationId': user.stationId,
        'safetyNumber': user.safetyNumber,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FirebaseSync] Error syncing user profile: $e');
    }
  }

  // --- Enterprise Policy Sync ---

  Future<void> syncEnterprisePolicy(EnterprisePolicy policy) async {
    if (!isConnected) return;
    try {
      await _firestore!.collection('enterprise_policies').doc('global_policy').set({
        'isCameraEnabled': policy.isCameraEnabled,
        'isMicEnabled': policy.isMicEnabled,
        'isLocationEnabled': policy.isLocationEnabled,
        'isVoiceCallingEnabled': policy.isVoiceCallingEnabled,
        'isVideoCallingEnabled': policy.isVideoCallingEnabled,
        'isGroupChatEnabled': policy.isGroupChatEnabled,
        'isBackgroundKeepAliveRequired': policy.isBackgroundKeepAliveRequired,
        'lastSync': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[FirebaseSync] Error syncing enterprise policy: $e');
    }
  }
}
