import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/common/app_constants.dart';
import 'package:o2_clinic/common/controllers/global_auth_controller.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../chat_support/data/services/radiology_chat_service.dart';
import '../../../chat_support/presentation/screens/radiology_chat_screen.dart';
import '../../../discounts/presentation/controllers/discount_controller.dart';
import '../../../discounts/presentation/widgets/discount_input_widget.dart';
import '../../../services/data/models/radiology_category_model.dart';
import '../controllers/radiology_booking_controller.dart';
import 'radiology_booking_success_screen.dart';

class RadiologyConfirmBookingScreen extends StatefulWidget {
  final RadiologyCategoryModel service;
  final DateTime selectedDate;
  final String selectedTime;
  final String controllerTag;
  final String bookingId;

  const RadiologyConfirmBookingScreen({
    super.key,
    required this.service,
    required this.selectedDate,
    required this.selectedTime,
    required this.controllerTag,
    required this.bookingId,
  });

  @override
  State<RadiologyConfirmBookingScreen> createState() =>
      _RadiologyConfirmBookingScreenState();
}

class _RadiologyConfirmBookingScreenState
    extends State<RadiologyConfirmBookingScreen> {
  bool _isBooking = false;
  final DiscountController discountController = Get.put(DiscountController());
  final RxNum _determinedPrice = RxNum(-1);
  StreamSubscription? _chatSub;
  bool _hasEnsuredChat = false;

  @override
  void initState() {
    super.initState();
    final user = FirebaseAuth.instance.currentUser;
    if (user != null && !user.isAnonymous) {
      _chatSub = RadiologyChatService.instance
          .watchChatInfo(widget.bookingId)
          .listen(
            (doc) {
              if (doc.exists) {
                final data = doc.data();
                if (data != null && data['determinedPrice'] != null) {
                  _determinedPrice.value = (data['determinedPrice'] as num);
                }
              }
            },
            onError: (Object error, StackTrace stack) {
              if (kDebugMode) {
                debugPrint('[RadiologyConfirm] watchChatInfo error: $error');
              }
            },
          );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasEnsuredChat) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && !user.isAnonymous) {
        RadiologyChatService.instance.ensureConversation(
          user.uid,
          widget.bookingId,
          widget.service.getName(Get.locale?.languageCode ?? 'en'),
          defaultWelcomeMessage:
              AppLocalizations.of(context)?.radiologyChatWelcome,
        );
      }
      _hasEnsuredChat = true;
    }
  }

  @override
  void dispose() {
    _chatSub?.cancel();
    discountController.removeDiscountCode();
    super.dispose();
  }

  // ───────────────────────────── build ─────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            BkHeader(
              title: l10n.confirmation,
              subtitle: l10n.reviewAppointmentDetails,
              icon: Icons.fact_check_rounded,
            ),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                children: [
                  BkReveal(child: _ticket()),
                  const SizedBox(height: 22),
                  BkSectionTitle(Icons.receipt_long_rounded, l10n.paymentSummary),
                  const SizedBox(height: 12),
                  _payment(),
                  const SizedBox(height: 22),
                  BkSectionTitle(Icons.person_rounded, l10n.patientInfo),
                  const SizedBox(height: 12),
                  _patient(),
                ],
              ),
            ),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _ticket() {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    return BkTicketCard(
      leading: BkRingAvatar(
        imageUrl: widget.service.image,
        icon: Icons.monitor_heart_outlined,
        onDark: true,
      ),
      eyebrow: bkTr(context, 'الخدمة', 'Service', 'שירות'),
      title: widget.service.getName(lang),
      subtitle: l10n.radiologyDepartment,
      details: [
        BkDetail(Icons.calendar_month_rounded, l10n.date,
            DateFormat('EEEE, d MMM yyyy', lang).format(widget.selectedDate)),
        BkDetail(Icons.access_time_filled_rounded, l10n.time,
            bkTime(context, widget.selectedTime)),
        BkDetail(Icons.location_on_rounded, l10n.clinicLocation,
            l10n.o2ClinicMainBranchnfloor1),
      ],
    );
  }

  Widget _payment() {
    final l10n = AppLocalizations.of(context)!;

    return Obx(() {
      final original = _determinedPrice.value;

      // Price is agreed in chat first.
      if (original < 0) {
        return BkAlert(
          icon: Icons.support_agent_rounded,
          color: AppColors.primaryAccentOf(context),
          text: l10n.radiologyPricingInquiryPrompt,
          onTap: () => Get.to(
            () => RadiologyChatScreen(
              bookingId: widget.bookingId,
              serviceName: widget.service.getName(
                Get.locale?.languageCode ?? 'en',
              ),
            ),
          ),
        );
      }

      final code = discountController.currentValidCode.value;
      final p = bkCalcPrice(original, discountController);

      return BkPaymentCard(
        price: p,
        currency: AppConstants.currencySymbol,
        originalLabel: bkTr(context, 'سعر الخدمة', 'Service fee', 'עלות השירות'),
        totalLabel: l10n.totalPayment,
        discountTitle: code?.localizedTitle,
        footer: BkDiscountSection(
          appliedCode: code?.code,
          onApply: () => DiscountInputWidget.show(context),
          onRemove: discountController.removeDiscountCode,
        ),
      );
    });
  }

  Widget _patient() {
    final l10n = AppLocalizations.of(context)!;

    return Obx(() {
      final globalAuth = Get.isRegistered<GlobalAuthController>()
          ? Get.find<GlobalAuthController>()
          : null;
      final userData = globalAuth?.currentUserData.value;
      final currentUser = FirebaseAuth.instance.currentUser;

      String name = l10n.guestPatient;
      String phone = l10n.notLinked;

      if (userData != null) {
        name = userData['name'] ??
            userData['first_name'] ??
            currentUser?.displayName ??
            l10n.guestPatient;
        if (userData['phone'] != null && userData['phone'] is Map) {
          phone = userData['phone']['full'] ??
              userData['phone']['number'] ??
              l10n.notLinked;
        } else if (userData['phoneNumber'] != null) {
          phone = userData['phoneNumber'].toString();
        }
      } else if (currentUser != null) {
        name = currentUser.displayName ?? l10n.guestPatient;
        phone = currentUser.phoneNumber ?? l10n.notLinked;
      }

      final imageUrl =
          (userData?['image'] ??
                  userData?['photoUrl'] ??
                  currentUser?.photoURL ??
                  '')
              .toString()
              .trim();

      return BkPatientCard(
        name: name,
        contact: phone,
        imageUrl: imageUrl.isNotEmpty ? imageUrl : null,
      );
    });
  }

  Widget _bottomBar() {
    final l10n = AppLocalizations.of(context)!;

    return Obx(() {
      final hasPrice = _determinedPrice.value >= 0;
      final total = hasPrice
          ? '${bkNum(bkCalcPrice(_determinedPrice.value, discountController).finalAmount)} ${AppConstants.currencySymbol}'
          : '—';

      return BkConfirmBar(
        totalLabel: l10n.totalPayment,
        totalText: total,
        buttonText: l10n.confirm,
        loading: _isBooking,
        onPressed: (_isBooking || !hasPrice) ? null : _confirm,
      );
    });
  }

  // ───────────────────────────── logic ─────────────────────────────

  Future<void> _confirm() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _isBooking = true);
    try {
      final RadiologyAppointmentBookingController controller =
          Get.isRegistered<RadiologyAppointmentBookingController>(
                  tag: widget.controllerTag)
              ? Get.find<RadiologyAppointmentBookingController>(
                  tag: widget.controllerTag)
              : Get.put(
                  RadiologyAppointmentBookingController(widget.service),
                  tag: widget.controllerTag,
                );

      controller.selectedDate.value = widget.selectedDate;
      controller.selectedTime.value = widget.selectedTime;
      controller.selectTime(widget.selectedTime);

      if (widget.selectedTime.trim().isEmpty) {
        CommonSnackbar.showError(
          title: l10n.error,
          message: l10n.timeIsNotAvailable,
        );
        return;
      }

      final price = bkCalcPrice(_determinedPrice.value, discountController);
      final discountData = bkDiscountData(discountController, price);

      final res = await controller.confirmBooking(
        finalAmount: price.finalAmount,
        discountData: discountData,
        existingBookingId:
            widget.bookingId.isNotEmpty ? widget.bookingId : null,
      );

      if (!res.success) {
        debugPrint(
            '❌ [RadiologyConfirmBookingScreen] Booking unsuccessful: ${res.message}');

        var msg = res.message;
        final low = msg.toLowerCase();
        if (low.contains('failed:') ||
            low.contains('error') ||
            low.contains('exception')) {
          msg = l10n.couldNotCompleteYourBooking;
        }
        CommonSnackbar.showError(title: l10n.bookingFailed, message: msg);
        return;
      }

      // Reset the price so the next booking asks for the price again.
      if (FirebaseAuth.instance.currentUser != null) {
        RadiologyChatService.instance.resetDeterminedPrice(widget.bookingId);
      }

      O2Nav.to(
        () => RadiologyBookingSuccessScreen(
          service: widget.service,
          selectedDate: widget.selectedDate,
          selectedTime: widget.selectedTime,
          bookingId: res.bookingId ?? '',
        ),
        type: O2TransitionType.fadeScale,
      );
    } catch (e, st) {
      debugPrint('❌ [RadiologyConfirmBookingScreen] Error: $e');
      debugPrint('❌ [RadiologyConfirmBookingScreen] StackTrace: $st');
      CommonSnackbar.showError(
        title: l10n.bookingFailed,
        message: l10n.anUnexpectedErrorOccurred,
      );
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }
}
