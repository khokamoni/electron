import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import '../models/user_profile.dart';
import 'firebase_sync_service.dart';
import 'self_hosted_sync_service.dart';

enum AppLockState {
  locked,
  unlocked,
  duressDecoy,
}

class _UserAuthRecord {
  final String id;
  final String name;
  final String entity;
  final String stationId;
  final UserAccountType accountType;
  final String pinHash;
  final String? duressPinHash;
  final String safetyNumber;
  final DateTime createdAt;

  _UserAuthRecord({
    required this.id,
    required this.name,
    required this.entity,
    required this.stationId,
    required this.accountType,
    required this.pinHash,
    this.duressPinHash,
    required this.safetyNumber,
    required this.createdAt,
  });

  UserProfile toProfile() {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : (parts.isNotEmpty ? parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase() : 'US');

    return UserProfile(
      id: id,
      name: name,
      role: accountType == UserAccountType.admin ? 'Admin User' : 'Exit Node User',
      accountType: accountType,
      entity: entity,
      avatarInitials: initials,
      safetyNumber: safetyNumber,
      stationId: stationId.isNotEmpty ? stationId : entity,
      isOnline: true,
      lastSeen: DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'entity': entity,
        'stationId': stationId,
        'accountType': accountType.name,
        'pinHash': pinHash,
        'duressPinHash': duressPinHash,
        'safetyNumber': safetyNumber,
        'createdAt': createdAt.toIso8601String(),
      };

  factory _UserAuthRecord.fromJson(Map<String, dynamic> json) {
    final typeName = json['accountType'] as String? ?? 'exitNode';
    return _UserAuthRecord(
      id: json['id'] as String,
      name: json['name'] as String,
      entity: json['entity'] as String? ?? 'Field Operations',
      stationId: json['stationId'] as String? ?? '',
      accountType: typeName == 'admin' ? UserAccountType.admin : UserAccountType.exitNode,
      pinHash: json['pinHash'] as String,
      duressPinHash: json['duressPinHash'] as String?,
      safetyNumber: json['safetyNumber'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class SecurityService extends ChangeNotifier {
  static const _channel = MethodChannel('com.secureelection.app/security');
  static const _keyMasterHash = 'eg_master_pin_hash';
  static const _keyDuressHash = 'eg_duress_pin_hash';
  static const _keyAdminHash = 'eg_admin_pin_hash';
  static const _keySalt = 'eg_pin_salt';
  static const _keyBiometric = 'eg_biometric_enabled';
  static const _keyScreenSec = 'eg_screen_security';
  static const _keyE2eeKey = 'eg_e2ee_master_key';
  static const _keyDeviceId = 'eg_device_id';
  static const _keyProvisioned = 'eg_is_provisioned';
  static const _keyUsersRegistry = 'eg_users_registry_v1';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final LocalAuthentication _localAuth = LocalAuthentication();

  String _salt = '';
  String _masterPinHash = '';
  String _duressPinHash = '';
  String _adminPinHash = '';
  String _e2eeMasterKey = '';
  String _deviceId = '';
  bool _isProvisioned = false;
  bool _isServerInitialized = false;

  final List<_UserAuthRecord> _users = [];
  UserProfile? _currentUser;

  bool _biometricEnabled = true;
  bool _screenSecurityEnabled = true; // FLAG_SECURE / Anti-screenshot
  bool _stealthDecoyIcon = false;
  int _globalDisappearingTimerSeconds = 300; // 5 minutes default
  AppLockState _lockState = AppLockState.locked;
  bool _isWiped = false;
  int _failedAttempts = 0;

  /// Optional callback invoked when duress PIN is entered (e.g. to include GPS coords)
  Future<void> Function()? onDuressTriggered;

  AppLockState get lockState => _lockState;
  bool get isLocked => _lockState == AppLockState.locked;
  bool get isDecoy => _lockState == AppLockState.duressDecoy;
  bool get biometricEnabled => _biometricEnabled;
  bool get screenSecurityEnabled => _screenSecurityEnabled;
  bool get stealthDecoyIcon => _stealthDecoyIcon;
  int get globalDisappearingTimerSeconds => _globalDisappearingTimerSeconds;
  bool get isWiped => _isWiped;
  bool get isProvisioned => _isProvisioned || _users.isNotEmpty;
  bool get isServerInitialized => _isServerInitialized;
  bool get showInitialAdminSetup => !isProvisioned && !_isServerInitialized;
  int get failedAttempts => _failedAttempts;
  String get deviceId => _deviceId.isNotEmpty ? _deviceId : 'DEV-OBS-UNPROVISIONED';
  String get e2eeMasterKey => _e2eeMasterKey;

  UserProfile? get currentUser => _currentUser;
  bool get isAdmin => _currentUser?.accountType == UserAccountType.admin;
  List<UserProfile> get registeredUsers =>
      List.unmodifiable(_users.map((u) => u.toProfile()));

  SecurityService() {
    _initializeSecureState();
  }

  Future<void> _initializeSecureState() async {
    try {
      final provisioned = await _storage.read(key: _keyProvisioned);
      _salt = await _storage.read(key: _keySalt) ?? _generateRandomHex(16);
      _deviceId = await _storage.read(key: _keyDeviceId) ?? 'DEV-OBS-${_generateRandomHex(4).toUpperCase()}';
      _e2eeMasterKey = await _storage.read(key: _keyE2eeKey) ?? _generateRandomHex(32);

      final usersJson = await _storage.read(key: _keyUsersRegistry);
      if (usersJson != null && usersJson.isNotEmpty) {
        final decoded = jsonDecode(usersJson) as List<dynamic>;
        _users.clear();
        for (final item in decoded) {
          _users.add(_UserAuthRecord.fromJson(item as Map<String, dynamic>));
        }
      }

      if (provisioned == 'true' || _users.isNotEmpty) {
        _masterPinHash = await _storage.read(key: _keyMasterHash) ?? '';
        _duressPinHash = await _storage.read(key: _keyDuressHash) ?? '';
        _adminPinHash = await _storage.read(key: _keyAdminHash) ?? '';
        _isProvisioned = _masterPinHash.isNotEmpty || _users.isNotEmpty;
      } else {
        await _storage.write(key: _keySalt, value: _salt);
        await _storage.write(key: _keyDeviceId, value: _deviceId);
        await _storage.write(key: _keyE2eeKey, value: _e2eeMasterKey);
        _isProvisioned = false;
      }

      final bio = await _storage.read(key: _keyBiometric);
      if (bio != null) _biometricEnabled = bio == 'true';

      final screenSec = await _storage.read(key: _keyScreenSec);
      if (screenSec != null) _screenSecurityEnabled = screenSec == 'true';

      await _applyScreenSecurity(_screenSecurityEnabled);
      _isServerInitialized = await SelfHostedSyncService.instance.isServerInitialized();
      notifyListeners();
    } catch (e) {
      debugPrint('[SecurityService] SecureStorage fallback: $e');
      if (_salt.isEmpty) _salt = _generateRandomHex(16);
      if (_e2eeMasterKey.isEmpty) _e2eeMasterKey = _generateRandomHex(32);
      if (_deviceId.isEmpty) _deviceId = 'DEV-OBS-LOCAL';
      _isServerInitialized = await SelfHostedSyncService.instance.isServerInitialized();
      notifyListeners();
    }
  }

  String _generateRandomHex(int bytesLength) {
    final rand = Random.secure();
    final bytes = List<int>.generate(bytesLength, (_) => rand.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  String _hashPin(String pin) {
    final payload = '$_salt:$pin:ELECTGUARD_AUTH_V2';
    return sha256.convert(utf8.encode(payload)).toString();
  }

  Future<void> _persistUsers() async {
    try {
      final encoded = jsonEncode(_users.map((u) => u.toJson()).toList());
      await _storage.write(key: _keyUsersRegistry, value: encoded);
      await _storage.write(key: _keyProvisioned, value: 'true');
      await _storage.write(key: _keySalt, value: _salt);
    } catch (e) {
      debugPrint('[SecurityService] Error persisting user registry: $e');
    }
  }

  /// Create a new Admin or Exit Node user with a 4-digit PIN, name, and entity.
  /// Returns null on success, or an error message string if validation fails.
  Future<String?> createUserWithPin({
    required String name,
    required String entity,
    String? stationId,
    required UserAccountType accountType,
    required String pin,
    String? duressPin,
  }) async {
    final trimmedName = name.trim();
    final trimmedEntity = entity.trim();
    final trimmedPin = pin.trim();
    final trimmedDuress = duressPin?.trim();

    if (trimmedName.isEmpty) return 'Name is required.';
    if (trimmedEntity.isEmpty) return 'Entity / Organization is required.';
    if (!RegExp(r'^\d{4}$').hasMatch(trimmedPin)) {
      return 'Access PIN must be exactly 4 digits.';
    }
    if (trimmedDuress != null && trimmedDuress.isNotEmpty) {
      if (!RegExp(r'^\d{4}$').hasMatch(trimmedDuress)) {
        return 'Duress PIN must be exactly 4 digits.';
      }
      if (trimmedDuress == trimmedPin) {
        return 'Duress PIN must differ from Access PIN.';
      }
    }

    if (_salt.isEmpty) _salt = _generateRandomHex(16);
    if (_e2eeMasterKey.isEmpty) _e2eeMasterKey = _generateRandomHex(32);
    if (_deviceId.isEmpty) _deviceId = 'DEV-OBS-${_generateRandomHex(4).toUpperCase()}';

    final newPinHash = _hashPin(trimmedPin);
    final newDuressHash = (trimmedDuress != null && trimmedDuress.isNotEmpty)
        ? _hashPin(trimmedDuress)
        : null;

    // Ensure PIN does not collide with another user's PIN or duress PIN
    final collision = _users.any(
      (u) =>
          u.pinHash == newPinHash ||
          (u.duressPinHash != null && u.duressPinHash == newPinHash) ||
          (newDuressHash != null &&
              (u.pinHash == newDuressHash || u.duressPinHash == newDuressHash)),
    );
    if (collision) {
      return 'This PIN is already assigned to another user.';
    }

    final userId = 'usr_${_generateRandomHex(6)}';
    final record = _UserAuthRecord(
      id: userId,
      name: trimmedName,
      entity: trimmedEntity,
      stationId: (stationId ?? '').trim().isNotEmpty ? stationId!.trim() : trimmedEntity,
      accountType: accountType,
      pinHash: newPinHash,
      duressPinHash: newDuressHash,
      safetyNumber: generateSafetyNumber(userId, _deviceId),
      createdAt: DateTime.now(),
    );

    _users.add(record);
    _isProvisioned = true;
    _isWiped = false;
    if (accountType == UserAccountType.admin && _adminPinHash.isEmpty) {
      _adminPinHash = newPinHash;
    }

    await _persistUsers();
    notifyListeners();
    return null;
  }

  /// Remove a registered user (Admin action; cannot delete the active user)
  Future<bool> deleteRegisteredUser(String userId) async {
    if (_currentUser?.id == userId) return false;
    final initialLen = _users.length;
    _users.removeWhere((u) => u.id == userId);
    if (_users.length == initialLen) return false;
    await _persistUsers();
    notifyListeners();
    return true;
  }

  /// Fetch all users from the backend and merge them into the local registry.
  /// This ensures users created via the Admin Panel / backend appear in the
  /// local user list (e.g. for the Exit Node & User Portal).
  Future<void> loadUsersFromServer() async {
    if (!SelfHostedSyncService.instance.isAuthenticated) return;
    try {
      final remoteUsers = await SelfHostedSyncService.instance.fetchUsers();
      for (final raw in remoteUsers) {
        final id = raw['id'] as String?;
        if (id == null || id.isEmpty) continue;

        // Skip if already in local registry
        if (_users.any((u) => u.id == id)) continue;

        final accountTypeStr = raw['account_type'] as String? ?? 'exitNode';
        final accountType = accountTypeStr == 'admin' ? UserAccountType.admin : UserAccountType.exitNode;

        final record = _UserAuthRecord(
          id: id,
          name: raw['name'] as String? ?? 'Unknown User',
          entity: raw['entity'] as String? ?? 'Field Operations',
          stationId: raw['station_id'] as String? ?? '',
          accountType: accountType,
          pinHash: '', // PIN hash is not returned by the server for security
          duressPinHash: null,
          safetyNumber: raw['safety_number'] as String? ?? generateSafetyNumber(id, deviceId),
          createdAt: DateTime.tryParse(raw['created_at'] as String? ?? '') ?? DateTime.now(),
        );

        _users.add(record);
      }
      await _persistUsers();
      notifyListeners();
    } catch (e) {
      debugPrint('[SecurityService] Load users from server note: $e');
    }
  }

  /// Admin action: reset a user's 4-digit PIN (and optional duress PIN) without exposing plaintext
  Future<String?> resetUserPin({
    required String userId,
    required String newPin,
    String? newDuressPin,
  }) async {
    final trimmedPin = newPin.trim();
    final trimmedDuress = newDuressPin?.trim();

    if (!RegExp(r'^\d{4}$').hasMatch(trimmedPin)) {
      return 'New PIN must be exactly 4 digits.';
    }
    if (trimmedDuress != null && trimmedDuress.isNotEmpty) {
      if (!RegExp(r'^\d{4}$').hasMatch(trimmedDuress)) {
        return 'Duress PIN must be exactly 4 digits.';
      }
      if (trimmedDuress == trimmedPin) {
        return 'Duress PIN must differ from Access PIN.';
      }
    }

    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx == -1) return 'User not found.';

    final newHash = _hashPin(trimmedPin);
    final newDuressHash =
        (trimmedDuress != null && trimmedDuress.isNotEmpty) ? _hashPin(trimmedDuress) : _users[idx].duressPinHash;

    final collision = _users.any(
      (u) =>
          u.id != userId &&
          (u.pinHash == newHash ||
              (u.duressPinHash != null && u.duressPinHash == newHash) ||
              (newDuressHash != null && (u.pinHash == newDuressHash || u.duressPinHash == newDuressHash))),
    );
    if (collision) return 'This PIN is already assigned to another user.';

    final existing = _users[idx];
    _users[idx] = _UserAuthRecord(
      id: existing.id,
      name: existing.name,
      entity: existing.entity,
      stationId: existing.stationId,
      accountType: existing.accountType,
      pinHash: newHash,
      duressPinHash: newDuressHash,
      safetyNumber: existing.safetyNumber,
      createdAt: existing.createdAt,
    );

    await _persistUsers();
    notifyListeners();
    return null;
  }

  /// First-time device provisioning or PIN rotation (creates/updates default Admin account)
  Future<void> provisionPins({
    required String masterPin,
    required String duressPin,
    required String adminPin,
    String name = 'Chief Administrator',
    String entity = 'HQ Command',
  }) async {
    if (_salt.isEmpty) _salt = _generateRandomHex(16);
    if (_e2eeMasterKey.isEmpty) _e2eeMasterKey = _generateRandomHex(32);
    if (_deviceId.isEmpty) _deviceId = 'DEV-OBS-${_generateRandomHex(4).toUpperCase()}';

    _masterPinHash = _hashPin(masterPin);
    _duressPinHash = _hashPin(duressPin);
    _adminPinHash = _hashPin(adminPin);
    _isProvisioned = true;
    _isWiped = false;

    // Register primary admin user in registry if not already present
    _users.removeWhere((u) => u.id == 'usr_primary_admin');
    _users.insert(
      0,
      _UserAuthRecord(
        id: 'usr_primary_admin',
        name: name,
        entity: entity,
        stationId: entity,
        accountType: UserAccountType.admin,
        pinHash: _masterPinHash,
        duressPinHash: _duressPinHash,
        safetyNumber: generateSafetyNumber('usr_primary_admin', _deviceId),
        createdAt: DateTime.now(),
      ),
    );

    try {
      await _storage.write(key: _keySalt, value: _salt);
      await _storage.write(key: _keyMasterHash, value: _masterPinHash);
      await _storage.write(key: _keyDuressHash, value: _duressPinHash);
      await _storage.write(key: _keyAdminHash, value: _adminPinHash);
      await _storage.write(key: _keyE2eeKey, value: _e2eeMasterKey);
      await _storage.write(key: _keyDeviceId, value: _deviceId);
      await _storage.write(key: _keyProvisioned, value: 'true');
      await _persistUsers();
    } catch (e) {
      debugPrint('[SecurityService] Error persisting provisioned PINs: $e');
    }

    notifyListeners();
  }

  /// Async unlock handler: checks local cache first, then authenticates against
  /// the FastAPI backend so newly provisioned users (e.g. node1) can log in on any fresh device.
  Future<bool> authenticateWithPinAsync(String pin) async {
    if (authenticateWithPin(pin)) {
      if (!SelfHostedSyncService.instance.isAuthenticated) {
        await SelfHostedSyncService.instance.loginWithPin(
          pin: pin,
          deviceId: deviceId,
        );
      }
      return true;
    }

    final data = await SelfHostedSyncService.instance.loginWithPin(
      pin: pin,
      deviceId: deviceId,
    );
    if (data == null) {
      return false;
    }

    final userMap = data['user'] as Map<String, dynamic>?;
    if (userMap == null) return false;

    final isDuress = data['duress'] as bool? ?? false;
    final accountTypeStr = userMap['account_type'] as String? ?? 'exitNode';
    final accountType = accountTypeStr == 'admin' ? UserAccountType.admin : UserAccountType.exitNode;
    final id = userMap['id'] as String? ?? 'usr_${_generateRandomHex(6)}';
    final name = userMap['name'] as String? ?? 'Node User';
    final entity = userMap['entity'] as String? ?? 'Field';
    final stationId = userMap['station_id'] as String? ?? entity;
    final safetyNumber = userMap['safety_number'] as String? ?? generateSafetyNumber(id, deviceId);

    if (_salt.isEmpty) _salt = _generateRandomHex(16);
    if (_deviceId.isEmpty) _deviceId = 'DEV-OBS-${_generateRandomHex(4).toUpperCase()}';

    final pinHash = _hashPin(pin);
    if (!isDuress) {
      _users.removeWhere((u) => u.id == id);
      _users.add(
        _UserAuthRecord(
          id: id,
          name: name,
          entity: entity,
          stationId: stationId,
          accountType: accountType,
          pinHash: pinHash,
          safetyNumber: safetyNumber,
          createdAt: DateTime.now(),
        ),
      );
      _isProvisioned = true;
      await _persistUsers();
    }

    final record = _UserAuthRecord(
      id: id,
      name: name,
      entity: entity,
      stationId: stationId,
      accountType: accountType,
      pinHash: pinHash,
      safetyNumber: safetyNumber,
      createdAt: DateTime.now(),
    );

    _failedAttempts = 0;
    _currentUser = record.toProfile();
    _lockState = isDuress ? AppLockState.duressDecoy : AppLockState.unlocked;
    notifyListeners();
    return true;
  }

  /// Unlock attempt handler: identifies user & role from local PIN hash
  bool authenticateWithPin(String pin) {
    if (!isProvisioned) return false;

    final candidateHash = _hashPin(pin);

    // 1. Check user-specific duress PINs
    for (final user in _users) {
      if (user.duressPinHash != null && user.duressPinHash == candidateHash) {
        _failedAttempts = 0;
        _currentUser = user.toProfile();
        _lockState = AppLockState.duressDecoy;
        notifyListeners();
        _dispatchSilentDuressAlert();
        return true;
      }
    }

    // 2. Check legacy global duress PIN
    if (_duressPinHash.isNotEmpty && candidateHash == _duressPinHash) {
      _failedAttempts = 0;
      _lockState = AppLockState.duressDecoy;
      notifyListeners();
      _dispatchSilentDuressAlert();
      return true;
    }

    // 3. Check registered user PINs (sets active user & RBAC role!)
    for (final user in _users) {
      if (user.pinHash == candidateHash) {
        _failedAttempts = 0;
        _currentUser = user.toProfile();
        _lockState = AppLockState.unlocked;
        notifyListeners();
        SelfHostedSyncService.instance.loginWithPin(pin: pin, deviceId: deviceId);
        return true;
      }
    }

    // 4. Legacy master PIN fallback
    if (_masterPinHash.isNotEmpty && candidateHash == _masterPinHash) {
      _failedAttempts = 0;
      _currentUser ??= UserProfile(
        id: 'usr_primary_admin',
        name: 'Chief Administrator',
        role: 'Admin User',
        accountType: UserAccountType.admin,
        entity: 'HQ Command',
        avatarInitials: 'CA',
        safetyNumber: generateSafetyNumber('usr_primary_admin', _deviceId),
        stationId: 'HQ-COMMAND',
        lastSeen: DateTime.now(),
      );
      _lockState = AppLockState.unlocked;
      notifyListeners();
      return true;
    }

    _failedAttempts++;
    notifyListeners();
    return false;
  }

  /// Verify Organization Admin PIN (matches current admin or any registered admin PIN)
  bool verifyAdminPin(String pin) {
    if (!isProvisioned) return false;
    final candidateHash = _hashPin(pin.trim());
    if (_adminPinHash.isNotEmpty && candidateHash == _adminPinHash) return true;
    return _users.any((u) => u.accountType == UserAccountType.admin && u.pinHash == candidateHash);
  }

  Future<void> _dispatchSilentDuressAlert() async {
    try {
      if (onDuressTriggered != null) {
        await onDuressTriggered!();
      } else {
        await FirebaseSyncService.instance.syncDuressAlert(
          deviceId: deviceId,
          timestamp: DateTime.now(),
        );
      }
    } catch (e) {
      debugPrint('[SecurityService] Silent duress alert error: $e');
    }
  }

  /// Real hardware biometric authentication via local_auth
  Future<bool> authenticateWithBiometrics() async {
    if (!_biometricEnabled || !isProvisioned) return false;
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      if (!canCheck && !isSupported) return false;

      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Authenticate to unlock ElectGuard encrypted workspace',
        biometricOnly: true,
      );

      if (didAuthenticate) {
        _failedAttempts = 0;
        if (_currentUser == null && _users.isNotEmpty) {
          _currentUser = _users.first.toProfile();
        }
        _lockState = AppLockState.unlocked;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('[SecurityService] Biometric auth error: $e');
    }
    return false;
  }

  void lockApp() {
    _lockState = AppLockState.locked;
    SelfHostedSyncService.instance.clearSession();
    notifyListeners();
  }

  void switchUserLock() {
    _currentUser = null;
    _lockState = AppLockState.locked;
    SelfHostedSyncService.instance.clearSession();
    notifyListeners();
  }

  void exitDecoyMode() {
    _lockState = AppLockState.locked;
    notifyListeners();
  }

  Future<void> toggleScreenSecurity(bool enabled) async {
    _screenSecurityEnabled = enabled;
    await _applyScreenSecurity(enabled);
    try {
      await _storage.write(key: _keyScreenSec, value: enabled.toString());
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _applyScreenSecurity(bool enabled) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod('setScreenSecurity', {'enabled': enabled});
    } catch (e) {
      debugPrint('[SecurityService] FLAG_SECURE channel note: $e');
    }
  }

  Future<void> toggleBiometrics(bool enabled) async {
    _biometricEnabled = enabled;
    try {
      await _storage.write(key: _keyBiometric, value: enabled.toString());
    } catch (_) {}
    notifyListeners();
  }

  void toggleStealthDecoy(bool enabled) {
    _stealthDecoyIcon = enabled;
    notifyListeners();
  }

  void setGlobalDisappearingTimer(int seconds) {
    _globalDisappearingTimerSeconds = seconds;
    notifyListeners();
  }

  Future<void> updatePins({
    required String master,
    required String duress,
    String? admin,
  }) async {
    _masterPinHash = _hashPin(master);
    _duressPinHash = _hashPin(duress);
    if (admin != null && admin.isNotEmpty) {
      _adminPinHash = _hashPin(admin);
    }
    _isProvisioned = true;
    try {
      await _storage.write(key: _keyMasterHash, value: _masterPinHash);
      await _storage.write(key: _keyDuressHash, value: _duressPinHash);
      if (admin != null && admin.isNotEmpty) {
        await _storage.write(key: _keyAdminHash, value: _adminPinHash);
      }
      await _storage.write(key: _keyProvisioned, value: 'true');
    } catch (e) {
      debugPrint('[SecurityService] Error updating PINs: $e');
    }
    notifyListeners();
  }

  String generateEvidenceHash({
    required String rawContent,
    required String stationId,
    required String agentId,
    required DateTime timestamp,
  }) {
    final payload = '$rawContent|$stationId|$agentId|${timestamp.toIso8601String()}';
    final bytes = utf8.encode(payload);
    final digest = sha256.convert(bytes);
    return digest.toString().substring(0, 32).toUpperCase();
  }

  String generateSafetyNumber(String userAId, String userBId) {
    final combined = '$userAId:$userBId:ELECT_GUARD_E2EE_V2';
    final hash = sha256.convert(utf8.encode(combined)).toString();
    final buffer = StringBuffer();
    for (int i = 0; i < 30; i += 5) {
      final chunk = (hash.codeUnitAt(i % hash.length) * 31415 % 90000 + 10000).toString();
      buffer.write('$chunk ');
    }
    return buffer.toString().trim();
  }

  Future<void> executePanicWipe() async {
    _isWiped = true;
    _isProvisioned = false;
    _masterPinHash = '';
    _duressPinHash = '';
    _adminPinHash = '';
    _e2eeMasterKey = '';
    _salt = '';
    _users.clear();
    _currentUser = null;
    _lockState = AppLockState.locked;
    SelfHostedSyncService.instance.clearSession();

    try {
      await _storage.deleteAll();
    } catch (e) {
      debugPrint('[SecurityService] SecureStorage wipe note: $e');
    }
    notifyListeners();
  }

  void resetWipeState() {
    _isWiped = false;
    notifyListeners();
  }
}
