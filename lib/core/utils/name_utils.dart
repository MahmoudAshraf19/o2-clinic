/// Centralized user name helpers supporting `first_name` and `last_name`
/// with full backward compatibility for legacy single `name` records.
class NameUtils {
  NameUtils._();

  /// Trims leading/trailing whitespace and collapses multiple internal spaces.
  static String normalize(String? value) {
    if (value == null) return '';
    return value.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Combines `firstName` and `lastName` cleanly without extra spaces or nulls.
  /// Falls back to [fallbackFullName] when both parts are empty.
  static String combine(
    String? firstName,
    String? lastName, {
    String? fallbackFullName,
  }) {
    final first = normalize(firstName);
    final last = normalize(lastName);
    if (first.isNotEmpty && last.isNotEmpty) return '$first $last';
    if (first.isNotEmpty) return first;
    if (last.isNotEmpty) return last;
    return normalize(fallbackFullName);
  }

  /// Safely splits a legacy full name or OAuth displayName into first & last.
  /// Preserves multi-word surnames in `lastName` and never drops data.
  static ({String firstName, String lastName}) splitFullName(String? fullName) {
    final cleaned = normalize(fullName);
    if (cleaned.isEmpty) return (firstName: '', lastName: '');
    final idx = cleaned.indexOf(' ');
    if (idx == -1) return (firstName: cleaned, lastName: '');
    return (
      firstName: cleaned.substring(0, idx).trim(),
      lastName: cleaned.substring(idx + 1).trim(),
    );
  }

  /// Extracts the combined display name from a Firestore user map safely.
  static String fromUserMap(
    Map<String, dynamic>? data, {
    String fallback = '',
  }) {
    if (data == null) return fallback;
    final combined = combine(
      data['first_name']?.toString(),
      data['last_name']?.toString(),
      fallbackFullName: data['name']?.toString(),
    );
    return combined.isNotEmpty ? combined : fallback;
  }

  /// Extracts separate `firstName` and `lastName` from a Firestore user map,
  /// safely falling back to splitting legacy `name` if needed.
  static ({String firstName, String lastName}) partsFromUserMap(
    Map<String, dynamic>? data,
  ) {
    if (data == null) return (firstName: '', lastName: '');
    final first = normalize(data['first_name']?.toString());
    final last = normalize(data['last_name']?.toString());
    if (first.isNotEmpty || last.isNotEmpty) {
      return (firstName: first, lastName: last);
    }
    return splitFullName(data['name']?.toString());
  }
}
