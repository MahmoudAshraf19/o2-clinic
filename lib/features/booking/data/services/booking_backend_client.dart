import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../../../core/services/offline/offline_manager.dart';

class BookingBackendResponse {
  final bool success;
  final String? bookingId;
  final String? status;
  final String? code;
  final String message;
  final int bookedCount;
  final int maxCapacity;
  final bool idempotentReplay;
  final Map<String, dynamic> raw;

  const BookingBackendResponse({
    required this.success,
    this.bookingId,
    this.status,
    this.code,
    required this.message,
    this.bookedCount = 0,
    this.maxCapacity = 0,
    this.idempotentReplay = false,
    this.raw = const {},
  });
}

/// Centralized client for backend-authoritative, atomic, idempotent
/// booking, cancellation, rescheduling, lifecycle, and account-deletion endpoints.
class BookingBackendClient {
  BookingBackendClient._();
  static final BookingBackendClient instance = BookingBackendClient._();

  static const String _baseUrl =
      'https://us-central1-o2-clinic-a5631.cloudfunctions.net';
  static const Duration _timeout = Duration(seconds: 22);
  static const _uuid = Uuid();

  String newIdempotencyKey() => _uuid.v4();

  static String _localizeBackendMessage(String? code, String? fallback) {
    final lang = Get.locale?.languageCode ?? 'ar';
    String tr(String ar, String en, String he) =>
        lang == 'ar' ? ar : (lang == 'he' ? he : en);

    switch ((code ?? '').toUpperCase()) {
      case 'SLOT_FULL':
      case 'SLOT_UNAVAILABLE':
        return tr(
          'عذراً، هذا الموعد ممتلئ بالكامل. يرجى اختيار موعد آخر.',
          'This appointment slot is fully booked. Please choose another time.',
          'מועד זה מלא לחלוטין. אנא בחר מועד אחר.',
        );
      case 'DUPLICATE_BOOKING':
      case 'ALREADY_BOOKED':
        return tr(
          'لديك حجز مسبق في هذا الموعد بالفعل.',
          'You already have a booking for this time slot.',
          'כבר יש לך הזמנה למועד זה.',
        );
      case 'SCHEDULE_CONFLICT':
      case 'SCHEDULE_VERSION_MISMATCH':
        return tr(
          'تم تحديث جدول المواعيد، يرجى اختيار وقت آخر.',
          'The schedule was updated. Please choose another time.',
          'לוח הזמנים עודכן, אנא בחר זמן אחר.',
        );
      case 'INVALID_DATE':
      case 'PAST_DATE':
        return tr(
          'التاريخ المختار غير صالح للحجز.',
          'The selected date is invalid for booking.',
          'התאריך שנבחר אינו תקין להזמנה.',
        );
      case 'BOOKING_NOT_FOUND':
      case 'DOCTOR_NOT_FOUND':
      case 'INVALID_SERVICE':
        return tr(
          'الحجز أو الخدمة المطلوبة غير متاحة حالياً.',
          'The requested booking or service is currently unavailable.',
          'ההזמנה או השירות המבוקש אינם זמינים כעת.',
        );
      case 'INVALID_DISCOUNT':
        return tr(
          'كود الخصم غير صالح أو منتهي الصلاحية.',
          'This discount code is invalid or expired.',
          'קוד ההנחה אינו תקין או שפג תוקפו.',
        );
      case 'DISCOUNT_EXHAUSTED':
      case 'DISCOUNT_ALREADY_USED':
        return tr(
          'تم استخدام كود الخصم بالكامل من قبل.',
          'This discount code has already been used.',
          'קוד ההנחה כבר נוצל.',
        );
      case 'MIN_PRICE_NOT_MET':
        return tr(
          'سعر الحجز أقل من الحد الأدنى المطلوب للخصم.',
          'Booking price does not meet the minimum required for this discount.',
          'מחיר ההזמנה נמוך מהמינימום הנדרש להנחה זו.',
        );
      case 'WELCOME_DISCOUNT_DISABLED':
      case 'WELCOME_DISCOUNT_NOT_APPLICABLE':
      case 'WELCOME_DISCOUNT_NOT_ELIGIBLE':
      case 'WELCOME_DISCOUNT_EXHAUSTED':
        return tr(
          'خصم الترحيب غير متاح لهذا الحجز حالياً.',
          'The welcome discount is not available for this booking.',
          'הנחת ההצטרפות אינה זמינה להזמנה זו.',
        );
      case 'UNAUTHENTICATED':
      case 'HTTP_401':
        return tr(
          'يرجى تسجيل الدخول للمتابعة.',
          'Please sign in to continue.',
          'אנא התחבר כדי להמשיך.',
        );
      case 'FORBIDDEN':
      case 'HTTP_403':
        return tr(
          'ليس لديك صلاحية لتنفيذ هذه العملية.',
          'You do not have permission to perform this action.',
          'אין לך הרשאה לבצע פעולה זו.',
        );
      case 'RATE_LIMITED':
      case 'HTTP_429':
        return tr(
          'تم إرسال طلبات كثيرة، يرجى الانتظار قليلاً ثم المحاولة.',
          'Too many requests. Please wait a moment and try again.',
          'יותר מדי בקשות, אנא המתן רגע ונסה שוב.',
        );
      default:
        return tr(
          'تعذر إتمام الحجز حالياً. يرجى المحاولة مرة أخرى.',
          fallback?.trim().isNotEmpty == true
              ? fallback!
              : 'Could not complete your request. Please try again.',
          'לא ניתן להשלים את הבקשה כעת. אנא נסה שוב.',
        );
    }
  }

  Future<BookingBackendResponse> _post(
    String endpoint,
    Map<String, dynamic> body, {
    String? idempotencyKey,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return BookingBackendResponse(
        success: false,
        code: 'UNAUTHENTICATED',
        message: _localizeBackendMessage('UNAUTHENTICATED', null),
      );
    }

    // Always attempt the actual backend request rather than pre-blocking on a
    // cached offline flag, so a false-negative connectivity probe can never
    // block a legitimate booking when the network is actually reachable.
    try {
      final idToken = await user.getIdToken();
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'X-Idempotency-Key': idempotencyKey,
      };

      final resp = await http
          .post(
            Uri.parse('$_baseUrl/$endpoint'),
            headers: headers,
            body: json.encode(body),
          )
          .timeout(_timeout);

      Map<String, dynamic> decoded = {};
      if (resp.body.isNotEmpty) {
        try {
          decoded = Map<String, dynamic>.from(json.decode(resp.body));
        } catch (_) {}
      }

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        if (Get.isRegistered<OfflineManager>()) {
          OfflineManager.instance.reportBackendSuccess();
        }
        return BookingBackendResponse(
          success: decoded['success'] == true || decoded['ok'] == true,
          bookingId: decoded['bookingId']?.toString(),
          status: decoded['status']?.toString(),
          code: decoded['code']?.toString(),
          message: decoded['message']?.toString() ?? 'Operation succeeded.',
          bookedCount: (decoded['bookedCount'] as num?)?.toInt() ?? 0,
          maxCapacity: (decoded['maxCapacity'] as num?)?.toInt() ?? 0,
          idempotentReplay: decoded['idempotentReplay'] == true,
          raw: decoded,
        );
      }

      if (resp.statusCode >= 500 && Get.isRegistered<OfflineManager>()) {
        unawaited(
          OfflineManager.instance.reportBackendFailure(isServerError: true),
        );
      }

      final errorCode =
          decoded['code']?.toString() ?? 'HTTP_${resp.statusCode}';
      final rawMsg =
          decoded['message']?.toString() ?? decoded['error']?.toString();

      return BookingBackendResponse(
        success: false,
        code: errorCode,
        message: _localizeBackendMessage(errorCode, rawMsg),
        raw: decoded,
      );
    } on TimeoutException {
      if (Get.isRegistered<OfflineManager>()) {
        unawaited(
          OfflineManager.instance.reportBackendFailure(isTimeout: true),
        );
      }
      final lang = Get.locale?.languageCode ?? 'en';
      return BookingBackendResponse(
        success: false,
        code: 'TIMEOUT',
        message: lang == 'ar'
            ? 'انتهت مهلة الاتصال. يرجى المحاولة مرة أخرى.'
            : (lang == 'he'
                ? 'תם הזמן הקצוב לחיבור. נסה שוב.'
                : 'Request timed out. Please check your connection and retry.'),
      );
    } catch (e) {
      if (Get.isRegistered<OfflineManager>()) {
        unawaited(OfflineManager.instance.reportBackendFailure());
      }
      if (kDebugMode) {
        debugPrint('[BookingBackendClient] $endpoint error: $e');
      }
      final lang = Get.locale?.languageCode ?? 'en';
      return BookingBackendResponse(
        success: false,
        code: 'NETWORK_ERROR',
        message: lang == 'ar'
            ? 'تعذر الاتصال بالخادم. يرجى التحقق من الإنترنت والمحاولة مرة أخرى.'
            : (lang == 'he'
                ? 'לא ניתן להתחבר לשרת. בדוק את החיבור ונסה שוב.'
                : 'Network error. Please verify your internet connection.'),
      );
    }
  }

  Future<BookingBackendResponse> createBooking({
    required String type,
    required String date,
    required String timeSlot,
    required String idempotencyKey,
    String branchId = 'main',
    String? doctorId,
    String? categoryId,
    String? subcategoryId,
    String? cosmeticId,
    String? serviceId,
    String? nameEn,
    String? nameAr,
    String? nameHe,
    num? catalogFallbackPrice,
    String? userName,
    String? countryCode,
    String? phoneNumber,
    String? discountCodeId,
    bool useWelcomeDiscount = false,
    String? initialStatus,
    int? expectedScheduleVersion,
    String? meetingLink,
  }) {
    return _post(
      'createBookingAtomic',
      {
        'type': type,
        'branchId': branchId,
        'date': date,
        'timeSlot': timeSlot,
        'idempotencyKey': idempotencyKey,
        if (doctorId != null) 'doctorId': doctorId,
        if (categoryId != null) 'categoryId': categoryId,
        if (subcategoryId != null) 'subcategoryId': subcategoryId,
        if (cosmeticId != null) 'cosmeticId': cosmeticId,
        if (serviceId != null) 'serviceId': serviceId,
        if (nameEn != null) 'nameEn': nameEn,
        if (nameAr != null) 'nameAr': nameAr,
        if (nameHe != null) 'nameHe': nameHe,
        if (catalogFallbackPrice != null)
          'catalogFallbackPrice': catalogFallbackPrice,
        if (userName != null) 'userName': userName,
        if (countryCode != null) 'countryCode': countryCode,
        if (phoneNumber != null) 'phoneNumber': phoneNumber,
        if (discountCodeId != null && discountCodeId.isNotEmpty)
          'discountCodeId': discountCodeId,
        'useWelcomeDiscount': useWelcomeDiscount,
        if (initialStatus != null) 'initialStatus': initialStatus,
        if (expectedScheduleVersion != null)
          'expectedScheduleVersion': expectedScheduleVersion,
        if (meetingLink != null && meetingLink.isNotEmpty)
          'meetingLink': meetingLink,
      },
      idempotencyKey: idempotencyKey,
    );
  }

  Future<BookingBackendResponse> cancelBooking({
    required String bookingId,
    String? reason,
  }) {
    return _post('cancelBookingAtomic', {
      'bookingId': bookingId,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
  }

  Future<BookingBackendResponse> rescheduleBooking({
    required String bookingId,
    required String newDate,
    required String newTime,
    required String idempotencyKey,
  }) {
    return _post(
      'rescheduleBookingAtomic',
      {
        'bookingId': bookingId,
        'newDate': newDate,
        'newTime': newTime,
        'idempotencyKey': idempotencyKey,
      },
      idempotencyKey: idempotencyKey,
    );
  }

  Future<BookingBackendResponse> transitionBookingStatus({
    required String bookingId,
    required String status,
    String? note,
    String? meetingLink,
  }) {
    return _post('transitionBookingStatus', {
      'bookingId': bookingId,
      'status': status,
      if (note != null && note.isNotEmpty) 'note': note,
      if (meetingLink != null) 'meetingLink': meetingLink,
    });
  }

  Future<BookingBackendResponse> confirmRadiologyBooking({
    required String bookingId,
    String? discountCodeId,
  }) {
    return _post('confirmRadiologyBookingAtomic', {
      'bookingId': bookingId,
      if (discountCodeId != null && discountCodeId.isNotEmpty)
        'discountCodeId': discountCodeId,
    });
  }

  Future<BookingBackendResponse> deleteMyAccount() {
    return _post('deleteMyAccount', {});
  }
}
