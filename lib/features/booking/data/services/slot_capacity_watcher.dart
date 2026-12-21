import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Watches `slot_capacities` documents in real time for a given service/date
/// and emits the set of time slot strings that are currently full.
class SlotCapacityWatcher {
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _subs = [];
  final Map<String, bool> _fullByTime = {};

  /// Canonical segment sanitizer matching `functions/booking/reservationEngine.js`.
  static String sanitizeKeySegment(String val, {String fallback = 'default'}) {
    final cleaned = val
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  /// Canonical slot key matching `buildSlotKey` in `reservationEngine.js`.
  static String buildSlotKey({
    required String type,
    String branchId = 'main',
    required String resourceId,
    required String dateKey,
    required String timeSlot,
  }) {
    final b = sanitizeKeySegment(branchId, fallback: 'main');
    final r = sanitizeKeySegment(resourceId, fallback: 'unknown');
    final d = sanitizeKeySegment(dateKey, fallback: 'nodate');
    final t = sanitizeKeySegment(timeSlot, fallback: 'day');
    if (type == 'clinical') {
      return 'clinical__${b}__${r}__$d';
    }
    return '${sanitizeKeySegment(type, fallback: 'booking')}__${b}__${r}__${d}__$t';
  }

  /// Starts watching [slots] for [type]/[resourceId] on [dateKey].
  /// Calls [onChanged] with the updated set of full time slot strings.
  void watch({
    required String type,
    required String resourceId,
    required String dateKey,
    required List<String> slots,
    required int fallbackMaxCapacity,
    required void Function(Set<String> fullTimes) onChanged,
  }) {
    dispose();
    if (slots.isEmpty || resourceId.trim().isEmpty) {
      onChanged(const {});
      return;
    }

    final timeByDocId = <String, String>{};
    for (final slot in slots) {
      final key = buildSlotKey(
        type: type,
        resourceId: resourceId,
        dateKey: dateKey,
        timeSlot: slot,
      );
      timeByDocId[key] = slot;
    }

    final allIds = timeByDocId.keys.toList();
    // Firestore `whereIn` supports up to 30 items; chunk by 10 for broad compatibility.
    const chunkSize = 10;
    for (var i = 0; i < allIds.length; i += chunkSize) {
      final chunk = allIds.sublist(
        i,
        (i + chunkSize > allIds.length) ? allIds.length : i + chunkSize,
      );

      final sub = FirebaseFirestore.instance
          .collection('slot_capacities')
          .where(FieldPath.documentId, whereIn: chunk)
          .snapshots()
          .listen(
        (snapshot) {
          // Reset states for docs in this chunk first, then apply active docs.
          for (final id in chunk) {
            final t = timeByDocId[id];
            if (t != null) _fullByTime[t] = false;
          }
          for (final doc in snapshot.docs) {
            final t = timeByDocId[doc.id];
            if (t == null) continue;
            final data = doc.data();
            final booked = (data['bookedCount'] as num?)?.toInt() ?? 0;
            final maxCap = ((data['overrideMaxCapacity'] ??
                    data['maxCapacity'] ??
                    fallbackMaxCapacity) as num?)
                ?.toInt() ??
                fallbackMaxCapacity;
            final effectiveMax = maxCap < 1 ? 1 : maxCap;
            _fullByTime[t] = booked >= effectiveMax;
          }
          final fullSet = _fullByTime.entries
              .where((e) => e.value)
              .map((e) => e.key)
              .toSet();
          onChanged(fullSet);
        },
        onError: (Object e) {
          if (kDebugMode) {
            debugPrint('[SlotCapacityWatcher] stream error: $e');
          }
        },
      );

      _subs.add(sub);
    }
  }

  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _subs.clear();
    _fullByTime.clear();
  }
}
