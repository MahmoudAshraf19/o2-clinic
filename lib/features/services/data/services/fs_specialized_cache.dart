import 'package:get/get.dart';

import '../../../../core/services/cache/ttl_request_cache.dart';
import '../../../../core/services/offline/offline_cache_store.dart';
import '../../../../core/services/offline/offline_manager.dart';
import '../models/fs_specialized_service_model.dart';
import 'fs_specialized_firestore_service.dart';

class SpecializedCache {
  static final SpecializedFirestoreService _service =
      SpecializedFirestoreService.instance;
  static const String _cacheKey = 'catalog:specialized:all';
  static const String _diskKey = 'specialized_v1';
  static const Duration _memTtl = Duration(minutes: 10);
  static const Duration _diskTtl = Duration(hours: 12);

  /// Persistent offline-capable specialties catalog with in-flight deduplication.
  static Future<List<SpecializedServiceModel>> getData({
    bool forceRefresh = false,
  }) async {
    try {
      return await TtlRequestCache.instance
          .getOrFetch<List<SpecializedServiceModel>>(
            key: _cacheKey,
            ttl: _memTtl,
            forceRefresh: forceRefresh,
            fetcher: () async {
              final isOffline =
                  Get.isRegistered<OfflineManager>() &&
                  OfflineManager.instance.isOffline;

              if (isOffline) {
                final disk = await _readDisk();
                if (disk != null && disk.isNotEmpty) return disk;
              }

              try {
                final fresh = await _service.getAllSpecialized().timeout(
                  const Duration(seconds: 10),
                );
                if (fresh.isNotEmpty) {
                  await OfflineCacheStore.instance.writeJson(
                    key: _diskKey,
                    value: fresh.map((s) => s.toCacheMap()).toList(),
                    ttl: _diskTtl,
                  );
                  return fresh;
                }
              } catch (_) {
                // Fall back to disk cache on timeout/offline
              }

              return await _readDisk() ?? [];
            },
          );
    } catch (_) {
      return await _readDisk() ?? [];
    }
  }

  static Future<List<SpecializedServiceModel>?> _readDisk() async {
    final snap = await OfflineCacheStore.instance
        .readJson<List<SpecializedServiceModel>>(
          key: _diskKey,
          allowExpired: true,
          decoder: (raw) {
            if (raw is! List) return <SpecializedServiceModel>[];
            return raw
                .whereType<Map>()
                .map(
                  (m) => SpecializedServiceModel.fromMap(
                    map: Map<String, dynamic>.from(m),
                  ),
                )
                .toList();
          },
        );
    return snap?.data;
  }

  static void clear() {
    TtlRequestCache.instance.invalidate(_cacheKey);
  }
}
