import 'package:get/get.dart';

import '../../../../common/models/fs_doctor_model.dart';
import '../../../../core/services/cache/ttl_request_cache.dart';
import '../../../../core/services/offline/offline_cache_store.dart';
import '../../../../core/services/offline/offline_manager.dart';
import 'doctors_firestore_service.dart';

class DoctorsCacheService {
  static final DoctorsFirestoreService _service = DoctorsFirestoreService();
  static const String _cacheKey = 'catalog:doctors:all';
  static const String _diskKey = 'doctors_v1';
  static const Duration _memTtl = Duration(minutes: 5);
  static const Duration _diskTtl = Duration(hours: 6);

  /// Stale-while-offline + TTL-cached + in-flight deduplicated doctors fetch.
  /// Survives app restarts via [OfflineCacheStore].
  static Future<List<DoctorModel>> getDoctors({bool forceRefresh = false}) async {
    try {
      return await TtlRequestCache.instance.getOrFetch<List<DoctorModel>>(
        key: _cacheKey,
        ttl: _memTtl,
        forceRefresh: forceRefresh,
        fetcher: () async {
          final isOffline =
              Get.isRegistered<OfflineManager>() &&
              OfflineManager.instance.isOffline;

          // When offline, serve persisted disk snapshot immediately (0 network wait)
          if (isOffline) {
            final disk = await _readDisk();
            if (disk != null && disk.isNotEmpty) return disk;
          }

          try {
            final fresh = await _service.getAllDoctors().timeout(
              const Duration(seconds: 10),
            );
            if (fresh.isNotEmpty) {
              await OfflineCacheStore.instance.writeJson(
                key: _diskKey,
                value: fresh.map((d) => d.toCacheMap()).toList(),
                ttl: _diskTtl,
              );
              return fresh;
            }
          } catch (_) {
            // Network/Firestore error — fall back to disk snapshot
          }

          final fallback = await _readDisk();
          return fallback ?? [];
        },
      );
    } catch (_) {
      return await _readDisk() ?? [];
    }
  }

  static Future<List<DoctorModel>?> _readDisk() async {
    final snap = await OfflineCacheStore.instance.readJson<List<DoctorModel>>(
      key: _diskKey,
      allowExpired: true,
      decoder: (raw) {
        if (raw is! List) return <DoctorModel>[];
        return raw
            .whereType<Map>()
            .map((m) {
              final map = Map<String, dynamic>.from(m);
              return DoctorModel.fromMap(
                id: (map['id'] ?? '').toString(),
                map: map,
              );
            })
            .toList();
      },
    );
    return snap?.data;
  }

  static void clearCache() {
    TtlRequestCache.instance.invalidate(_cacheKey);
  }
}
