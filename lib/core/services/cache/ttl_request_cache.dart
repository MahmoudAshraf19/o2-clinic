/// Lightweight in-memory TTL cache with in-flight request deduplication.
///
/// Prevents cache stampedes when multiple widgets or controllers request
/// the same reference data (Doctors, Specialties, Services, Config) at once,
/// and tracks local hit/miss telemetry with zero backend cost.
class TtlRequestCache {
  TtlRequestCache._();
  static final TtlRequestCache instance = TtlRequestCache._();

  final Map<String, _CacheEntry<dynamic>> _entries = {};
  final Map<String, Future<dynamic>> _inFlight = {};

  int cacheHits = 0;
  int cacheMisses = 0;
  int deduplicatedInFlight = 0;

  Future<T> getOrFetch<T>({
    required String key,
    required Duration ttl,
    required Future<T> Function() fetcher,
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();

    if (!forceRefresh) {
      final existing = _entries[key];
      if (existing != null && existing.expiresAt.isAfter(now)) {
        cacheHits += 1;
        return existing.value as T;
      }

      final pending = _inFlight[key];
      if (pending != null) {
        deduplicatedInFlight += 1;
        return await pending as T;
      }
    }

    cacheMisses += 1;
    final future = fetcher();
    _inFlight[key] = future;

    try {
      final result = await future;
      _entries[key] = _CacheEntry<T>(
        value: result,
        expiresAt: DateTime.now().add(ttl),
      );
      return result;
    } finally {
      if (identical(_inFlight[key], future)) {
        _inFlight.remove(key);
      }
    }
  }

  void invalidate(String key) {
    _entries.remove(key);
  }

  void invalidatePrefix(String prefix) {
    _entries.removeWhere((k, _) => k.startsWith(prefix));
  }

  void clearAll() {
    _entries.clear();
    _inFlight.clear();
  }
}

class _CacheEntry<T> {
  final T value;
  final DateTime expiresAt;

  const _CacheEntry({required this.value, required this.expiresAt});
}
