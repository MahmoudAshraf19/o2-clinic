import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/firestore/firestore_paths.dart';

/// Persists and verifies mandatory user consent to the Privacy Policy and
/// Terms & Conditions across Email, Apple, Google, Registration, and Guest flows.
class ConsentService {
  ConsentService._();
  static final ConsentService instance = ConsentService._();

  static const String privacyPolicyVersion = '1.0';
  static const String termsVersion = '1.0';
  static const String _prefKey = 'o2_consent_accepted_version';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String get _combinedVersion => '${privacyPolicyVersion}_$termsVersion';

  String _platformName() {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      _ => 'other',
    };
  }

  Future<String> _appVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return '${info.version}+${info.buildNumber}';
    } catch (_) {
      return '1.0.0';
    }
  }

  /// Checks whether [uid] has already accepted the current policy & terms versions.
  Future<bool> hasAcceptedCurrentConsent(String uid) async {
    if (uid.isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString('${_prefKey}_$uid') == _combinedVersion) {
        return true;
      }

      final doc = await _firestore
          .collection('user_consents')
          .doc('${uid}_$_combinedVersion')
          .get();
      if (doc.exists && doc.data()?['consentStatus'] == 'accepted') {
        await prefs.setString('${_prefKey}_$uid', _combinedVersion);
        return true;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[ConsentService] check error: $e');
    }
    return false;
  }

  /// Records an immutable consent audit document after successful authentication.
  Future<void> recordConsent({
    required String uid,
    String? locale,
  }) async {
    if (uid.isEmpty) return;

    final appVersion = await _appVersion();
    final lang = locale ?? Get.locale?.languageCode ?? 'ar';
    final platform = _platformName();

    final payload = <String, dynamic>{
      'userId': uid,
      'privacyPolicyVersion': privacyPolicyVersion,
      'termsVersion': termsVersion,
      'acceptedAt': FieldValue.serverTimestamp(),
      'locale': lang,
      'platform': platform,
      'appVersion': appVersion,
      'consentStatus': 'accepted',
    };

    // Persist local acceptance immediately so offline/transient Firestore errors
    // never force the user to accept the same version on every app launch.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('${_prefKey}_$uid', _combinedVersion);
    } catch (e) {
      if (kDebugMode) debugPrint('[ConsentService] prefs save error: $e');
    }

    try {
      final docId = '${uid}_$_combinedVersion';
      final ref = _firestore.collection('user_consents').doc(docId);
      final existing = await ref.get();
      if (!existing.exists) {
        await ref.set(payload);
      }

      // Also mirror current consent metadata on Users doc if present (non-guest).
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && !user.isAnonymous) {
        final usersSnap = await _firestore
            .collection(FirestorePaths.users)
            .where('uid', isEqualTo: uid)
            .limit(1)
            .get();
        if (usersSnap.docs.isNotEmpty) {
          await usersSnap.docs.first.reference.set({
            'consent': payload,
          }, SetOptions(merge: true));
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[ConsentService] recordConsent error: $e');
    }
  }
}
