import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:get/get.dart';

import '../../../../common/utils/validators.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/utils/auth_error_handler.dart';
import '../../data/services/consent_service.dart';
import '../../data/services/user_firestore_service.dart';

import 'package:shared_preferences/shared_preferences.dart';

class LoginController extends GetxController {
  final email = TextEditingController();
  final password = TextEditingController();

  final isLoading = false.obs;
  final obscurePassword = true.obs;
  final consentAccepted = false.obs;
  final isDoctorLoginAvailable = true.obs;
  StreamSubscription? _doctorBtnSub;

  @override
  void onInit() {
    super.onInit();
    _listenToDoctorButtonAvailability();
  }

  void _listenToDoctorButtonAvailability() {
    _doctorBtnSub = FirebaseFirestore.instance
        .collection('main_buttons_settings')
        .doc('doctor_login_button')
        .snapshots()
        .listen((snap) {
      if (snap.exists && snap.data() != null) {
        final data = snap.data()!;
        final val = data['available'];
        if (val is bool) {
          isDoctorLoginAvailable.value = val;
        } else if (val is String) {
          isDoctorLoginAvailable.value = val.toLowerCase() == 'true';
        } else if (val is num) {
          isDoctorLoginAvailable.value = val == 1;
        } else {
          isDoctorLoginAvailable.value = true;
        }
      } else {
        isDoctorLoginAvailable.value = true;
      }
    }, onError: (_) {});
  }

  Future<void> login() async {
    try {
      final emailError = Validators.validateEmail(email.text);
      if (emailError != null) {
        CommonSnackbar.showError(title: 'Error', message: emailError);
        return;
      }

      final passError = Validators.validateRequired(password.text, 'Password');
      if (passError != null) {
        CommonSnackbar.showError(title: 'Error', message: passError);
        return;
      }

      isLoading.value = true;

      final userCred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.text.trim(),
        password: password.text.trim(),
      );

      if (userCred.user != null) {
        final userData = await UserFirestoreService.instance.getUser(
          userCred.user!.uid,
          forceRefresh: true,
        );

        if (userData == null) {
          await FirebaseAuth.instance.signOut();
          CommonSnackbar.showError(title: 'Login Failed', message: 'Email does not exist in our records.');
          return;
        }

        if (userData['isDeleted'] == true || userData['status'] == 'deleted') {
          await FirebaseAuth.instance.signOut();
          String deletedDate = '';
          if (userData['deletedAt'] != null) {
            try {
              if (userData['deletedAt'] is String) {
                deletedDate = userData['deletedAt'].toString().split('T').first;
              } else if (userData['deletedAt'] is Timestamp) {
                final dt = (userData['deletedAt'] as Timestamp).toDate();
                deletedDate = "${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}";
              }
            } catch (_) {}
          }
          if (deletedDate.isEmpty) {
            deletedDate = DateTime.now().toString().split(' ').first;
          }

          final isAr = Get.locale?.languageCode == 'ar';
          final msg = isAr
              ? 'هذا الحساب محذوف منذ $deletedDate. إذا كان هذا عن طريق الخطأ يرجى مراجعة إدارة المركز.'
              : 'This account was deleted on $deletedDate. If this was a mistake, please contact clinic administration.';
          CommonSnackbar.showError(
            title: isAr ? 'حساب محذوف' : 'Account Deleted',
            message: msg,
          );
          return;
        }

        if (userData['isBlocked'] == true) {
          await FirebaseAuth.instance.signOut();
          CommonSnackbar.showError(
            title: 'Account Blocked',
            message: 'Your account is currently blocked. Please contact the administration.',
          );
          return;
        }
      }

      if (userCred.user != null) {
        await ConsentService.instance.recordConsent(uid: userCred.user!.uid);
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_role', 'patient');

      Get.offAllNamed(AppRoutes.mainNavigation);

      CommonSnackbar.showSuccess(title: 'Success 🎉', message: 'Login successful');
    } catch (e) {
      CommonSnackbar.showError(title: 'Login Failed', message: AuthErrorHandler.handleException(e));
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _doctorBtnSub?.cancel();
    email.dispose();
    password.dispose();
    super.onClose();
  }
}
