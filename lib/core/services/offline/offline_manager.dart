import 'dart:async';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../cache/ttl_request_cache.dart';
import 'offline_cache_store.dart';

/// Distinct connectivity states so the app never conflates a backend outage
/// or slow timeout with a total lack of internet connectivity.
enum NetworkState {
  online,
  offline,
  reconnecting,
  serverUnavailable,
  limitedConnectivity,
}

typedef RecoveryCallback = Future<void> Function();

/// Centralized, cost-safe Offline Management System.
///
/// - Verifies actual internet reachability (handles Wi-Fi without internet).
/// - Distinguishes online / offline / reconnecting / serverUnavailable / limitedConnectivity.
/// - Zero background polling while online; uses bounded exponential backoff ONLY
///   while offline to detect connectivity restoration automatically.
/// - Deduplicates recovery callbacks with a cooldown so flaky networks never
///   trigger refresh storms or redundant Firebase reads.
/// - Isolates and clears user-scoped caches on logout or account switch.
class OfflineManager extends GetxController with WidgetsBindingObserver {
  static OfflineManager get instance => Get.find<OfflineManager>();

  final Rx<NetworkState> state = NetworkState.online.obs;
  final Rxn<DateTime> lastOnlineAt = Rxn<DateTime>(DateTime.now());
  final RxBool isChecking = false.obs;

  bool get isOnline => state.value == NetworkState.online;
  bool get isOffline => state.value == NetworkState.offline;
  bool get hasUsableInternet =>
      state.value == NetworkState.online ||
      state.value == NetworkState.limitedConnectivity;

  final Map<String, RecoveryCallback> _recoveryCallbacks = {};
  StreamSubscription<User?>? _authSub;
  String? _trackedUid;
  Timer? _backoffTimer;
  int _backoffStep = 0;
  DateTime? _lastRecoveryRunAt;
  Future<bool>? _inFlightCheck;

  static const List<int> _backoffSeconds = [8, 16, 30, 60];
  static const Duration _recoveryCooldown = Duration(seconds: 8);

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _watchAuthForCacheIsolation();
    // Non-blocking initial check after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      checkConnectivity(triggerRecovery: false);
    });
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _backoffTimer?.cancel();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState == AppLifecycleState.resumed) {
      checkConnectivity(triggerRecovery: true);
    }
  }

  void _watchAuthForCacheIsolation() {
    try {
      _trackedUid = FirebaseAuth.instance.currentUser?.uid;
      _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
        final nextUid = user?.uid;
        if (_trackedUid != null && _trackedUid != nextUid) {
          // Account logged out or switched — isolate and purge user-specific caches
          OfflineCacheStore.instance.clearAllUserCaches();
          TtlRequestCache.instance.invalidatePrefix('user:');
        }
        _trackedUid = nextUid;
      });
    } catch (_) {
      // Safe fallback in unit tests without Firebase initialized
    }
  }

  /// Registers a controlled recovery hook invoked once when connectivity returns.
  void registerRecoveryCallback(String key, RecoveryCallback callback) {
    _recoveryCallbacks[key] = callback;
  }

  void unregisterRecoveryCallback(String key) {
    _recoveryCallbacks.remove(key);
  }

  /// Deduplicated actual-internet reachability check.
  Future<bool> checkConnectivity({bool triggerRecovery = true}) {
    if (_inFlightCheck != null) return _inFlightCheck!;
    final future = _performCheck(triggerRecovery: triggerRecovery);
    _inFlightCheck = future;
    future.whenComplete(() {
      if (identical(_inFlightCheck, future)) {
        _inFlightCheck = null;
      }
    });
    return future;
  }

  Future<bool> _performCheck({required bool triggerRecovery}) async {
    final previous = state.value;
    if (previous != NetworkState.online) {
      state.value = NetworkState.reconnecting;
    }
    isChecking.value = true;

    try {
      final reachable = await _probeInternetReachability();
      if (reachable) {
        _backoffTimer?.cancel();
        _backoffStep = 0;
        state.value = NetworkState.online;
        lastOnlineAt.value = DateTime.now();

        if (triggerRecovery && previous != NetworkState.online) {
          unawaited(_runRecoveryCallbacks());
        }
        return true;
      } else {
        state.value = NetworkState.offline;
        _scheduleOfflineProbe();
        return false;
      }
    } finally {
      isChecking.value = false;
    }
  }

  Future<bool> _probeInternetReachability() async {
    // Primary probe: actual HTTP HEAD to Google's lightweight 204 endpoint.
    // Works reliably on Android, iOS, and Web — even on networks/ISPs where
    // raw DNS lookups for dns.google/cloudflare.com are blocked or slow.
    try {
      final resp = await http
          .head(Uri.parse('https://clients3.google.com/generate_204'))
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode >= 200 && resp.statusCode < 500) {
        return true;
      }
    } catch (_) {
      // Fall through to secondary probe
    }

    if (kIsWeb) return false;

    // Secondary probe on mobile: lookup Google / Firebase host directly
    for (final host in const ['google.com', 'firestore.googleapis.com']) {
      try {
        final result = await InternetAddress.lookup(
          host,
        ).timeout(const Duration(seconds: 4));
        if (result.isNotEmpty && result.first.rawAddress.isNotEmpty) {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  void _scheduleOfflineProbe() {
    _backoffTimer?.cancel();
    final idx = _backoffStep.clamp(0, _backoffSeconds.length - 1);
    final delaySec = _backoffSeconds[idx];
    if (_backoffStep < _backoffSeconds.length - 1) {
      _backoffStep += 1;
    }
    _backoffTimer = Timer(Duration(seconds: delaySec), () {
      if (state.value != NetworkState.online) {
        checkConnectivity(triggerRecovery: true);
      }
    });
  }

  Future<void> _runRecoveryCallbacks() async {
    final now = DateTime.now();
    if (_lastRecoveryRunAt != null &&
        now.difference(_lastRecoveryRunAt!) < _recoveryCooldown) {
      return;
    }
    _lastRecoveryRunAt = now;

    final callbacks = List<RecoveryCallback>.from(_recoveryCallbacks.values);
    for (final cb in callbacks) {
      try {
        await cb();
      } catch (e) {
        if (kDebugMode) debugPrint('[OfflineManager] recovery error: $e');
      }
    }
  }

  /// Passive signal from network clients when a backend call succeeds.
  void reportBackendSuccess() {
    final wasDown = state.value != NetworkState.online;
    _backoffTimer?.cancel();
    _backoffStep = 0;
    state.value = NetworkState.online;
    lastOnlineAt.value = DateTime.now();
    if (wasDown) {
      unawaited(_runRecoveryCallbacks());
    }
  }

  /// Passive signal from network clients when a backend call fails,
  /// distinguishing true offline from timeout/limited connectivity or server outage.
  Future<void> reportBackendFailure({
    bool isTimeout = false,
    bool isServerError = false,
  }) async {
    if (isServerError) {
      state.value = NetworkState.serverUnavailable;
      _scheduleOfflineProbe();
      return;
    }
    if (isTimeout) {
      final hasNet = await _probeInternetReachability();
      state.value =
          hasNet ? NetworkState.limitedConnectivity : NetworkState.offline;
      _scheduleOfflineProbe();
      return;
    }
    final hasNet = await _probeInternetReachability();
    state.value =
        hasNet ? NetworkState.serverUnavailable : NetworkState.offline;
    _scheduleOfflineProbe();
  }
}
