import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'app_error.dart';

/// Trilingual (Arabic / English / Hebrew) human-friendly message resolver
/// for [AppError]. Never exposes raw technical exceptions to users.
class ErrorLocalizer {
  ErrorLocalizer._();

  static String resolveLanguage([BuildContext? context]) {
    if (context != null) {
      return Localizations.localeOf(context).languageCode;
    }
    return Get.locale?.languageCode ?? 'ar';
  }

  static String message(AppError error, {BuildContext? context, String? langCode}) {
    final lang = langCode ?? resolveLanguage(context);
    final entry = _messages[error.messageKey] ?? _messages['error_unexpected']!;
    return entry[lang] ?? entry['en']!;
  }

  static String title(AppError error, {BuildContext? context, String? langCode}) {
    final lang = langCode ?? resolveLanguage(context);
    switch (error.type) {
      case AppErrorType.network:
        return _tr(lang, 'مشكلة في الاتصال', 'Connection Issue', 'בעיית חיבור');
      case AppErrorType.timeout:
        return _tr(lang, 'انتهت مهلة الطلب', 'Request Timed Out', 'הבקשה חרגה מהזמן');
      case AppErrorType.authentication:
        return _tr(lang, 'تحقق من الحساب', 'Authentication', 'אימות חשבון');
      case AppErrorType.authorization:
      case AppErrorType.permission:
        return _tr(lang, 'الصلاحيات مطلوبة', 'Permission Required', 'נדרשת הרשאה');
      case AppErrorType.validation:
        return _tr(lang, 'راجع البيانات', 'Check Your Input', 'בדוק את הנתונים');
      case AppErrorType.business:
        return _tr(lang, 'تعذر إتمام الطلب', 'Unable to Complete', 'לא ניתן להשלים');
      case AppErrorType.storage:
      case AppErrorType.media:
        return _tr(lang, 'مشكلة في الملف', 'File Issue', 'בעיית קובץ');
      case AppErrorType.rateLimit:
        return _tr(lang, 'حاول لاحقاً', 'Please Wait', 'אנא המתן');
      case AppErrorType.server:
      case AppErrorType.firebase:
      case AppErrorType.unknown:
        return _tr(lang, 'حدث خطأ مؤقت', 'Something Went Wrong', 'משהו השתבש');
      case AppErrorType.cancelled:
        return _tr(lang, 'تم الإلغاء', 'Cancelled', 'בוטל');
    }
  }

  static String retryLabel({BuildContext? context, String? langCode}) =>
      _tr(langCode ?? resolveLanguage(context), 'إعادة المحاولة', 'Try Again', 'נסה שוב');

  static String openSettingsLabel({BuildContext? context, String? langCode}) =>
      _tr(langCode ?? resolveLanguage(context), 'فتح الإعدادات', 'Open Settings', 'פתח הגדרות');

  static String signInAgainLabel({BuildContext? context, String? langCode}) =>
      _tr(langCode ?? resolveLanguage(context), 'تسجيل الدخول', 'Sign In Again', 'התחבר שוב');

  static String referenceLabel(String correlationId, {BuildContext? context, String? langCode}) {
    final lang = langCode ?? resolveLanguage(context);
    return _tr(
      lang,
      'مرجع الخطأ: $correlationId',
      'Error Reference: $correlationId',
      'מזהה שגיאה: $correlationId',
    );
  }

  static String copiedReferenceMessage({BuildContext? context, String? langCode}) =>
      _tr(
        langCode ?? resolveLanguage(context),
        'تم نسخ رمز المرجع بنجاح',
        'Error reference copied',
        'מזהה השגיאה הועתק',
      );

  static String _tr(String lang, String ar, String en, String he) {
    if (lang == 'ar') return ar;
    if (lang == 'he') return he;
    return en;
  }

  static const Map<String, Map<String, String>> _messages = {
    'error_no_internet': {
      'ar': 'لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.',
      'en': 'No internet connection. Please check your network and try again.',
      'he': 'אין חיבור לאינטרנט. בדוק את הרשת ונסה שוב.',
    },
    'error_timeout': {
      'ar': 'استغرق الطلب وقتاً أطول من المعتاد. يرجى المحاولة مرة أخرى.',
      'en': 'The request took too long. Please try again.',
      'he': 'הבקשה ארכה זמן רב מהרגיל. אנא נסה שוב.',
    },
    'error_server_unavailable': {
      'ar': 'تواجه الخدمة مشكلة مؤقتة. يرجى المحاولة بعد قليل.',
      'en': 'The service is temporarily unavailable. Please try again shortly.',
      'he': 'השירות אינו זמין זמנית. אנא נסה שוב בעוד זמן קצר.',
    },
    'error_session_expired': {
      'ar': 'انتهت صلاحية الجلسة. يرجى تسجيل الدخول من جديد للمتابعة.',
      'en': 'Your session has expired. Please sign in again to continue.',
      'he': 'פג תוקף ההתחברות. אנא התחבר מחדש כדי להמשיך.',
    },
    'error_permission_denied': {
      'ar': 'ليس لديك صلاحية للوصول إلى هذا المحتوى.',
      'en': 'You do not have permission to access this content.',
      'he': 'אין לך הרשאה לגשת לתוכן זה.',
    },
    'error_device_permission_denied': {
      'ar': 'يرجى منح الصلاحية المطلوبة من إعدادات الجهاز للمتابعة.',
      'en': 'Please grant the required permission from device settings to continue.',
      'he': 'אנא אשר את ההרשאה הנדרשת בהגדרות המכשיר כדי להמשיך.',
    },
    'error_upload_failed': {
      'ar': 'لم يكتمل رفع الملف. يرجى المحاولة مرة أخرى.',
      'en': 'The file upload was not completed. Please try again.',
      'he': 'העלאת הקובץ לא הושלמה. אנא נסה שוב.',
    },
    'error_file_access': {
      'ar': 'تعذر قراءة الملف المحدد. يرجى اختيار ملف آخر.',
      'en': 'Could not access the selected file. Please choose another file.',
      'he': 'לא ניתן לגשת לקובץ שנבחר. אנא בחר קובץ אחר.',
    },
    'error_booking_conflict': {
      'ar': 'هذا الموعد لم يعد متاحاً أو تعذر تعديله حالياً. يرجى اختيار موعد آخر.',
      'en': 'This appointment slot is no longer available. Please choose another time.',
      'he': 'מועד זה אינו זמין עוד. אנא בחר מועד אחר.',
    },
    'error_resource_not_found': {
      'ar': 'العنصر المطلوب غير موجود أو تم حذفه.',
      'en': 'The requested item was not found or has been removed.',
      'he': 'הפריט המבוקש לא נמצא או הוסר.',
    },
    'error_invalid_meeting_link': {
      'ar': 'رابط الاستشارة غير صالح حالياً. يرجى التواصل مع العيادة.',
      'en': 'The consultation link is invalid. Please contact the clinic.',
      'he': 'קישור הייעוץ אינו תקין. אנא פנה למרפאה.',
    },
    'error_invalid_data': {
      'ar': 'بعض البيانات المدخلة غير صحيحة. يرجى مراجعتها والمحاولة مجدداً.',
      'en': 'Some entered information is invalid. Please review and try again.',
      'he': 'חלק מהנתונים שהוזנו אינם תקינים. אנא בדוק ונסה שוב.',
    },
    'error_rate_limit': {
      'ar': 'تم إرسال طلبات كثيرة خلال وقت قصير. يرجى الانتظار قليلاً ثم المحاولة.',
      'en': 'Too many requests in a short time. Please wait a moment and try again.',
      'he': 'נשלחו יותר מדי בקשות בזמן קצר. אנא המתן רגע ונסה שוב.',
    },
    'error_auth_invalid_credentials': {
      'ar': 'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
      'en': 'Invalid email or password. Please check your details and try again.',
      'he': 'כתובת האימייל או הסיסמה שגויים. אנא בדוק ונסה שוב.',
    },
    'error_auth_invalid_email': {
      'ar': 'صيغة البريد الإلكتروني غير صحيحة.',
      'en': 'Please enter a valid email address.',
      'he': 'אנא הזן כתובת אימייל תקינה.',
    },
    'error_auth_email_in_use': {
      'ar': 'هذا البريد الإلكتروني مستخدم بالفعل. جرّب تسجيل الدخول.',
      'en': 'This email is already registered. Try signing in instead.',
      'he': 'אימייל זה כבר רשום במערכת. נסה להתחבר.',
    },
    'error_auth_weak_password': {
      'ar': 'كلمة المرور ضعيفة. اختر كلمة مرور أقوى.',
      'en': 'Password is too weak. Please choose a stronger password.',
      'he': 'הסיסמה חלשה מדי. אנא בחר סיסמה חזקה יותר.',
    },
    'error_auth_user_disabled': {
      'ar': 'تم تعطيل هذا الحساب. يرجى التواصل مع الدعم.',
      'en': 'This account has been disabled. Please contact support.',
      'he': 'חשבון זה הושבת. אנא פנה לתמיכה.',
    },
    'error_operation_not_allowed': {
      'ar': 'هذه العملية غير متاحة حالياً.',
      'en': 'This sign-in method is currently unavailable.',
      'he': 'אפשרות התחברות זו אינה זמינה כעת.',
    },
    'error_auth_generic': {
      'ar': 'تعذر إتمام تسجيل الدخول. يرجى المحاولة مرة أخرى.',
      'en': 'Authentication failed. Please try again.',
      'he': 'האימות נכשל. אנא נסה שוב.',
    },
    'error_cancelled': {
      'ar': 'تم إلغاء العملية.',
      'en': 'The operation was cancelled.',
      'he': 'הפעולה בוטלה.',
    },
    'error_unexpected': {
      'ar': 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.',
      'en': 'An unexpected error occurred. Please try again.',
      'he': 'אירעה שגיאה בלתי צפויה. אנא נסה שוב.',
    },
  };
}
