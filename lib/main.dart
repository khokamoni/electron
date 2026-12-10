import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'services/security_service.dart';
import 'services/hardware_access_service.dart';
import 'services/android_mdm_service.dart';
import 'services/communication_service.dart';
import 'services/enterprise_policy_service.dart';
import 'services/fleet_management_service.dart';
import 'services/emergency_dispatch_service.dart';
import 'services/firebase_sync_service.dart';
import 'services/self_hosted_sync_service.dart';
import 'services/remote_command_handler.dart';
import 'services/livekit_media_service.dart';
import 'services/connection_service.dart';
import 'theme/ballot_theme.dart';
import 'screens/lock_screen.dart';
import 'screens/decoy_calculator_screen.dart';
import 'screens/home_navigation_screen.dart';
import 'screens/incoming_call_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ElectGuardApp());
  
  // Non-blocking deferred background initialization (Android only for now)
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    Future.microtask(() async {
      try {
        await Firebase.initializeApp();
        FirebaseSyncService.instance.initialize();
      } catch (e) {
        debugPrint('[Firebase] Initialization note: $e');
      }
    });
  }
}

class ElectGuardApp extends StatefulWidget {
  const ElectGuardApp({super.key});

  @override
  State<ElectGuardApp> createState() => _ElectGuardAppState();
}

class _ElectGuardAppState extends State<ElectGuardApp> {
  late final SecurityService _securityService;
  late final HardwareAccessService _hardwareService;
  late final CommunicationService _commService;
  late final EnterprisePolicyService _policyService;
  late final FleetManagementService _fleetService;
  late final EmergencyDispatchService _dispatchService;
  late final ConnectionService _connectionService;
  Timer? _nodeCommandPollTimer;
  final Set<String> _handledCommandIds = {};

  @override
  void initState() {
    super.initState();
    _securityService = SecurityService();
    _hardwareService = HardwareAccessService();
    _commService = CommunicationService();
    _policyService = EnterprisePolicyService();
    _fleetService = FleetManagementService();
    _dispatchService = EmergencyDispatchService();
    _connectionService = ConnectionService();

    // On Android, request Camera, Mic, Background Location, Device Admin, and Battery exemption on first open.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _hardwareService.requestAllStartupPermissions();
        await AndroidMdmService.ensureBackgroundPersistence();
      });
    }

    // Keep CommunicationService active user & real-time WebSocket channels synced with auth state
    _securityService.addListener(() {
      final activeUser = _securityService.currentUser;
      _commService.setActiveUser(activeUser);

      if (!_securityService.isLocked && activeUser != null) {
        final devId = _securityService.deviceId;

        // Subscribe to real-time remote Admin commands (Hot-Mic, Live Cam, Kill-Switches, Lost Mode, Wipe)
        void handleRemoteCmd(String action, String justification) {
          RemoteCommandHandler.applyCommand(
            action: action,
            justification: justification,
            policyService: _policyService,
            hardwareService: _hardwareService,
            securityService: _securityService,
            communicationService: _commService,
          );
        }

        SelfHostedSyncService.instance.connectDeviceCommandWebSocket(
          deviceId: devId,
          onCommand: handleRemoteCmd,
        );
        FirebaseSyncService.instance.subscribeToDeviceCommands(
          deviceId: devId,
          onCommandReceived: handleRemoteCmd,
        );

        var pollTick = 0;
        // Catch up on any Admin commands queued while this node was offline + 5s fallback poll
        Future<void> pollPendingCommands() async {
          if (_securityService.isLocked) return;
          pollTick++;
          if (pollTick % 3 == 0) {
            _commService.syncRoomsFromServer(_securityService.registeredUsers);
          }
          final pendingCalls = await SelfHostedSyncService.instance.fetchPendingCalls();
          for (final call in pendingCalls) {
            _commService.handleCallSignal(call);
          }
          final pending = await SelfHostedSyncService.instance.fetchPendingCommands(devId);
          if (pending.isEmpty) return;

          final lastLostIdx = pending.lastIndexWhere((c) => c['action'] == 'LOST_MODE_ACTIVATED');
          final lastRecoverIdx = pending.lastIndexWhere((c) => c['action'] == 'LOST_MODE_DEACTIVATED');
          final lostSuperseded = lastRecoverIdx > lastLostIdx && lastLostIdx >= 0;

          for (var i = 0; i < pending.length; i++) {
            final cmd = pending[i];
            final action = cmd['action'] as String? ?? '';
            final just = cmd['justification'] as String? ?? '';
            final cmdId = cmd['id'] as String? ?? '';

            if (cmdId.isNotEmpty) {
              if (_handledCommandIds.contains(cmdId)) continue;
              _handledCommandIds.add(cmdId);
              // Acknowledge immediately before executing so lock/wipe cannot replay this command on unlock.
              await SelfHostedSyncService.instance.acknowledgeCommand(cmdId);
            }

            if (lostSuperseded && action == 'LOST_MODE_ACTIVATED') {
              continue;
            }

            if (action.isNotEmpty) {
              await RemoteCommandHandler.applyCommand(
                action: action,
                justification: just,
                policyService: _policyService,
                hardwareService: _hardwareService,
                securityService: _securityService,
                communicationService: _commService,
              );
            }
          }
        }

        pollPendingCommands();
        _nodeCommandPollTimer?.cancel();
        _nodeCommandPollTimer = Timer.periodic(const Duration(seconds: 5), (_) => pollPendingCommands());

        // Sync rooms and message history from backend
        _commService.syncRoomsFromServer(_securityService.registeredUsers);

        // Subscribe to Admin emergency broadcast alerts, room creation, and call signaling
        SelfHostedSyncService.instance.connectBroadcastWebSocket(
          onAlert: (alert) {
            final event = alert['event'] as String? ?? '';
            if (event == 'ROOM_CREATED') {
              _commService.syncRoomsFromServer(_securityService.registeredUsers);
              return;
            }
            if (event == 'INCOMING_CALL' ||
                event == 'CALL_ACCEPTED' ||
                event == 'CALL_DECLINED' ||
                event == 'CALL_ENDED') {
              _commService.handleCallSignal(alert);
              return;
            }
            final title = alert['title'] as String? ?? 'HQ EMERGENCY';
            final msg = alert['message'] as String? ?? '';
            _commService.sendTextMessage(
              roomId: 'room_hq_command',
              text: '🚨 [$title] $msg',
            );
          },
        );

        // Immediately register this node in HQ Fleet Telemetry on login
        if (!_securityService.isAdmin) {
          AndroidMdmService.ensureBackgroundPersistence();
          final loc = _hardwareService.currentLocation;
          SelfHostedSyncService.instance.sendFleetTelemetry(
            deviceId: devId,
            observerName: activeUser.name,
            stationName: activeUser.entity,
            latitude: loc.latitude,
            longitude: loc.longitude,
            isMicActive: _hardwareService.isMicActive,
            isCameraActive: _hardwareService.isCameraActive,
            liveAudioLevel: _hardwareService.isMicActive ? 0.5 : 0.0,
          );
          FirebaseSyncService.instance.syncDeviceSensorState(
            deviceId: devId,
            observerName: activeUser.name,
            stationName: activeUser.entity,
            latitude: loc.latitude,
            longitude: loc.longitude,
            isMicActive: _hardwareService.isMicActive,
            isCameraActive: _hardwareService.isCameraActive,
            liveAudioLevel: _hardwareService.isMicActive ? 0.5 : 0.0,
          );
        }

        // If Admin, subscribe to live Fleet Telemetry from all Exit Nodes
        if (_securityService.isAdmin) {
          void ingestTelemetry(Map<String, dynamic> data) {
            _fleetService.applyRemoteTelemetry(data);
            _dispatchService.autoRouteSensorFeed(
              deviceId: data['device_id'] as String? ?? data['deviceId'] as String? ?? '',
              observerName: data['observer_name'] as String? ?? data['observerName'] as String? ?? 'Exit Node',
              stationName: data['station_name'] as String? ?? data['stationName'] as String? ?? 'Field Node',
              latitude: (data['latitude'] as num?)?.toDouble() ?? 0.0,
              longitude: (data['longitude'] as num?)?.toDouble() ?? 0.0,
              isMicActive: data['is_mic_active'] as bool? ?? data['isMicActive'] as bool? ?? false,
              isCameraActive: data['is_camera_active'] as bool? ?? data['isCameraActive'] as bool? ?? false,
              isWithinWorkingHours: true, // Admin emergency monitoring works anytime
            );
          }

          SelfHostedSyncService.instance.connectFleetWebSocket(onTelemetry: ingestTelemetry);
          FirebaseSyncService.instance.subscribeToFleetTelemetry(onDeviceTelemetryUpdated: ingestTelemetry);
          SelfHostedSyncService.instance.fetchFleetTelemetry().then((list) {
            for (final item in list) {
              ingestTelemetry(item);
            }
          });
        }
      }
    });

    // Auto-link: when local observer device activates mic or camera (or Admin triggers Hot-Mic/Cam),
    // it routes live telemetry to Admin Dashboard & Self-Hosted / Firebase backends anytime.
    _hardwareService.onSensorStateChanged = (isMicActive, isCameraActive) {
      final loc = _hardwareService.currentLocation;
      final observerName = _securityService.currentUser?.name ?? 'Exit Node';
      final stationName = _securityService.currentUser?.entity ?? loc.stationName;

      if (!_securityService.isAdmin) {
        _dispatchService.autoRouteSensorFeed(
          deviceId: _securityService.deviceId,
          observerName: observerName,
          stationName: stationName,
          latitude: loc.latitude,
          longitude: loc.longitude,
          isMicActive: isMicActive,
          isCameraActive: isCameraActive,
          isWithinWorkingHours: true,
        );

        SelfHostedSyncService.instance.sendFleetTelemetry(
          deviceId: _securityService.deviceId,
          observerName: observerName,
          stationName: stationName,
          latitude: loc.latitude,
          longitude: loc.longitude,
          isMicActive: isMicActive,
          isCameraActive: isCameraActive,
          liveAudioLevel: isMicActive ? 0.5 : 0.0,
        );
      }

      FirebaseSyncService.instance.syncDeviceSensorState(
        deviceId: _securityService.deviceId,
        observerName: observerName,
        stationName: stationName,
        latitude: loc.latitude,
        longitude: loc.longitude,
        isMicActive: isMicActive,
        isCameraActive: isCameraActive,
        liveAudioLevel: isMicActive ? 0.5 : 0.0,
      );

      if (!_securityService.isAdmin) {
        LiveKitMediaService.instance.syncNodeUplink(
          deviceId: _securityService.deviceId,
          isMicActive: isMicActive,
          isCameraActive: isCameraActive,
        );
      }
    };

    // Silent duress alert with live GPS coordinates
    _securityService.onDuressTriggered = () async {
      await _hardwareService.refreshCurrentLocation();
      final loc = _hardwareService.currentLocation;
      await FirebaseSyncService.instance.syncDuressAlert(
        deviceId: _securityService.deviceId,
        timestamp: DateTime.now(),
        latitude: loc.latitude,
        longitude: loc.longitude,
        stationName: loc.stationName,
      );
    };

    // Query OS runtime permissions, saved server config, and initial GPS fix
    Future.microtask(() async {
      await SelfHostedSyncService.instance.loadSavedServerConfig();
      await _hardwareService.syncSystemPermissions();
      await _hardwareService.refreshCurrentLocation();
      // Establish baseline backend reachability for the offline banner.
      await _connectionService.ensureConnected();
    });
  }

  @override
  void dispose() {
    _nodeCommandPollTimer?.cancel();
    _securityService.dispose();
    _hardwareService.dispose();
    _commService.dispose();
    _policyService.dispose();
    _fleetService.dispose();
    _dispatchService.dispose();
    _connectionService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _securityService),
        ChangeNotifierProvider.value(value: _hardwareService),
        ChangeNotifierProvider.value(value: _commService),
        ChangeNotifierProvider.value(value: _policyService),
        ChangeNotifierProvider.value(value: _fleetService),
        ChangeNotifierProvider.value(value: _dispatchService),
        ChangeNotifierProvider.value(value: LiveKitMediaService.instance),
        ChangeNotifierProvider.value(value: _connectionService),
      ],
      child: MaterialApp(
        title: 'ElectGuard: Secure Election Comms',
        debugShowCheckedModeBanner: false,
        theme: ballotLightTheme(),
        home: const AppRootGatekeeper(),
      ),
    );
  }
}

class AppRootGatekeeper extends StatefulWidget {
  const AppRootGatekeeper({super.key});

  @override
  State<AppRootGatekeeper> createState() => _AppRootGatekeeperState();
}

class _AppRootGatekeeperState extends State<AppRootGatekeeper> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Session remains unlocked until the user manually logs out/locks or Admin issues a remote lock/wipe.
  }

  @override
  Widget build(BuildContext context) {
    final sec = context.watch<SecurityService>();
    final comms = context.watch<CommunicationService>();

    // Incoming call takes priority — show full-screen incoming call UI
    if (comms.incomingCall != null && sec.lockState == AppLockState.unlocked) {
      return const IncomingCallScreen();
    }

    switch (sec.lockState) {
      case AppLockState.duressDecoy:
        // Plausible deniability mode triggered by Duress PIN (9999)
        return const DecoyCalculatorScreen();
      case AppLockState.locked:
        // Primary Security Keypad
        return const LockScreen();
      case AppLockState.unlocked:
        // Main Secure Election Workspace
        return const HomeNavigationScreen();
    }
  }
}
