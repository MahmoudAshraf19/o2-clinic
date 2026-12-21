import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/auth/data/services/user_firestore_service.dart';

class LocaleController extends GetxController {
  LocaleController(String initialCode) {
    _currentLanguageCode.value = normalizeCode(initialCode);
  }

  static const supportedCodes = ['en', 'ar', 'he'];

  static String normalizeCode(String? code) {
    if (code != null && supportedCodes.contains(code)) return code;
    return 'en';
  }

  static Map<String, dynamic> languageSettingsMap(String code) {
    final normalized = normalizeCode(code);
    switch (normalized) {
      case 'ar':
        return {'slug': 'ar', 'title': 'العربية', 'is_rtl': true};
      case 'he':
        return {'slug': 'he', 'title': 'עברית', 'is_rtl': true};
      default:
        return {'slug': 'en', 'title': 'English', 'is_rtl': false};
    }
  }

  final _currentLanguageCode = 'en'.obs;
  String get currentLanguageCode => _currentLanguageCode.value;
  RxString get rxLanguageCode => _currentLanguageCode;

  Locale get locale => Locale(_currentLanguageCode.value);

  Future<void> changeLocale(String languageCode) async {
    final normalized = normalizeCode(languageCode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language_code', normalized);
    _currentLanguageCode.value = normalized;

    // Update locale in GetX
    Get.updateLocale(Locale(normalized));

    await syncLanguageToBackend(normalized);
  }

  /// Syncs the user's selected app language to Firestore (Users & Doctors)
  /// and updates language-specific FCM broadcast topics.
  Future<void> syncLanguageToBackend([String? code]) async {
    final normalized = normalizeCode(code ?? _currentLanguageCode.value);
    final langMap = languageSettingsMap(normalized);

    if (!kIsWeb) {
      try {
        for (final c in supportedCodes) {
          if (c == normalized) {
            await FirebaseMessaging.instance.subscribeToTopic('all_users_$c');
          } else {
            await FirebaseMessaging.instance
                .unsubscribeFromTopic('all_users_$c');
          }
        }
      } catch (e) {
        debugPrint('Failed to update FCM language topics: $e');
      }
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await UserFirestoreService.instance.updateUser(
        uid: user.uid,
        data: {
          'language': normalized,
          'settings.language': langMap,
        },
      );
    } catch (e) {
      debugPrint('Failed to update user language in Users: $e');
    }

    // Also sync if the authenticated user is a Doctor
    try {
      final docSnap = await FirebaseFirestore.instance
          .collection('Doctors')
          .where('auth_uid', isEqualTo: user.uid)
          .limit(1)
          .get();
      if (docSnap.docs.isNotEmpty) {
        await docSnap.docs.first.reference.update({
          'language': normalized,
          'settings.language': langMap,
        });
      }
    } catch (e) {
      debugPrint('Failed to update doctor language in Doctors: $e');
    }
  }
}
