import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import '../models/chat_message.dart';
import '../models/enterprise_policy.dart';
import '../models/incident_report.dart';
import 'encryption_service.dart';

/// Self-hosted FastAPI + PostgreSQL client for ElectGuard.
/// Configure server URL at build time with:
/// `flutter run --dart-define=API_BASE_URL=https://api.yourdomain.com`
class SelfHostedSyncService {
  static final SelfHostedSyncService instance = SelfHostedSyncService._internal();
  SelfHostedSyncService._internal();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');
  static String get _defaultBaseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
      return 'http://localhost:8000';
    }
    return 'http://10.0.2.2:8000';
  }

  static const _keyApiUrl = 'eg_api_base_url';
  static const _keyLiveKitUrl = 'eg_livekit_url_override';

  static String _baseUrl = _defaultBaseUrl;
  static String? _liveKitUrlOverride;

  static String get baseUrl => _baseUrl;
  static String? get liveKitUrlOverride => _liveKitUrlOverride;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<void> loadSavedServerConfig() async {
    try {
      final savedApi = await _storage.read(key: _keyApiUrl);
      if (savedApi != null && savedApi.trim().isNotEmpty) {
        _baseUrl = _normalizeUrl(savedApi);
      }
      final savedLk = await _storage.read(key: _keyLiveKitUrl);
      if (savedLk != null && savedLk.trim().isNotEmpty) {
        _liveKitUrlOverride = _normalizeUrl(savedLk);
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Load server config note: $e');
    }
  }

  Future<void> updateServerConfig({
    required String apiUrl,
    String? liveKitUrl,
  }) async {
    _baseUrl = _normalizeUrl(apiUrl);
    final trimmedLk = liveKitUrl?.trim() ?? '';
    _liveKitUrlOverride = trimmedLk.isNotEmpty ? _normalizeUrl(trimmedLk) : null;

    try {
      await _storage.write(key: _keyApiUrl, value: _baseUrl);
      if (_liveKitUrlOverride != null) {
        await _storage.write(key: _keyLiveKitUrl, value: _liveKitUrlOverride!);
      } else {
        await _storage.delete(key: _keyLiveKitUrl);
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Save server config note: $e');
    }
  }

  Future<bool> testConnection([String? candidateUrl]) async {
    final target = _normalizeUrl(candidateUrl ?? _baseUrl);
    try {
      final res = await http
          .get(Uri.parse('$target/health'))
          .timeout(const Duration(seconds: 4));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static String _normalizeUrl(String raw) {
    var url = raw.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  String? _jwtToken;
  bool get isAuthenticated => _jwtToken != null && _jwtToken!.isNotEmpty;

  WebSocketChannel? _fleetChannel;
  StreamSubscription? _fleetSub;
  WebSocketChannel? _commandChannel;
  StreamSubscription? _commandSub;
  WebSocketChannel? _broadcastChannel;
  StreamSubscription? _broadcastSub;
  final Map<String, WebSocketChannel> _roomChannels = {};
  final Map<String, StreamSubscription> _roomSubs = {};

  String get _wsBaseUrl {
    if (baseUrl.startsWith('https://')) {
      return baseUrl.replaceFirst('https://', 'wss://');
    }
    return baseUrl.replaceFirst('http://', 'ws://');
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_jwtToken != null) 'Authorization': 'Bearer $_jwtToken',
      };

  Future<bool> isServerInitialized() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/api/v1/auth/status'))
          .timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return data['initialized'] as bool? ?? false;
      }
    } catch (_) {}
    return false;
  }

  Future<bool> bootstrapAdmin({
    required String name,
    required String entity,
    required String pin,
    String? duressPin,
  }) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/bootstrap-admin'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'entity': entity,
          'pin': pin,
          if (duressPin != null && duressPin.isNotEmpty) 'duress_pin': duressPin,
        }),
      );
      return res.statusCode == 201;
    } catch (e) {
      debugPrint('[SelfHostedSync] Bootstrap admin note: $e');
      return false;
    }
  }

  Future<bool> createUserByAdmin({
    required String name,
    required String entity,
    required String accountType,
    required String pin,
    String? duressPin,
  }) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/users'),
        headers: _headers,
        body: jsonEncode({
          'name': name,
          'entity': entity,
          'account_type': accountType,
          'pin': pin,
          if (duressPin != null && duressPin.isNotEmpty) 'duress_pin': duressPin,
        }),
      );
      return res.statusCode == 201;
    } catch (e) {
      debugPrint('[SelfHostedSync] Create user note: $e');
      return false;
    }
  }

  Future<bool> revokeUser(String userId) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.delete(
        Uri.parse('$baseUrl/api/v1/auth/users/$userId'),
        headers: _headers,
      );
      return res.statusCode == 204;
    } catch (e) {
      debugPrint('[SelfHostedSync] Revoke user note: $e');
      return false;
    }
  }

  Future<bool> resetUserPinByAdmin({
    required String userId,
    required String newPin,
    String? newDuressPin,
  }) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/users/$userId/reset-pin'),
        headers: _headers,
        body: jsonEncode({
          'new_pin': newPin,
          if (newDuressPin != null && newDuressPin.isNotEmpty) 'new_duress_pin': newDuressPin,
        }),
      );
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[SelfHostedSync] Reset PIN note: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchPendingCommands(String deviceId) async {
    if (!isAuthenticated) return [];
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/v1/fleet/commands/$deviceId/pending'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Fetch pending commands note: $e');
    }
    return [];
  }

  Future<void> acknowledgeCommand(String commandId) async {
    if (!isAuthenticated) return;
    try {
      await http.post(
        Uri.parse('$baseUrl/api/v1/fleet/commands/$commandId/ack'),
        headers: _headers,
      );
    } catch (e) {
      debugPrint('[SelfHostedSync] Ack command note: $e');
    }
  }

  Future<bool> sendBroadcastAlert({
    required String title,
    required String message,
    String severity = 'critical',
  }) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/fleet/broadcast'),
        headers: _headers,
        body: jsonEncode({
          'title': title,
          'message': message,
          'severity': severity,
        }),
      );
      return res.statusCode == 201;
    } catch (e) {
      debugPrint('[SelfHostedSync] Broadcast note: $e');
      return false;
    }
  }

  void connectBroadcastWebSocket({
    required void Function(Map<String, dynamic> alert) onAlert,
  }) {
    if (!isAuthenticated || _broadcastChannel != null) return;
    try {
      final uri = Uri.parse('$_wsBaseUrl/ws/broadcast?token=$_jwtToken');
      _broadcastChannel = WebSocketChannel.connect(uri);
      _broadcastSub = _broadcastChannel!.stream.listen(
        (raw) {
          try {
            onAlert(jsonDecode(raw as String) as Map<String, dynamic>);
          } catch (_) {}
        },
        onError: (e) => debugPrint('[SelfHostedSync] Broadcast WS error: $e'),
        onDone: () {
          _broadcastChannel = null;
          _broadcastSub = null;
        },
      );
    } catch (e) {
      debugPrint('[SelfHostedSync] Broadcast WS connect note: $e');
    }
  }

  Future<Map<String, dynamic>?> loginWithPin({
    required String pin,
    required String deviceId,
    double? latitude,
    double? longitude,
    String? stationName,
  }) async {
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'pin': pin,
          'device_id': deviceId,
          'latitude': latitude,
          'longitude': longitude,
          'station_name': stationName,
        }),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        _jwtToken = data['access_token'] as String?;
        return data;
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Login note: $e');
    }
    return null;
  }

  // --- Encrypted Messaging & Rooms ---

  Future<List<Map<String, dynamic>>> fetchRooms() async {
    if (!isAuthenticated) return [];
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/v1/rooms'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Fetch rooms note: $e');
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> fetchUsers() async {
    if (!isAuthenticated) return [];
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/v1/auth/users'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Fetch users note: $e');
    }
    return [];
  }

  Future<bool> createRoom({
    required String id,
    required String name,
    required String roomType,
    required String description,
    required int disappearingTtl,
    required List<String> participantIds,
  }) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/rooms'),
        headers: _headers,
        body: jsonEncode({
          'id': id,
          'name': name,
          'room_type': roomType,
          'description': description,
          'disappearing_ttl': disappearingTtl,
          'participant_ids': participantIds,
        }),
      );
      return res.statusCode == 201 || res.statusCode == 200;
    } catch (e) {
      debugPrint('[SelfHostedSync] Create room note: $e');
      return false;
    }
  }

  Future<List<ChatMessage>> fetchRoomMessages({
    required String roomId,
    required String currentUserId,
  }) async {
    if (!isAuthenticated) return [];
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/v1/rooms/$roomId/messages'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list
            .cast<Map<String, dynamic>>()
            .map((item) => _parseMessage(item, roomId, currentUserId))
            .toList();
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Fetch room messages note: $e');
    }
    return [];
  }

  Future<bool> sendCallSignal({
    required String callId,
    required String event,
    required String roomName,
    required String callType,
    required String title,
    required bool isGroup,
    required List<String> targetUserIds,
  }) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/calls/signal'),
        headers: _headers,
        body: jsonEncode({
          'call_id': callId,
          'event': event,
          'room_name': roomName,
          'call_type': callType,
          'title': title,
          'is_group': isGroup,
          'target_user_ids': targetUserIds,
        }),
      );
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[SelfHostedSync] Call signal note: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchPendingCalls() async {
    if (!isAuthenticated) return [];
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/v1/calls/pending'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Fetch pending calls note: $e');
    }
    return [];
  }

  ChatMessage _parseMessage(Map<String, dynamic> data, String roomId, String currentUserId) {
    final senderId = data['sender_id'] as String? ?? '';
    final typeName = data['type'] as String? ?? 'text';
    final msgType = MessageType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => MessageType.text,
    );

    final rawContent = data['content'] as String? ?? '';
    final isEncrypted = data['is_encrypted'] as bool? ?? true;
    final decrypted = isEncrypted
        ? EncryptionService.decryptPayload(payload: rawContent, roomId: roomId)
        : rawContent;

    final amplitudes = (data['waveform_amplitudes'] as List<dynamic>?)
        ?.map((e) => (e as num).toDouble())
        .toList();

    return ChatMessage(
      id: data['id'] as String? ?? '',
      senderId: senderId,
      senderName: data['sender_name'] as String? ?? 'Field Agent',
      type: msgType,
      content: decrypted,
      timestamp: DateTime.tryParse(data['timestamp'] as String? ?? '') ?? DateTime.now(),
      isMe: senderId == currentUserId,
      status: MessageStatus.delivered,
      voiceDurationSeconds: data['voice_duration_seconds'] as int?,
      waveformAmplitudes: amplitudes,
      mediaPath: data['media_path'] as String?,
      tamperSha256: data['tamper_sha256'] as String?,
      watermarkMeta: data['watermark_meta'] as String?,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      locationLabel: data['location_label'] as String?,
      ttlSeconds: data['ttl_seconds'] as int?,
      expiresAt: data['expires_at'] != null
          ? DateTime.tryParse(data['expires_at'] as String)
          : null,
    );
  }

  Future<bool> sendMessage({
    required String roomId,
    required ChatMessage message,
  }) async {
    if (!isAuthenticated) return false;
    try {
      final encryptedContent = EncryptionService.encryptPayload(
        plaintext: message.content,
        roomId: roomId,
      );
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/rooms/$roomId/messages'),
        headers: _headers,
        body: jsonEncode({
          'id': message.id,
          'type': message.type.name,
          'content': encryptedContent,
          'is_encrypted': true,
          'voice_duration_seconds': message.voiceDurationSeconds,
          'waveform_amplitudes': message.waveformAmplitudes,
          'tamper_sha256': message.tamperSha256,
          'watermark_meta': message.watermarkMeta,
          'latitude': message.latitude,
          'longitude': message.longitude,
          'location_label': message.locationLabel,
          'ttl_seconds': message.ttlSeconds,
          'expires_at': message.expiresAt?.toIso8601String(),
        }),
      );
      return res.statusCode == 201;
    } catch (e) {
      debugPrint('[SelfHostedSync] Send message note: $e');
      return false;
    }
  }

  void connectRoomWebSocket({
    required String roomId,
    required String currentUserId,
    required void Function(ChatMessage message) onRemoteMessage,
  }) {
    if (!isAuthenticated || _roomChannels.containsKey(roomId)) return;
    try {
      final uri = Uri.parse('$_wsBaseUrl/ws/rooms/$roomId?token=$_jwtToken');
      final channel = WebSocketChannel.connect(uri);
      _roomChannels[roomId] = channel;
      _roomSubs[roomId] = channel.stream.listen(
        (raw) {
          try {
            final data = jsonDecode(raw as String) as Map<String, dynamic>;
            final senderId = data['sender_id'] as String? ?? '';
            if (senderId == currentUserId) return;
            onRemoteMessage(_parseMessage(data, roomId, currentUserId));
          } catch (e) {
            debugPrint('[SelfHostedSync] Room WS parse note: $e');
          }
        },
        onError: (e) => debugPrint('[SelfHostedSync] Room WS error: $e'),
        onDone: () {
          _roomChannels.remove(roomId);
          _roomSubs.remove(roomId);
        },
      );
    } catch (e) {
      debugPrint('[SelfHostedSync] Room WS connect note: $e');
    }
  }

  // --- Fleet Telemetry & Remote Node Control ---

  Future<bool> sendFleetTelemetry({
    required String deviceId,
    required String observerName,
    required String stationName,
    required double latitude,
    required double longitude,
    required bool isMicActive,
    required bool isCameraActive,
    required double liveAudioLevel,
    bool isLostMode = false,
    double batteryLevel = 1.0,
  }) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/fleet/telemetry'),
        headers: _headers,
        body: jsonEncode({
          'device_id': deviceId,
          'observer_name': observerName,
          'station_name': stationName,
          'latitude': latitude,
          'longitude': longitude,
          'is_mic_active': isMicActive,
          'is_camera_active': isCameraActive,
          'live_audio_level': liveAudioLevel,
          'is_lost_mode': isLostMode,
          'battery_level': batteryLevel,
        }),
      );
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[SelfHostedSync] Telemetry note: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchFleetTelemetry() async {
    if (!isAuthenticated) return [];
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/v1/fleet/telemetry'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Fetch telemetry note: $e');
    }
    return [];
  }

  Future<bool> sendAdminDeviceCommand({
    required String deviceId,
    required String action,
    required String justification,
  }) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/fleet/commands'),
        headers: _headers,
        body: jsonEncode({
          'device_id': deviceId,
          'action': action,
          'justification': justification,
        }),
      );
      return res.statusCode == 201;
    } catch (e) {
      debugPrint('[SelfHostedSync] Send command note: $e');
      return false;
    }
  }

  void connectFleetWebSocket({
    required void Function(Map<String, dynamic> telemetry) onTelemetry,
  }) {
    if (!isAuthenticated || _fleetChannel != null) return;
    try {
      final uri = Uri.parse('$_wsBaseUrl/ws/fleet?token=$_jwtToken');
      _fleetChannel = WebSocketChannel.connect(uri);
      _fleetSub = _fleetChannel!.stream.listen(
        (raw) {
          try {
            final data = jsonDecode(raw as String) as Map<String, dynamic>;
            onTelemetry(data);
          } catch (e) {
            debugPrint('[SelfHostedSync] Fleet WS parse note: $e');
          }
        },
        onError: (e) => debugPrint('[SelfHostedSync] Fleet WS error: $e'),
        onDone: () {
          _fleetChannel = null;
          _fleetSub = null;
        },
      );
    } catch (e) {
      debugPrint('[SelfHostedSync] Fleet WS connect note: $e');
    }
  }

  void connectDeviceCommandWebSocket({
    required String deviceId,
    required void Function(String action, String justification) onCommand,
  }) {
    if (!isAuthenticated || _commandChannel != null) return;
    try {
      final uri = Uri.parse('$_wsBaseUrl/ws/commands/$deviceId?token=$_jwtToken');
      _commandChannel = WebSocketChannel.connect(uri);
      _commandSub = _commandChannel!.stream.listen(
        (raw) {
          try {
            final data = jsonDecode(raw as String) as Map<String, dynamic>;
            final cmdId = data['id'] as String? ?? '';
            final action = data['action'] as String? ?? '';
            final justification = data['justification'] as String? ?? '';
            if (action.isNotEmpty) {
              onCommand(action, justification);
              if (cmdId.isNotEmpty) {
                acknowledgeCommand(cmdId);
              }
            }
          } catch (e) {
            debugPrint('[SelfHostedSync] Command WS parse note: $e');
          }
        },
        onError: (e) => debugPrint('[SelfHostedSync] Command WS error: $e'),
        onDone: () {
          _commandChannel = null;
          _commandSub = null;
        },
      );
    } catch (e) {
      debugPrint('[SelfHostedSync] Command WS connect note: $e');
    }
  }

  // --- Incidents & Policy ---

  Future<bool> syncIncidentReport(IncidentReport report) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/incidents'),
        headers: _headers,
        body: jsonEncode({
          'id': report.id,
          'title': report.title,
          'description': report.description,
          'category': report.category.name,
          'severity': report.severity.name,
          'polling_station': report.pollingStation,
          'latitude': report.latitude,
          'longitude': report.longitude,
          'tamper_sha256': report.tamperSha256,
          'has_photo_evidence': report.hasPhotoEvidence,
          'is_dispatched': report.isDispatched,
        }),
      );
      return res.statusCode == 201;
    } catch (e) {
      debugPrint('[SelfHostedSync] Incident sync note: $e');
      return false;
    }
  }

  Future<bool> syncEnterprisePolicy(EnterprisePolicy policy) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.put(
        Uri.parse('$baseUrl/api/v1/policy'),
        headers: _headers,
        body: jsonEncode({
          'is_camera_enabled': policy.isCameraEnabled,
          'is_mic_enabled': policy.isMicEnabled,
          'is_location_enabled': policy.isLocationEnabled,
          'is_voice_calling_enabled': policy.isVoiceCallingEnabled,
          'is_video_calling_enabled': policy.isVideoCallingEnabled,
          'is_group_chat_enabled': policy.isGroupChatEnabled,
          'is_background_keep_alive_required': policy.isBackgroundKeepAliveRequired,
        }),
      );
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[SelfHostedSync] Policy sync note: $e');
      return false;
    }
  }

  Future<bool> uploadNodeRecording({
    required String deviceId,
    required int durationSeconds,
    required Uint8List audioBytes,
    required String sha256Hash,
    String mediaType = 'audio',
    String? cameraLens,
  }) async {
    if (!isAuthenticated) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/media/recordings'),
        headers: _headers,
        body: jsonEncode({
          'device_id': deviceId,
          'duration_seconds': durationSeconds,
          'media_type': mediaType,
          'camera_lens': cameraLens,
          'media_base64': base64Encode(audioBytes),
          'sha256_hash': sha256Hash,
        }),
      );
      return res.statusCode == 201;
    } catch (e) {
      debugPrint('[SelfHostedSync] Upload recording note: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchNodeRecordings() async {
    if (!isAuthenticated) return [];
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/v1/media/recordings'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Fetch recordings note: $e');
    }
    return [];
  }

  Future<Uint8List?> fetchNodeRecordingBytes(String recordingId) async {
    if (!isAuthenticated) return null;
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/v1/media/recordings/$recordingId'),
        headers: _headers,
      );
      if (res.statusCode == 200) {
        return res.bodyBytes;
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] Download recording note: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> fetchLiveKitToken({
    required String roomName,
    bool canPublish = true,
    bool canSubscribe = true,
  }) async {
    if (!isAuthenticated) return null;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/api/v1/media/token'),
        headers: _headers,
        body: jsonEncode({
          'room_name': roomName,
          'can_publish': canPublish,
          'can_subscribe': canSubscribe,
        }),
      );
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('[SelfHostedSync] LiveKit token note: $e');
    }
    return null;
  }

  /// Closes the WebSocket channel and subscription for a single room, allowing
  /// the client to reconnect under a different user id without leaking sockets.
  void disconnectRoom(String roomId) {
    _roomSubs[roomId]?.cancel();
    _roomSubs.remove(roomId);
    _roomChannels[roomId]?.sink.close();
    _roomChannels.remove(roomId);
  }

  void disconnectAllWebSockets() {
    _fleetSub?.cancel();
    _fleetChannel?.sink.close();
    _fleetSub = null;
    _fleetChannel = null;

    _commandSub?.cancel();
    _commandChannel?.sink.close();
    _commandSub = null;
    _commandChannel = null;

    _broadcastSub?.cancel();
    _broadcastChannel?.sink.close();
    _broadcastSub = null;
    _broadcastChannel = null;

    for (final sub in _roomSubs.values) {
      sub.cancel();
    }
    for (final ch in _roomChannels.values) {
      ch.sink.close();
    }
    _roomSubs.clear();
    _roomChannels.clear();
  }

  void clearSession() {
    disconnectAllWebSockets();
    _jwtToken = null;
  }
}
