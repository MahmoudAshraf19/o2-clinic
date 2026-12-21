import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../appointments/presentation/controllers/appointments_controller.dart';
import '../../../booking/data/models/fs_booking_model.dart';
import '../../data/models/banner_model.dart';
import '../../data/services/banner_service.dart';

/// Live data of the home screen. Keeps one subscription per source,
/// so widget rebuilds never reopen Firestore streams.
class HomeFeedController extends GetxController {
  final BannerService _bannerService = BannerService();

  final RxList<BannerModel> offers = <BannerModel>[].obs;
  final RxList<BannerModel> links = <BannerModel>[].obs;
  final RxBool bannersLoading = true.obs;

  final Rxn<BookingModel> nextAppointment = Rxn<BookingModel>();
  final RxBool appointmentLoading = true.obs;
  final RxBool appointmentFailed = false.obs;

  StreamSubscription<List<BannerModel>>? _bannerSub;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _bookingSub;

  @override
  void onInit() {
    super.onInit();
    _listenBanners();
    _listenAuth();
  }

  /// Pull-to-refresh and retry.
  Future<void> reload() async {
    _listenBanners();
    _listenBookings(FirebaseAuth.instance.currentUser);
  }

  void _listenBanners() {
    _bannerSub?.cancel();
    _bannerSub = _bannerService.watchActiveBanners().listen(
      (all) {
        offers.assignAll(
          all.where((b) => b.type == 'normal' || b.type == 'welcome_discount'),
        );
        links.assignAll(all.where((b) => b.type == 'external_link'));
        bannersLoading.value = false;
      },
      onError: (Object e) {
        debugPrint('[Home] banners error: $e');
        bannersLoading.value = false;
      },
    );
  }

  void _listenAuth() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_listenBookings);
  }

  void _listenBookings(User? user) {
    _bookingSub?.cancel();
    _bookingSub = null;
    appointmentFailed.value = false;

    if (user == null) {
      nextAppointment.value = null;
      appointmentLoading.value = false;
      return;
    }

    appointmentLoading.value = nextAppointment.value == null;
    final cutoff = Timestamp.fromDate(
      DateTime.now().subtract(const Duration(hours: 1)),
    );
    _bookingSub = FirebaseFirestore.instance
        .collection('bookings')
        .where('user.userId', isEqualTo: user.uid)
        .where('schedule.timestamp', isGreaterThanOrEqualTo: cutoff)
        .orderBy('schedule.timestamp')
        .limit(5)
        .snapshots()
        .listen(
          (snapshot) {
            try {
              nextAppointment.value = _pickNext(
                snapshot.docs.map(
                  (d) => BookingModel.fromMap(id: d.id, map: d.data()),
                ),
              );
            } catch (e) {
              debugPrint('[Home] booking parse error: $e');
              appointmentFailed.value = true;
            }
            appointmentLoading.value = false;
          },
          onError: (Object e) {
            debugPrint('[Home] bookings error: $e');
            appointmentFailed.value = true;
            appointmentLoading.value = false;
          },
        );
  }

  /// Soonest dated booking that is still open (1h grace after start).
  BookingModel? _pickNext(Iterable<BookingModel> bookings) {
    final limit = DateTime.now().subtract(const Duration(hours: 1));
    BookingModel? best;
    DateTime? bestDate;

    for (final booking in bookings) {
      final status = booking.status.current.toLowerCase();
      if (AppointmentsController.closedStatuses.contains(status)) continue;

      final date = booking.schedule.timestamp?.toDate();
      if (date == null || !date.isAfter(limit)) continue;

      if (bestDate == null || date.isBefore(bestDate)) {
        best = booking;
        bestDate = date;
      }
    }
    return best;
  }

  @override
  void onClose() {
    _bannerSub?.cancel();
    _authSub?.cancel();
    _bookingSub?.cancel();
    super.onClose();
  }
}
