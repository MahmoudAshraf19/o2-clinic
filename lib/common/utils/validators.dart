import 'package:get/get.dart';

/// Centralized, trilingual (AR / EN / HE) form validation rules.
class Validators {
  static String get _lang => Get.locale?.languageCode ?? 'en';

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      if (_lang == 'ar') return 'البريد الإلكتروني مطلوب';
      if (_lang == 'he') return 'נדרשת כתובת אימייל';
      return 'Email is required';
    }
    // RFC-friendly pattern supporting '+' aliases and modern TLDs (.clinic, .health, etc.)
    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
    if (!emailRegex.hasMatch(trimmed)) {
      if (_lang == 'ar') return 'يرجى إدخال بريد إلكتروني صحيح';
      if (_lang == 'he') return 'אנא הזן כתובת אימייל תקינה';
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      if (_lang == 'ar') return 'كلمة المرور مطلوبة';
      if (_lang == 'he') return 'נדרשת סיסמה';
      return 'Password is required';
    }
    if (value.length < 6) {
      if (_lang == 'ar') return 'يجب أن تتكون كلمة المرور من 6 أحرف على الأقل';
      if (_lang == 'he') return 'הסיסמה חייבת להכיל לפחות 6 תווים';
      return 'Password must be at least 6 characters long';
    }
    return null;
  }

  static String? validatePhone(String? value) {
    final cleaned = (value ?? '').replaceAll(RegExp(r'[\s\-()]'), '');
    if (cleaned.isEmpty) {
      if (_lang == 'ar') return 'رقم الهاتف مطلوب';
      if (_lang == 'he') return 'נדרש מספר טלפון';
      return 'Phone number is required';
    }
    if (cleaned.length < 9 || !RegExp(r'^\+?\d{9,15}$').hasMatch(cleaned)) {
      if (_lang == 'ar') return 'يرجى إدخال رقم هاتف صحيح';
      if (_lang == 'he') return 'אנא הזן מספר טלפון תקין';
      return 'Please enter a valid phone number';
    }
    return null;
  }

  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      if (_lang == 'ar') return 'حقل $fieldName مطلوب';
      if (_lang == 'he') return 'השדה $fieldName נדרש';
      return '$fieldName is required';
    }
    return null;
  }
}
