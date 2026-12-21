import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';

/// Unified Snackbars (Toasts) across the app with trilingual default titles.
class CommonSnackbar {
  static String _localizeTitle(String title) {
    final lang = Get.locale?.languageCode ?? 'ar';
    if (title == 'Success') {
      return lang == 'ar' ? 'نجاح' : (lang == 'he' ? 'הצלחה' : 'Success');
    }
    if (title == 'Error') {
      return lang == 'ar' ? 'خطأ' : (lang == 'he' ? 'שגיאה' : 'Error');
    }
    if (title == 'Warning') {
      return lang == 'ar' ? 'تنبيه' : (lang == 'he' ? 'אזהרה' : 'Warning');
    }
    return title;
  }

  static void showSuccess({String title = 'Success', required String message}) {
    _showSnackbar(
      _localizeTitle(title),
      message,
      AppColors.primary,
      Icons.check_circle_outline,
    );
  }

  static void showError({String title = 'Error', required String message}) {
    _showSnackbar(
      _localizeTitle(title),
      message,
      AppColors.red400,
      Icons.error_outline,
    );
  }

  static void showWarning({String title = 'Warning', required String message}) {
    _showSnackbar(
      _localizeTitle(title),
      message,
      Colors.orange,
      Icons.warning_amber_rounded,
    );
  }

  static void _showSnackbar(
    String title,
    String message,
    Color bgColor,
    IconData icon,
  ) {
    if (Get.isSnackbarOpen) {
      Get.closeAllSnackbars();
    }

    Get.snackbar(
      title,
      message,
      backgroundColor: bgColor,
      colorText: AppColors.white,
      icon: Icon(icon, color: AppColors.white),
      snackPosition: SnackPosition.TOP,
      borderRadius: 12,
      margin: const EdgeInsets.all(16),
      duration: const Duration(seconds: 3),
      isDismissible: true,
      forwardAnimationCurve: Curves.easeOutBack,
    );
  }
}
