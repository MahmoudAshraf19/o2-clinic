import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/controllers/global_auth_controller.dart';
import 'package:o2_clinic/features/booking/data/services/booking_backend_client.dart';
import 'package:o2_clinic/core/routes/app_routes.dart';
import 'package:o2_clinic/features/profile/data/models/dashboard_profile_model.dart';
import 'package:o2_clinic/features/profile/data/services/dashboard_profile_service.dart';
import 'package:o2_clinic/features/profile/presentation/screens/settings_screen.dart';

class DashboardProfileController extends GetxController {
  DashboardProfileController(this.service);

  final DashboardProfileService service;

  final Rxn<DashboardProfileModel> user = Rxn<DashboardProfileModel>();
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  StreamSubscription<DashboardProfileModel?>? _profileSubscription;
  StreamSubscription<User?>? _authSubscription;
  String? _uid;

  DashboardProfileModel get currentUser =>
      user.value ?? DashboardProfileModel.empty(_uid ?? '');

  @override
  void onInit() {
    super.onInit();
    loadUser();
    startRealtimeSync();

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((
      firebaseUser,
    ) {
      if (_uid != firebaseUser?.uid) {
        debugPrint('[PROFILE] Auth state changed: uid=${firebaseUser?.uid}');
        _uid = firebaseUser?.uid;
        loadUser();
        startRealtimeSync();
      }
    });
  }

  @override
  void onClose() {
    _profileSubscription?.cancel();
    _authSubscription?.cancel();
    super.onClose();
  }

  String? _resolveUid() {
    return FirebaseAuth.instance.currentUser?.uid;
  }

  bool get isGuest {
    final current = FirebaseAuth.instance.currentUser;
    return current == null || current.isAnonymous;
  }

  Future<void> loadUser({bool forceRefresh = false}) async {
    final uid = _resolveUid();

    if (uid == null || uid.isEmpty) {
      user.value = const DashboardProfileModel(
        name: 'Guest',
        username: 'Guest',
        email: 'guest@o2clinic.com',
        phone: 'N/A',
        gender: 'N/A',
      );
      return;
    }

    _uid = uid;
    isLoading.value = true;
    errorMessage.value = '';

    try {
      debugPrint('[PROFILE] Loading profile for uid=$uid');

      final profile = await service.getProfile(
        uid: uid,
        forceRefresh: forceRefresh,
      );

      user.value = profile ?? DashboardProfileModel.empty(uid);

      if ((profile?.uid ?? '').isEmpty) {
        debugPrint('[PROFILE] Profile document not found');
        errorMessage.value = 'Profile not found.';
      } else {
        debugPrint('[PROFILE] Profile loaded successfully');
      }
    } catch (e) {
      debugPrint('[PROFILE ERROR] Failed to load profile -> $e');
      errorMessage.value = 'Failed to load profile.';
      user.value = DashboardProfileModel.empty(uid);
    } finally {
      isLoading.value = false;
    }
  }

  /// Call only when you need live updates.
  void startRealtimeSync() {
    final uid = _uid ?? _resolveUid();
    if (uid == null || uid.isEmpty) return;

    debugPrint('[PROFILE] Starting realtime sync for uid=$uid');

    _profileSubscription?.cancel();
    _profileSubscription = service.watchProfile(uid).listen((profile) {
      if (profile != null) {
        debugPrint('[PROFILE] Realtime profile update received');
        user.value = profile;
      }
    });
  }

  @override
  Future<void> refresh() async {
    debugPrint('[PROFILE] Manual refresh requested');
    await loadUser(forceRefresh: true);
  }

  void openSettings() {
    debugPrint('[PROFILE] Opening settings screen');
    Get.to(() => const SettingsScreen());
  }

  Future<void> logout() async {
    if (isGuest) {
      Get.offAllNamed(AppRoutes.login);
      return;
    }
    try {
      debugPrint('[PROFILE] Signing out user...');

      if (Get.isRegistered<GlobalAuthController>()) {
        await Get.find<GlobalAuthController>().signOutSafely();
      } else {
        await FirebaseAuth.instance.signOut();
      }
      service.clearCache();
      user.value = null;
      errorMessage.value = '';

      debugPrint('[PROFILE] Sign out completed');

      CommonSnackbar.showSuccess(title: 'Signed Out', message: 'You have been logged out');
    } catch (e) {
      debugPrint('[PROFILE ERROR] Logout failed -> $e');
      CommonSnackbar.showError(title: 'Error', message: 'Could not sign out');
    }
  }

  Future<void> deleteAccount() async {
    final uid = _resolveUid();
    if (uid == null || uid.isEmpty) return;

    try {
      isLoading.value = true;
      final resp = await BookingBackendClient.instance.deleteMyAccount();
      final lang = Get.locale?.languageCode ?? 'en';

      if (!resp.success) {
        final msg = resp.code == 'RECENT_AUTH_REQUIRED'
            ? (lang == 'ar'
                ? 'يرجى تسجيل الخروج وإعادة تسجيل الدخول قبل حذف الحساب لأسباب أمنية.'
                : lang == 'he'
                    ? 'יש להתחבר מחדש לפני מחיקת החשבון מטעמי אבטחה.'
                    : 'Please sign in again before deleting your account for security.')
            : resp.message;
        CommonSnackbar.showError(
          title: lang == 'ar' ? 'خطأ' : (lang == 'he' ? 'שגיאה' : 'Error'),
          message: msg,
        );
        return;
      }

      if (Get.isRegistered<GlobalAuthController>()) {
        await Get.find<GlobalAuthController>().signOutSafely();
      } else {
        await FirebaseAuth.instance.signOut();
      }
      service.clearCache();
      user.value = null;
      errorMessage.value = '';

      CommonSnackbar.showSuccess(
        title: lang == 'ar' ? 'تم بنجاح' : (lang == 'he' ? 'הצלחה' : 'Success'),
        message: lang == 'ar'
            ? 'تم حذف حسابك وبياناتك بنجاح.'
            : lang == 'he'
                ? 'חשבונך והנתונים שלך נמחקו בהצלחה.'
                : 'Your account and personal data have been permanently deleted.',
      );

      Get.offAllNamed(AppRoutes.login);
    } catch (e) {
      if (kDebugMode) debugPrint('[PROFILE ERROR] Delete account failed -> $e');
      final isAr = Get.locale?.languageCode == 'ar';
      CommonSnackbar.showError(
        title: isAr ? 'خطأ' : 'Error',
        message: isAr ? 'تعذر حذف الحساب، حاول مرة أخرى.' : 'Could not delete account. Please try again.',
      );
    } finally {
      isLoading.value = false;
    }
  }
}
