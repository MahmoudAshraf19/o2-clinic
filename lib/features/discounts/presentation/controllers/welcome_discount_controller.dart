import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../data/services/welcome_discount_service.dart';

class WelcomeDiscountController extends GetxController {
  final _service = WelcomeDiscountService.instance;

  final Rxn<Map<String, dynamic>> campaign = Rxn<Map<String, dynamic>>();
  final Rxn<Map<String, dynamic>> userClaim = Rxn<Map<String, dynamic>>();
  final RxString status = 'loading'.obs;
  final RxBool isChecking = false.obs;

  StreamSubscription? _campaignSub;
  StreamSubscription? _claimSub;
  StreamSubscription? _authSub;

  @override
  void onInit() {
    super.onInit();
    if (!_service.isSupportedMobileDevice) {
      status.value = 'unsupported_platform';
      return;
    }
    _campaignSub = _service.streamCampaign().listen((data) {
      campaign.value = data;
    });
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      _claimSub?.cancel();
      if (user != null) {
        _claimSub = _service.streamUserClaim(user.uid).listen((claimData) {
          userClaim.value = claimData;
          if (claimData != null) {
            final rem = (claimData['remaining_balance'] as num?) ?? 0;
            final st = claimData['status']?.toString() ?? '';
            if (st == 'revoked') {
              status.value = 'revoked';
            } else if (st == 'expired') {
              status.value = 'expired';
            } else if (rem > 0) {
              status.value = 'available';
            } else {
              status.value = 'used';
            }
          }
        });
        checkAndClaim();
      } else {
        userClaim.value = null;
        status.value = 'guest';
      }
    });
  }

  Future<void> checkAndClaim() async {
    if (FirebaseAuth.instance.currentUser == null) return;
    isChecking.value = true;
    try {
      final res = await _service.checkAndClaim(claimIfEligible: true);
      final resStatus = res['status']?.toString();
      if (resStatus != null && resStatus.isNotEmpty) {
        status.value = resStatus;
      }
      if (res['claim'] is Map) {
        userClaim.value = Map<String, dynamic>.from(res['claim'] as Map);
      }
    } catch (e) {
      debugPrint('WelcomeDiscount check error: $e');
      if (userClaim.value == null) {
        status.value = 'network_error';
      }
    } finally {
      isChecking.value = false;
    }
  }

  num get remainingBalance {
    final c = userClaim.value;
    if (c == null) return 0;
    final st = c['status']?.toString() ?? '';
    if (st == 'revoked' || st == 'expired') return 0;
    return (c['remaining_balance'] as num?) ?? 0;
  }

  bool get hasAvailableBalance => remainingBalance > 0;

  bool isEligibleForBooking(String serviceType, num bookingPrice) {
    if (!hasAvailableBalance) return false;
    final camp = campaign.value;
    if (camp == null || camp['enabled'] != true) return false;
    final services = (camp['applicable_services'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        [];
    if (services.isNotEmpty && !services.contains(serviceType)) return false;
    final minPrice = (camp['minimum_booking_price'] as num?) ?? 0;
    if (minPrice > 0 && bookingPrice < minPrice) return false;
    return true;
  }

  num previewDiscountAmount(String serviceType, num bookingPrice) {
    if (!isEligibleForBooking(serviceType, bookingPrice)) return 0;
    final bal = remainingBalance;
    final camp = campaign.value ?? {};
    if (camp['discount_type'] == 'percentage') {
      final pct = ((camp['amount'] as num?) ?? 0).clamp(0, 100);
      num raw = (bookingPrice * pct) / 100;
      final cap = (camp['maximum_discount_amount'] as num?) ?? 0;
      if (cap > 0 && raw > cap) raw = cap;
      if (raw > bal) raw = bal;
      return raw;
    }
    return bal < bookingPrice ? bal : bookingPrice;
  }

  String localizedTitle(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final t = campaign.value?['title'];
    if (t is Map) {
      return t[lang]?.toString() ?? t['en']?.toString() ?? 'Welcome Gift';
    }
    return lang == 'ar' ? 'هدية الترحيب' : 'Welcome Gift';
  }

  Future<Map<String, dynamic>> redeemForBooking({
    required String bookingId,
    required String serviceType,
    required num bookingPrice,
  }) {
    return _service.redeemForBooking(
      bookingId: bookingId,
      serviceType: serviceType,
      bookingPrice: bookingPrice,
    );
  }

  @override
  void onClose() {
    _campaignSub?.cancel();
    _claimSub?.cancel();
    _authSub?.cancel();
    super.onClose();
  }
}
