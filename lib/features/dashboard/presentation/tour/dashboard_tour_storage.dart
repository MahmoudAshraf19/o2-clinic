import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists per-user completion of the First-Launch Home Dashboard Tour.
///
/// Key format: `has_completed_dashboard_tour_<uid|guest>`
/// Ensures different authenticated users do not inherit each other's
/// completion state, and guest/anonymous sessions are tracked cleanly.
class DashboardTourStorage {
  DashboardTourStorage._();

  static const String _keyPrefix = 'has_completed_dashboard_tour';

  static String scopeKey(String? uid) {
    final trimmed = uid?.trim() ?? '';
    if (trimmed.isEmpty) return '${_keyPrefix}_guest';
    return '${_keyPrefix}_$trimmed';
  }

  static String? currentUid() {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous) return null;
      return user.uid;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> hasCompleted({String? uid}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(scopeKey(uid ?? currentUid())) ?? false;
  }

  static Future<void> markCompleted({String? uid}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(scopeKey(uid ?? currentUid()), true);
  }

  static Future<void> reset({String? uid}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(scopeKey(uid ?? currentUid()));
  }
}
