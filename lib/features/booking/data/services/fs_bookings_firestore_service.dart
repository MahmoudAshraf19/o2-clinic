import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../../common/models/fs_doctor_model.dart';
import '../../../../core/services/notification_service.dart';
import '../../data/models/fs_booking_model.dart';
import '../models/booking_request_models.dart';
import 'booking_backend_client.dart';

class BookingsFirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final BookingBackendClient _backend = BookingBackendClient.instance;

  static const int defaultPageSize = 30;

  BookingsFirestoreService();

  /// Bounded query for recent bookings (never unbounded full-collection fetch).
  Future<List<BookingModel>> getAllBookings({int limit = 50}) async {
    try {
      final snapshot = await _firestore
          .collection("bookings")
          .orderBy("createdAt", descending: true)
          .limit(limit)
          .get(const GetOptions(source: Source.serverAndCache));

      if (snapshot.docs.isEmpty) return [];

      final List<BookingModel> bookings = [];
      for (final doc in snapshot.docs) {
        try {
          bookings.add(BookingModel.fromMap(id: doc.id, map: doc.data()));
        } catch (e) {
          if (kDebugMode) debugPrint("[Bookings] parse error: $e");
        }
      }
      return bookings;
    } catch (e) {
      if (kDebugMode) debugPrint("[Bookings] fetch error: $e");
      return [];
    }
  }

  /// Bounded query for a patient's bookings.
  Future<List<BookingModel>> getBookingsByUserId(
    String userId, {
    int limit = 50,
  }) async {
    try {
      final snapshot = await _firestore
          .collection("bookings")
          .where("user.userId", isEqualTo: userId)
          .limit(limit)
          .get(const GetOptions(source: Source.serverAndCache));

      return snapshot.docs
          .map((doc) => BookingModel.fromMap(id: doc.id, map: doc.data()))
          .toList();
    } catch (e) {
      if (kDebugMode) debugPrint("[Bookings] user bookings error: $e");
      return [];
    }
  }

  /// Cursor-based pagination for large patient booking histories.
  Future<({List<BookingModel> items, DocumentSnapshot? lastDoc, bool hasMore})>
      getBookingsPageByUserId(
    String userId, {
    int pageSize = defaultPageSize,
    DocumentSnapshot? startAfter,
  }) async {
    try {
      Query<Map<String, dynamic>> query = _firestore
          .collection("bookings")
          .where("userId", isEqualTo: userId)
          .orderBy("createdAt", descending: true)
          .limit(pageSize);

      if (startAfter != null) {
        query = query.startAfterDocument(startAfter);
      }

      final snap = await query.get();
      final items = snap.docs
          .map((d) => BookingModel.fromMap(id: d.id, map: d.data()))
          .toList();
      return (
        items: items,
        lastDoc: snap.docs.isNotEmpty ? snap.docs.last : null,
        hasMore: snap.docs.length == pageSize,
      );
    } catch (e) {
      if (kDebugMode) debugPrint("[Bookings] paginated fetch error: $e");
      return (items: <BookingModel>[], lastDoc: null, hasMore: false);
    }
  }

  /// Bounded query by booking type.
  Future<List<BookingModel>> getBookingsByType(
    String type, {
    int limit = 50,
  }) async {
    try {
      final snapshot = await _firestore
          .collection("bookings")
          .where("type", isEqualTo: type)
          .limit(limit)
          .get(const GetOptions(source: Source.serverAndCache));

      return snapshot.docs
          .map((doc) => BookingModel.fromMap(id: doc.id, map: doc.data()))
          .toList();
    } catch (e) {
      if (kDebugMode) debugPrint("[Bookings] type query error: $e");
      return [];
    }
  }

  /// Real-time stream of a patient's most recent bookings (bounded to prevent
  /// unbounded Firestore reads on high-history accounts).
  Stream<List<BookingModel>> streamBookingsByUserId(
    String userId, {
    int limit = 50,
  }) {
    return _firestore
        .collection("bookings")
        .where("user.userId", isEqualTo: userId)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          final bookings = snapshot.docs
              .map((doc) => BookingModel.fromMap(id: doc.id, map: doc.data()))
              .toList();

          _syncLocalReminders(bookings);
          return bookings;
        });
  }

  void _syncLocalReminders(List<BookingModel> bookings) {
    Future.microtask(() async {
      try {
        final langCode = Get.locale?.languageCode ?? 'en';

        for (final booking in bookings) {
          final status = booking.status.current.toLowerCase();
          final isActive =
              status == 'upcoming' ||
              status == 'confirmed' ||
              status == 'pending';

          if (!isActive) {
            if (status == 'cancelled' ||
                status == 'completed' ||
                status == 'rejected' ||
                status == 'no_show') {
              await NotificationService.instance.cancelAppointmentReminders(
                booking.id,
              );
            }
            continue;
          }

          final scheduledTime = booking.schedule.timestamp?.toDate();
          if (scheduledTime == null || scheduledTime.isBefore(DateTime.now())) {
            continue;
          }

          await NotificationService.instance.scheduleAppointmentReminders(
            bookingId: booking.id,
            appointmentDate: scheduledTime,
            langCode: langCode,
            userId: booking.user.userId,
          );
        }
      } catch (e) {
        if (kDebugMode) debugPrint("[Bookings] reminder sync error: $e");
      }
    });
  }

  /// Streams current booked count for a doctor on a given date (display-only;
  /// authoritative capacity enforcement happens inside createBookingAtomic).
  Stream<int> watchBookedCount({
    required String doctorId,
    required DateTime date,
  }) {
    final dateKey = formatDate(date);
    final docId = statsDocId(doctorId, dateKey);
    return _firestore
        .collection('doctor_booking_stats')
        .doc(docId)
        .snapshots()
        .map((snap) => ((snap.data()?['count'] ?? 0) as num).toInt());
  }

  /// Backend-authoritative status transition (doctor/admin).
  Future<void> updateBookingStatus(
    String bookingId,
    String newStatus, {
    String? note,
    String? meetingLink,
  }) async {
    final resp = await _backend.transitionBookingStatus(
      bookingId: bookingId,
      status: newStatus,
      note: note,
      meetingLink: meetingLink,
    );
    if (!resp.success) {
      throw Exception(resp.message);
    }
  }

  /// Backend-authoritative, idempotent booking cancellation.
  /// Releases slot capacity atomically and exactly once.
  Future<void> cancelBooking(BookingModel booking, {String? reason}) async {
    final resp = await _backend.cancelBooking(
      bookingId: booking.id,
      reason: reason,
    );
    if (!resp.success) {
      throw Exception(resp.message);
    }
    await NotificationService.instance.cancelAppointmentReminders(booking.id);
  }

  /// Backend-authoritative, atomic, idempotent self-service rescheduling.
  Future<BookingResult> rescheduleBooking({
    required String bookingId,
    required DateTime newDate,
    required String newTime,
    String? idempotencyKey,
  }) async {
    final resp = await _backend.rescheduleBooking(
      bookingId: bookingId,
      newDate: formatDate(newDate),
      newTime: newTime,
      idempotencyKey: idempotencyKey ?? _backend.newIdempotencyKey(),
    );
    return BookingResult(
      success: resp.success,
      message: resp.message,
      bookingId: resp.bookingId ?? bookingId,
      bookedCount: resp.bookedCount,
      maxBookings: resp.maxCapacity,
    );
  }

  static String formatDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return "$y-$m-$day";
  }

  static Timestamp buildTimestamp(DateTime date, String time) {
    try {
      final clean = time.split('-').first.trim();
      final parts = clean.split(':');

      var h = int.tryParse(parts[0].trim()) ?? 0;
      final rest = parts.length > 1 ? parts[1].trim() : '00';

      var min = 0;
      final isPM = clean.toLowerCase().contains('pm');
      final isAM = clean.toLowerCase().contains('am');

      if (isPM || isAM) {
        min = int.tryParse(rest.split(' ')[0]) ?? 0;
        if (isPM && h < 12) h += 12;
        if (isAM && h == 12) h = 0;
      } else {
        min = int.tryParse(rest) ?? 0;
      }

      final dt = DateTime(date.year, date.month, date.day, h, min);
      return Timestamp.fromDate(dt);
    } catch (_) {
      return Timestamp.fromDate(date);
    }
  }

  /// stats doc id => Doctor_1_2026-05-23
  static String statsDocId(String doctorId, String dateKey) =>
      "${doctorId}_$dateKey";

  /// Atomic, backend-controlled clinical or online booking.
  Future<BookingResult> createClinicalBooking({
    required BookingUserInfo user,
    required DoctorModel doctor,
    required DateTime selectedDate,
    required String selectedTime,
    int durationMinutes = 30,
    String clinicName = "O2 Clinic - Main Branch",
    String floor = "4",
    String room = "",
    String paymentStatus = "pending",
    String paymentMethod = "cash",
    String currency = "ILS",
    num? amountOverride,
    String appVersion = "8.8",
    Map<String, dynamic>? discountData,
    bool isOnline = false,
    String? idempotencyKey,
  }) async {
    final codeId = discountData?['code_id']?.toString();
    final isWelcome = codeId == 'welcome_discount';

    final resp = await _backend.createBooking(
      type: isOnline ? 'online' : 'clinical',
      doctorId: doctor.id,
      date: formatDate(selectedDate),
      timeSlot: selectedTime,
      idempotencyKey: idempotencyKey ?? _backend.newIdempotencyKey(),
      userName: user.name,
      countryCode: user.countryCode,
      phoneNumber: user.number,
      discountCodeId: isWelcome ? null : codeId,
      useWelcomeDiscount: isWelcome,
    );

    return BookingResult(
      success: resp.success,
      message: resp.message,
      bookingId: resp.bookingId,
      bookedCount: resp.bookedCount,
      maxBookings: resp.maxCapacity,
    );
  }

  /// Atomic, backend-controlled radiology/imaging booking.
  Future<BookingResult> createImagingBooking({
    required BookingUserInfo user,
    required String categoryId,
    required String subcategoryId,
    required String nameEn,
    required String nameAr,
    required DateTime selectedDate,
    required String selectedTime,
    int durationMinutes = 30,
    String clinicName = "O2 Imaging Center",
    String floor = "1",
    String room = "Radiology",
    String paymentStatus = "pending",
    String paymentMethod = "cash",
    String currency = "ILS",
    num amount = 0,
    String appVersion = "1.0",
    Map<String, dynamic>? discountData,
    String? initialStatus,
    String? idempotencyKey,
  }) async {
    final codeId = discountData?['code_id']?.toString();
    final isWelcome = codeId == 'welcome_discount';

    final resp = await _backend.createBooking(
      type: 'imaging',
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      nameEn: nameEn,
      nameAr: nameAr,
      date: formatDate(selectedDate),
      timeSlot: selectedTime,
      catalogFallbackPrice: amount,
      idempotencyKey: idempotencyKey ?? _backend.newIdempotencyKey(),
      userName: user.name,
      countryCode: user.countryCode,
      phoneNumber: user.number,
      discountCodeId: isWelcome ? null : codeId,
      useWelcomeDiscount: isWelcome,
      initialStatus: initialStatus,
    );

    return BookingResult(
      success: resp.success,
      message: resp.message,
      bookingId: resp.bookingId,
      bookedCount: resp.bookedCount,
      maxBookings: resp.maxCapacity,
    );
  }

  /// Atomic, backend-controlled cosmetic booking.
  Future<BookingResult> createCosmeticBooking({
    required BookingUserInfo user,
    required String cosmeticId,
    required String nameEn,
    required String nameAr,
    required DateTime selectedDate,
    required String selectedTime,
    int durationMinutes = 30,
    String clinicName = "O2 Cosmetic Center",
    String floor = "2",
    String room = "Cosmetic Room",
    String paymentStatus = "pending",
    String paymentMethod = "cash",
    String currency = "ILS",
    num amount = 0,
    String appVersion = "1.0",
    Map<String, dynamic>? discountData,
    String? idempotencyKey,
  }) async {
    final codeId = discountData?['code_id']?.toString();
    final isWelcome = codeId == 'welcome_discount';

    final resp = await _backend.createBooking(
      type: 'cosmetic',
      cosmeticId: cosmeticId,
      nameEn: nameEn,
      nameAr: nameAr,
      date: formatDate(selectedDate),
      timeSlot: selectedTime,
      catalogFallbackPrice: amount,
      idempotencyKey: idempotencyKey ?? _backend.newIdempotencyKey(),
      userName: user.name,
      countryCode: user.countryCode,
      phoneNumber: user.number,
      discountCodeId: isWelcome ? null : codeId,
      useWelcomeDiscount: isWelcome,
    );

    return BookingResult(
      success: resp.success,
      message: resp.message,
      bookingId: resp.bookingId,
      bookedCount: resp.bookedCount,
      maxBookings: resp.maxCapacity,
    );
  }

  /// Atomic, backend-controlled direct service booking.
  Future<BookingResult> createDirectBooking({
    required BookingUserInfo user,
    required String serviceId,
    required String nameEn,
    required String nameAr,
    required DateTime selectedDate,
    required String selectedTime,
    int durationMinutes = 30,
    String clinicName = "O2 Clinic Headquarters",
    String floor = "1",
    String room = "Direct Services Room",
    String paymentStatus = "pending",
    String paymentMethod = "cash",
    String currency = "ILS",
    num amount = 0,
    String appVersion = "1.0",
    Map<String, dynamic>? discountData,
    String? idempotencyKey,
  }) async {
    final codeId = discountData?['code_id']?.toString();
    final isWelcome = codeId == 'welcome_discount';

    final resp = await _backend.createBooking(
      type: 'direct',
      serviceId: serviceId,
      nameEn: nameEn,
      nameAr: nameAr,
      date: formatDate(selectedDate),
      timeSlot: selectedTime,
      catalogFallbackPrice: amount,
      idempotencyKey: idempotencyKey ?? _backend.newIdempotencyKey(),
      userName: user.name,
      countryCode: user.countryCode,
      phoneNumber: user.number,
      discountCodeId: isWelcome ? null : codeId,
      useWelcomeDiscount: isWelcome,
    );

    return BookingResult(
      success: resp.success,
      message: resp.message,
      bookingId: resp.bookingId,
      bookedCount: resp.bookedCount,
      maxBookings: resp.maxCapacity,
    );
  }
}
