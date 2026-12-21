import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'clinical_booking_controller.dart';
import 'package:o2_clinic/features/booking/data/models/booking_request_models.dart';
import 'package:o2_clinic/features/booking/data/services/booking_backend_client.dart';
import 'package:o2_clinic/features/booking/data/services/fs_bookings_firestore_service.dart';
import 'package:o2_clinic/features/booking/data/services/slot_capacity_watcher.dart';
import 'package:o2_clinic/common/controllers/global_auth_controller.dart';
import 'package:o2_clinic/core/errors/error_localizer.dart';
import 'package:o2_clinic/core/errors/exception_mapper.dart';
import 'package:o2_clinic/core/utils/name_utils.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../common/app_constants.dart';
import '../../../../common/controllers/app_constants_controller.dart';
import '../../../services/data/models/radiology_category_model.dart';


class RadiologyAppointmentBookingController extends GetxController {
  final RadiologyCategoryModel service;

  RadiologyAppointmentBookingController(this.service);

  final selectedDate = Rx<DateTime?>(null);
  final selectedTime = ''.obs;

  final availableDates = <DateTime>[].obs;
  final availableTimes = <String>[].obs;
  final fullTimes = <String>{}.obs;

  final isSubmitting = false.obs;
  final SlotCapacityWatcher _slotWatcher = SlotCapacityWatcher();

  @override
  void onInit() {
    super.onInit();
    _loadAvailableDates();
  }

  void _loadAvailableDates() {
    final List<String> daysLower = service.availabilityDay.keys.toList();
    List<DateTime> dates = BookingService().generateNextAvailableDates(
      daysLower,
    );

    final now = DateTime.now();
    dates.removeWhere((date) {
      if (date.year == now.year &&
          date.month == now.month &&
          date.day == now.day) {
        final weekdayKey = [
          'monday',
          'tuesday',
          'wednesday',
          'thursday',
          'friday',
          'saturday',
          'sunday',
        ][date.weekday - 1];
        final timeRange = service.availabilityDay[weekdayKey]?.toString() ?? '';
        if (timeRange.contains('-')) {
          final endTimeStr = timeRange.split('-').last.trim();
          try {
            final endTs = BookingsFirestoreService.buildTimestamp(
              date,
              endTimeStr,
            ).toDate();
            return endTs.isBefore(now);
          } catch (e) {
            return false;
          }
        }
      }
      return false;
    });

    availableDates.assignAll(dates);

    if (availableDates.isNotEmpty) {
      selectDate(availableDates.first);
    }
  }

  void selectDate(DateTime date) {
    selectedDate.value = date;
    selectedTime.value = '';

    final dayLower = BookingService.weekdayKeyLower(date.weekday);
    final timeRange = service.availabilityDay[dayLower] ?? "";

    // We will generate 30 min slots based on the timeRange string
    final slots = _generateSlotsFromRange(timeRange.toString(), date);
    availableTimes.assignAll(slots);
    fullTimes.clear();

    _slotWatcher.watch(
      type: 'imaging',
      resourceId: service.id,
      dateKey: BookingsFirestoreService.formatDate(date),
      slots: slots,
      fallbackMaxCapacity: 1,
      onChanged: (full) {
        fullTimes
          ..clear()
          ..addAll(full);
        if (selectedTime.value.isNotEmpty && full.contains(selectedTime.value)) {
          selectedTime.value = '';
        }
      },
    );
  }

  void selectTime(String time) {
    if (fullTimes.contains(time)) return;
    selectedTime.value = time;
  }

  @override
  void onClose() {
    _slotWatcher.dispose();
    super.onClose();
  }

  List<String> _generateSlotsFromRange(String range, DateTime selectedDate) {
    if (range.isEmpty) return [];

    try {
      final parts = range.split('-');
      if (parts.length != 2) return [range];

      final startStr = parts[0].trim();
      final endStr = parts[1].trim();

      final startH = int.parse(startStr.split(':')[0]);
      final startM = int.parse(startStr.split(':')[1]);

      final endH = int.parse(endStr.split(':')[0]);
      final endM = int.parse(endStr.split(':')[1]);

      List<String> slots = [];
      DateTime current = DateTime(2000, 1, 1, startH, startM);
      DateTime end = DateTime(2000, 1, 1, endH, endM);

      final now = DateTime.now();
      if (selectedDate.year == now.year &&
          selectedDate.month == now.month &&
          selectedDate.day == now.day) {
        int nextHour = now.hour;
        if (now.minute > 0 || now.second > 0) nextHour++;
        DateTime nextHourTime = DateTime(2000, 1, 1, nextHour, 0);
        if (nextHourTime.isAfter(current)) {
          current = nextHourTime;
        }
      }

      while (current.isBefore(end)) {
        int displayHour = current.hour;
        String amPm = "AM";

        if (displayHour >= 12) {
          amPm = "PM";
          if (displayHour > 12) {
            displayHour -= 12;
          }
        }
        if (displayHour == 0) {
          displayHour = 12;
        }

        final h = displayHour.toString().padLeft(2, '0');
        final m = current.minute.toString().padLeft(2, '0');
        slots.add("$h:$m $amPm");

        final appConstants = Get.isRegistered<AppConstantsController>()
            ? Get.find<AppConstantsController>()
            : null;
        final interval = appConstants?.slotIntervalHours.value ?? 1;
        current = current.add(Duration(hours: interval));
      }

      return slots;
    } catch (e) {
      return [range]; // Fallback to raw string
    }
  }

  Future<BookingResult> confirmBooking({
    num? finalAmount,
    Map<String, dynamic>? discountData,
    String? existingBookingId,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return BookingResult(
        success: false,
        message: "You must be logged in to book.",
        bookingId: null,
        bookedCount: 0,
        maxBookings: 0,
      );
    }

    if (selectedDate.value == null || selectedTime.value.isEmpty) {
      return BookingResult(
        success: false,
        message: "Please select a date and time.",
        bookingId: null,
        bookedCount: 0,
        maxBookings: 0,
      );
    }

    if (isSubmitting.value) {
      return BookingResult(
        success: false,
        message: "Booking is already being processed.",
        bookingId: null,
        bookedCount: 0,
        maxBookings: 0,
      );
    }

    isSubmitting.value = true;

    try {
      if (existingBookingId != null && existingBookingId.isNotEmpty) {
        // Atomic, idempotent backend confirmation (fixes serverTimestamp-in-arrayUnion crash
        // and enforces server-side coupon validation & redemption).
        final resp = await BookingBackendClient.instance.confirmRadiologyBooking(
          bookingId: existingBookingId,
          discountCodeId: discountData?['code_id']?.toString(),
        );

        return BookingResult(
          success: resp.success,
          message: resp.message,
          bookingId: resp.bookingId ?? existingBookingId,
          bookedCount: resp.bookedCount,
          maxBookings: resp.maxCapacity,
        );
      } else {
        final userData = Get.isRegistered<GlobalAuthController>()
            ? Get.find<GlobalAuthController>().currentUserData.value
            : null;
        final resolvedName = NameUtils.fromUserMap(
          userData,
          fallback: user.displayName ?? "Patient",
        );
        final phoneMap = userData?['phone'] is Map
            ? Map<String, dynamic>.from(userData!['phone'] as Map)
            : null;
        final countryCode = phoneMap?['country_code']?.toString() ??
            phoneMap?['countryCode']?.toString() ??
            '';
        final number = phoneMap?['number']?.toString() ??
            user.phoneNumber ??
            '';

        final userInfo = BookingUserInfo(
          userId: user.uid,
          name: resolvedName,
          countryCode: countryCode,
          number: number,
        );

        final serviceApi = BookingsFirestoreService();
        final result = await serviceApi.createImagingBooking(
          user: userInfo,
          categoryId: service.id,
          subcategoryId: "", // Add logic if there are subcategories
          nameEn: service.getName('en'),
          nameAr: service.getName('ar'),
          selectedDate: selectedDate.value!,
          selectedTime: selectedTime.value,
          amount: finalAmount ?? (num.tryParse(service.price.toString()) ?? 0),
          currency: AppConstants.currencyName,
          discountData: discountData,
        );

        return result;
      }
    } catch (e, stack) {
      final mapped = ExceptionMapper.map(
        e,
        stackTrace: stack,
        feature: 'radiology_booking',
        operation: 'create_imaging_booking',
      );
      return BookingResult(
        success: false,
        message: ErrorLocalizer.message(mapped),
        bookingId: null,
        bookedCount: 0,
        maxBookings: 0,
      );
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<BookingResult> createPendingBooking() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return BookingResult(
        success: false,
        message: "You must be logged in to book.",
        bookingId: null,
        bookedCount: 0,
        maxBookings: 0,
      );
    }

    if (selectedDate.value == null || selectedTime.value.isEmpty) {
      return BookingResult(
        success: false,
        message: "Please select a date and time.",
        bookingId: null,
        bookedCount: 0,
        maxBookings: 0,
      );
    }

    isSubmitting.value = true;
    try {
      final userData = Get.isRegistered<GlobalAuthController>()
          ? Get.find<GlobalAuthController>().currentUserData.value
          : null;
      final fullName = NameUtils.fromUserMap(userData);
      final resolvedName = fullName.isNotEmpty
          ? fullName
          : (user.displayName?.trim().isNotEmpty == true
              ? user.displayName!.trim()
              : 'Patient');
      final rawPhone = userData?['phone'];
      final phoneMap = rawPhone is Map
          ? Map<String, dynamic>.from(rawPhone)
          : <String, dynamic>{};
      final resolvedCode =
          phoneMap['country_code']?.toString().trim().isNotEmpty == true
              ? phoneMap['country_code'].toString().trim()
              : '+970';
      final resolvedNumber =
          phoneMap['number']?.toString().trim().isNotEmpty == true
              ? phoneMap['number'].toString().trim()
              : (phoneMap['full_phone']?.toString().trim() ??
                  user.phoneNumber ??
                  '');

      final userInfo = BookingUserInfo(
        userId: user.uid,
        name: resolvedName,
        countryCode: resolvedCode,
        number: resolvedNumber,
      );

      final serviceApi = BookingsFirestoreService();
      // createImagingBooking actually sets status: pending.
      // But for this flow, we want it to be pending_price explicitly or it defaults to pending.
      // Wait, let's just use createImagingBooking and we can update it to pending_price if needed.
      final result = await serviceApi.createImagingBooking(
        user: userInfo,
        categoryId: service.id,
        subcategoryId: "",
        nameEn: service.getName('en'),
        nameAr: service.getName('ar'),
        selectedDate: selectedDate.value!,
        selectedTime: selectedTime.value,
        amount: num.tryParse(service.price.toString()) ?? 0,
        currency: AppConstants.currencyName,
        discountData: null,
        initialStatus: 'pending_price',
      );

      // Status lifecycle is authoritative on the backend (Cloud Functions);
      // direct client writes to `bookings/*` are blocked by Firestore security rules.
      return result;
    } catch (e, stack) {
      final mapped = ExceptionMapper.map(
        e,
        stackTrace: stack,
        feature: 'radiology_booking',
        operation: 'create_imaging_booking',
      );
      return BookingResult(
        success: false,
        message: ErrorLocalizer.message(mapped),
        bookingId: null,
        bookedCount: 0,
        maxBookings: 0,
      );
    } finally {
      isSubmitting.value = false;
    }
  }
}
