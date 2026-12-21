import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Envelope returned from [OfflineCacheStore] so callers can distinguish
/// fresh data from stale offline snapshots and display last-updated times.
class CachedSnapshot<T> {
  final T data;
  final DateTime cachedAt;
  final Duration ttl;

  const CachedSnapshot({
    required this.data,
    required this.cachedAt,
    required this.ttl,
  });

  bool get isExpired => DateTime.now().difference(cachedAt) > ttl;
  bool get isFresh => !isExpired;
  Duration get age => DateTime.now().difference(cachedAt);
}

/// Persistent local disk cache backed by [SharedPreferences].
///
/// - Separates public catalog caches (`o2_cache_pub_*`) from user-scoped
///   caches (`o2_cache_usr_<uid>_*`) to guarantee strict account isolation.
/// - Handles corrupted/incompatible payloads safely by evicting them.
/// - Supports stale-while-revalidate & offline fallback reads.
class OfflineCacheStore {
  OfflineCacheStore._();
  static final OfflineCacheStore instance = OfflineCacheStore._();

  static const String _pubPrefix = 'o2_cache_pub_';
  static const String _usrPrefix = 'o2_cache_usr_';

  String _resolveKey(String key, {String? uid}) {
    if (uid != null && uid.isNotEmpty) {
      return '$_usrPrefix${uid}_$key';
    }
    return '$_pubPrefix$key';
  }

  /// Writes JSON-encodable [value] with a timestamp and TTL.
  Future<void> writeJson({
    required String key,
    required Object value,
    required Duration ttl,
    String? uid,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final envelope = <String, dynamic>{
        'v': 1,
        'cachedAt': DateTime.now().millisecondsSinceEpoch,
        'ttlMs': ttl.inMilliseconds,
        'data': value,
      };
      await prefs.setString(_resolveKey(key, uid: uid), json.encode(envelope));
    } catch (e) {
      if (kDebugMode) debugPrint('[OfflineCacheStore] write error ($key): $e');
    }
  }

  /// Reads a cached payload.
  /// When [allowExpired] is true (e.g., when offline), expired data is still
  /// returned with `snapshot.isExpired == true` so UI can display stale data
  /// with a clear last-updated indicator instead of failing.
  Future<CachedSnapshot<T>?> readJson<T>({
    required String key,
    required T Function(dynamic raw) decoder,
    String? uid,
    bool allowExpired = true,
  }) async {
    final fullKey = _resolveKey(key, uid: uid);
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawStr = prefs.getString(fullKey);
      if (rawStr == null || rawStr.isEmpty) return null;

      final decoded = json.decode(rawStr);
      if (decoded is! Map<String, dynamic> || !decoded.containsKey('data')) {
        await prefs.remove(fullKey);
        return null;
      }

      final cachedAtMs = (decoded['cachedAt'] as num?)?.toInt();
      final ttlMs = (decoded['ttlMs'] as num?)?.toInt() ?? 0;
      if (cachedAtMs == null) {
        await prefs.remove(fullKey);
        return null;
      }

      final snapshot = CachedSnapshot<T>(
        data: decoder(decoded['data']),
        cachedAt: DateTime.fromMillisecondsSinceEpoch(cachedAtMs),
        ttl: Duration(milliseconds: ttlMs),
      );

      if (!allowExpired && snapshot.isExpired) {
        return null;
      }
      return snapshot;
    } catch (e) {
      // Corrupted or incompatible cache payload — evict safely
      if (kDebugMode) debugPrint('[OfflineCacheStore] evicting corrupt $key: $e');
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(fullKey);
      } catch (_) {}
      return null;
    }
  }

  /// Removes a single cache entry.
  Future<void> remove(String key, {String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_resolveKey(key, uid: uid));
    } catch (_) {}
  }

  /// Clears ALL user-scoped caches (called on logout or account switch).
  Future<void> clearAllUserCaches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs
          .getKeys()
          .where((k) => k.startsWith(_usrPrefix))
          .toList(growable: false);
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[OfflineCacheStore] clearAllUserCaches error: $e');
    }
  }

  /// Clears user-scoped caches for a specific [uid].
  Future<void> clearUserCache(String uid) async {
    if (uid.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefix = '$_usrPrefix${uid}_';
      final keys = prefs
          .getKeys()
          .where((k) => k.startsWith(prefix))
          .toList(growable: false);
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }
}
