import 'package:flutter_test/flutter_test.dart';
import 'package:o2_clinic/core/services/offline/offline_cache_store.dart';
import 'package:o2_clinic/core/services/offline/offline_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('OfflineCacheStore — Persistence, TTL, Corruption & Isolation', () {
    test('persists and restores public catalog data across reads', () async {
      await OfflineCacheStore.instance.writeJson(
        key: 'doctors_test',
        value: [
          {'id': 'd1', 'name': 'Dr. A'},
          {'id': 'd2', 'name': 'Dr. B'},
        ],
        ttl: const Duration(minutes: 10),
      );

      final snap = await OfflineCacheStore.instance.readJson<List<dynamic>>(
        key: 'doctors_test',
        decoder: (raw) => raw as List<dynamic>,
      );

      expect(snap, isNotNull);
      expect(snap!.isFresh, isTrue);
      expect(snap.data.length, 2);
    });

    test('returns expired snapshot when allowExpired=true (offline fallback)', () async {
      await OfflineCacheStore.instance.writeJson(
        key: 'stale_catalog',
        value: {'count': 42},
        ttl: const Duration(milliseconds: 20),
      );

      await Future<void>.delayed(const Duration(milliseconds: 40));

      final strict = await OfflineCacheStore.instance.readJson<Map<String, dynamic>>(
        key: 'stale_catalog',
        allowExpired: false,
        decoder: (raw) => Map<String, dynamic>.from(raw as Map),
      );
      expect(strict, isNull);

      final offline = await OfflineCacheStore.instance.readJson<Map<String, dynamic>>(
        key: 'stale_catalog',
        allowExpired: true,
        decoder: (raw) => Map<String, dynamic>.from(raw as Map),
      );
      expect(offline, isNotNull);
      expect(offline!.isExpired, isTrue);
      expect(offline.data['count'], 42);
    });

    test('safely evicts corrupted cache JSON without throwing', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('o2_cache_pub_corrupt_key', '{not-valid-json');

      final snap = await OfflineCacheStore.instance.readJson<String>(
        key: 'corrupt_key',
        decoder: (raw) => raw.toString(),
      );

      expect(snap, isNull);
      expect(prefs.getString('o2_cache_pub_corrupt_key'), isNull);
    });

    test('isolates user-scoped caches and clears them on logout without touching public cache', () async {
      await OfflineCacheStore.instance.writeJson(
        key: 'catalog',
        value: 'public_data',
        ttl: const Duration(hours: 1),
      );
      await OfflineCacheStore.instance.writeJson(
        key: 'profile',
        uid: 'user_A',
        value: {'name': 'Alice'},
        ttl: const Duration(hours: 1),
      );
      await OfflineCacheStore.instance.writeJson(
        key: 'profile',
        uid: 'user_B',
        value: {'name': 'Bob'},
        ttl: const Duration(hours: 1),
      );

      final userB = await OfflineCacheStore.instance.readJson<Map<String, dynamic>>(
        key: 'profile',
        uid: 'user_B',
        decoder: (raw) => Map<String, dynamic>.from(raw as Map),
      );
      expect(userB?.data['name'], 'Bob');

      // Logout clears all user-scoped caches while keeping public catalog intact
      await OfflineCacheStore.instance.clearAllUserCaches();

      final userAAfter = await OfflineCacheStore.instance.readJson<Map<String, dynamic>>(
        key: 'profile',
        uid: 'user_A',
        decoder: (raw) => Map<String, dynamic>.from(raw as Map),
      );
      final pubAfter = await OfflineCacheStore.instance.readJson<String>(
        key: 'catalog',
        decoder: (raw) => raw.toString(),
      );

      expect(userAAfter, isNull);
      expect(pubAfter?.data, 'public_data');
    });
  });

  group('OfflineManager — State Transitions', () {
    test('distinguishes serverUnavailable from offline and recovers on success', () async {
      final manager = OfflineManager();
      expect(manager.state.value, NetworkState.online);

      await manager.reportBackendFailure(isServerError: true);
      expect(manager.state.value, NetworkState.serverUnavailable);
      expect(manager.isOffline, isFalse);

      int recoveryRuns = 0;
      manager.registerRecoveryCallback('test', () async {
        recoveryRuns += 1;
      });

      manager.reportBackendSuccess();
      expect(manager.state.value, NetworkState.online);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(recoveryRuns, 1);

      manager.onClose();
    });
  });
}
