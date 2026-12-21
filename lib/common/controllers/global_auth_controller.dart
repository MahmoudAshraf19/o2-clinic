import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/localization/locale_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/routes/app_routes.dart';
import '../../core/services/notifications/device_token_sync_service.dart';
import '../../features/auth/data/services/user_firestore_service.dart';

class GlobalAuthController extends GetxController {
  StreamSubscription<User?>? _authSub;
  StreamSubscription<Map<String, dynamic>?>? _userDocSub;
  StreamSubscription<String>? _tokenRefreshSub;

  final currentUserData = Rxn<Map<String, dynamic>>();
  bool _isSigningOut = false;

  @override
  void onInit() {
    super.onInit();
    _authSub = FirebaseAuth.instance.authStateChanges().listen(
      _onAuthStateChanged,
    );
    if (!kIsWeb) {
      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((
        newToken,
      ) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null && !user.isAnonymous && newToken.isNotEmpty) {
          DeviceTokenSyncService.instance.registerForUser(
            user.uid,
            explicitToken: newToken,
            force: true,
          );
        }
      });
    }
  }

  void _onAuthStateChanged(User? user) {
    _userDocSub?.cancel();
    if (user != null && !user.isAnonymous) {
      // Atomically bind this device token to the newly signed-in account
      // (and strip any previous account's stale association on the backend).
      DeviceTokenSyncService.instance.registerForUser(user.uid);

      if (Get.isRegistered<LocaleController>()) {
        Get.find<LocaleController>().syncLanguageToBackend();
      }

      _userDocSub = UserFirestoreService.instance.streamUser(user.uid).listen((
        data,
      ) {
        if (data != null) {
          currentUserData.value = data;

          final isBlocked = data['isBlocked'] == true;
          final isDeleted =
              data['isDeleted'] == true || data['status'] == 'deleted';
          if (isBlocked || isDeleted) {
            _handleBlockedUser(isDeleted: isDeleted);
          }
        } else {
          currentUserData.value = null;
        }
      });
    } else {
      UserFirestoreService.instance.clearCache();
      currentUserData.value = null;
      if (Get.isRegistered<LocaleController>()) {
        Get.find<LocaleController>().syncLanguageToBackend();
      }
    }
  }

  /// Centralized, account-isolated logout:
  /// 1. Atomically unregisters this device's FCM token from the current account
  ///    BEFORE signing out (while the user's auth token is still valid).
  /// 2. Cancels all account-specific local scheduled notifications.
  /// 3. Clears local user caches and signs out of Firebase Auth.
  Future<void> signOutSafely() async {
    if (_isSigningOut) return;
    _isSigningOut = true;
    try {
      await DeviceTokenSyncService.instance.unregisterBeforeSignOut();
      _userDocSub?.cancel();
      UserFirestoreService.instance.clearCache();
      currentUserData.value = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_role');
      await FirebaseAuth.instance.signOut();
    } finally {
      _isSigningOut = false;
    }
  }

  Future<void> _handleBlockedUser({bool isDeleted = false}) async {
    await signOutSafely();

    Get.offAllNamed(AppRoutes.mainNavigation);

    CommonSnackbar.showError(
      title: isDeleted ? 'Account Deleted' : 'Account Blocked',
      message: isDeleted
          ? 'This account is no longer active.'
          : 'Your account has been blocked. Please contact the administration.',
    );
  }

  @override
  void onClose() {
    _authSub?.cancel();
    _userDocSub?.cancel();
    _tokenRefreshSub?.cancel();
    super.onClose();
  }
}
