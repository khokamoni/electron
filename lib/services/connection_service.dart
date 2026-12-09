import 'dart:async';

import 'package:flutter/foundation.dart';

import 'self_hosted_sync_service.dart';

/// Monitors reachability of the configured Self-Hosted FastAPI backend.
///
/// Services consult `isOnline` before sending and surfaces an offline banner
/// in the UI so field operators are never left wondering whether a message
/// was transmitted or silently dropped.
class ConnectionService extends ChangeNotifier {
  ConnectionService() {
    _scheduleHeartbeat();
  }

  bool _isOnline = true;
  bool get isOnline => _isOnline;

  DateTime? _lastChecked;
  DateTime? get lastChecked => _lastChecked;

  Timer? _heartbeatTimer;
  static const Duration _heartbeatInterval = Duration(seconds: 30);

  /// One-off reachability check against the backend `/health` endpoint.
  Future<bool> testConnection({String? candidateUrl}) async {
    final ok = await SelfHostedSyncService.instance.testConnection(candidateUrl);
    _setOnline(ok);
    return ok;
  }

  /// Ensures the backend is reachable, performing a fresh check if the last
  /// result is stale. Returns true when online.
  Future<bool> ensureConnected() async {
    final stale = _lastChecked == null ||
        DateTime.now().difference(_lastChecked!) > const Duration(minutes: 2);
    if (stale) {
      await testConnection();
    }
    return isOnline;
  }

  void _setOnline(bool online) {
    if (_isOnline == online) return;
    _isOnline = online;
    _lastChecked = DateTime.now();
    notifyListeners();
  }

  /// Call from UI on failed network operations to mark the backend offline.
  void markOffline(Object? error) {
    _setOnline(false);
    debugPrint('[ConnectionService] Backend marked offline: $error');
  }

  /// Call from UI after a successful network operation to mark the backend online.
  void markOnline() {
    _setOnline(true);
  }

  void _scheduleHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) async {
      if (kIsWeb) return; // browser tab visibility handles reachability well enough
      try {
        await testConnection();
      } catch (_) {
        markOffline(null);
      }
    });
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    super.dispose();
  }
}
