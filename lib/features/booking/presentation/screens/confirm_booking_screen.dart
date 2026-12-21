// ignore_for_file: use_build_context_synchronously
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:o2_clinic/common/controllers/app_constants_controller.dart';
import 'package:o2_clinic/common/controllers/global_auth_controller.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/common/widgets/common_avatar.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/utils/name_utils.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/features/booking/data/models/booking_request_models.dart';
import 'package:o2_clinic/features/booking/data/services/fs_bookings_firestore_service.dart';
import 'package:o2_clinic/features/booking/presentation/controllers/clinical_booking_controller.dart';
import 'package:o2_clinic/features/discounts/presentation/controllers/discount_controller.dart';
import 'package:o2_clinic/features/discounts/presentation/controllers/welcome_discount_controller.dart';
import 'package:o2_clinic/features/discounts/presentation/widgets/discount_input_widget.dart';
import 'package:o2_clinic/features/discounts/presentation/widgets/welcome_discount_banner.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import 'booking_success_screen.dart';

String _tr(BuildContext context, String ar, String en, String he) {
  final lang = Localizations.localeOf(context).languageCode;
  if (lang == 'ar') return ar;
  if (lang == 'he') return he;
  return en;
}

class ConfirmBookingScreen extends StatefulWidget {
  final DoctorModel doctor;
  final DateTime selectedDate;
  final String selectedTime;
  final String controllerTag;
  final bool isOnline;

  const ConfirmBookingScreen({
    super.key,
    required this.doctor,
    required this.selectedDate,
    required this.selectedTime,
    required this.controllerTag,
    this.isOnline = false,
  });

  @override
  State<ConfirmBookingScreen> createState() => _ConfirmBookingScreenState();
}

class _ConfirmBookingScreenState extends State<ConfirmBookingScreen> {
  static const _green = Color(0xFF22C55E);

  bool _isBooking = false;
  bool _useWelcomeDiscount = true;
  final DiscountController discountController = Get.put(DiscountController());

  String get _welcomeServiceType =>
      widget.isOnline ? 'online_consultation' : 'clinical';

  @override
  void dispose() {
    discountController.removeDiscountCode();
    super.dispose();
  }

  // ===========================================================================
  // Price helper (shared by UI + booking)
  // ===========================================================================

  ({num original, num discount, num finalAmount}) _price() {
    final original = widget.isOnline
        ? widget.doctor.priceForOnline
        : widget.doctor.price;
    final code = discountController.currentValidCode.value;
    final type = discountController.discountTypes.firstWhereOrNull(
      (t) => t.id == code?.discountTypeId,
    );

    num finalAmount = original;
    num discountAmount = 0;

    if (code != null && type != null) {
      if (type.calculationMethod == 'percentage') {
        discountAmount = (original * (code.value / 100));
        if (code.maximumDiscountAmount != null &&
            discountAmount > code.maximumDiscountAmount!) {
          discountAmount = code.maximumDiscountAmount!;
        }
        finalAmount = original - discountAmount;
      } else if (type.calculationMethod == 'fixed') {
        discountAmount = code.value;
        finalAmount = original - discountAmount;
      } else if (type.calculationMethod == 'free') {
        discountAmount = original;
        finalAmount = 0;
      }
      if (finalAmount < 0) finalAmount = 0;
    } else if (_useWelcomeDiscount &&
        Get.isRegistered<WelcomeDiscountController>()) {
      final welcomeCtrl = Get.find<WelcomeDiscountController>();
      discountAmount =
          welcomeCtrl.previewDiscountAmount(_welcomeServiceType, original);
      finalAmount = (original - discountAmount).clamp(0, original);
    }

    return (
      original: original,
      discount: discountAmount,
      finalAmount: finalAmount,
    );
  }

  String _formatNum(num v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

  String _translateTime(String time, String lang) {
    if (lang == 'ar') {
      return time.replaceAll('AM', 'ص').replaceAll('PM', 'م');
    }
    if (lang == 'he') {
      return time.replaceAll('AM', 'לפנה״צ').replaceAll('PM', 'אחה״צ');
    }
    return time;
  }

  // ===========================================================================
  // Build
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                children: [
                  _Reveal(delayMs: 0, child: _ticketCard()),
                  const SizedBox(height: 22),
                  _sectionTitle(Icons.receipt_long_rounded, l10n.paymentSummary),
                  const SizedBox(height: 12),
                  _Reveal(delayMs: 80, child: _paymentCard()),
                  const SizedBox(height: 22),
                  _sectionTitle(Icons.person_rounded, l10n.patientInfo),
                  const SizedBox(height: 12),
                  _Reveal(delayMs: 140, child: _patientCard()),
                ],
              ),
            ),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // Top bar + titles
  // ===========================================================================

  Widget _topBar() {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Row(
        children: [
          O2BackButton(onTap: () => Get.back()),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.confirmation,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                    height: 1.1,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.reviewAppointmentDetails,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.fact_check_rounded, color: accent, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String text) {
    final accent = AppColors.primaryAccentOf(context);
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 18, color: accent),
        ),
        const SizedBox(width: 10),
        Text(
          text,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimaryOf(context),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // Ticket card (doctor + schedule + location)
  // ===========================================================================

  Widget _ticketCard() {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final doctor = widget.doctor;

    var name = doctor.nameEn;
    if (lang == 'ar' && doctor.nameAr.isNotEmpty) name = doctor.nameAr;
    if (lang == 'he' && doctor.nameHe.isNotEmpty) name = doctor.nameHe;

    var title = doctor.titleEn;
    if (lang == 'ar' && doctor.titleAr.isNotEmpty) title = doctor.titleAr;
    if (lang == 'he' && doctor.titleHe.isNotEmpty) title = doctor.titleHe;

    final dateStr = DateFormat('EEEE, d MMM yyyy', lang).format(widget.selectedDate);
    final timeStr = _translateTime(widget.selectedTime, lang);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.16),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.primary,
                    AppColors.primary.withValues(alpha: 0.78),
                  ],
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: CommonAvatar(
                      size: 56,
                      imageUrl: doctor.image.isEmpty ? null : doctor.image,
                      assetPath: 'assets/images/common/Doctor_avatar.jpg',
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.doctorDetails,
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 0.6,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            height: 1.2,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        if (title.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(Icons.verified_rounded, color: Colors.white, size: 24),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                border: Border.all(color: AppColors.borderOf(context)),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(26),
                  bottomRight: Radius.circular(26),
                ),
              ),
              child: Column(
                children: [
                  _Dashed(color: AppColors.borderOf(context)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _detail(
                          Icons.calendar_month_rounded,
                          _tr(context, 'التاريخ', 'Date', 'תאריך'),
                          dateStr,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _detail(
                          Icons.access_time_filled_rounded,
                          l10n.time,
                          timeStr,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _detail(
                          widget.isOnline
                              ? Icons.videocam_rounded
                              : Icons.location_on_rounded,
                          l10n.clinicLocation,
                          widget.isOnline
                              ? l10n.onlineConsultation
                              : l10n.o2ClinicMainBranchnfloor4,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detail(IconData icon, String label, String value) {
    final accent = AppColors.primaryAccentOf(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // Payment + coupon
  // ===========================================================================

  Widget _paymentCard() {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Obx(() {
        final currency =
            Get.find<AppConstantsController>().currencySymbol.value;
        final code = discountController.currentValidCode.value;
        final p = _price();

        return Column(
          children: [
            _row(
              _tr(context, 'سعر الكشف', 'Consultation fee', 'עלות ייעוץ'),
              '${_formatNum(p.original)} $currency',
              strike: code != null,
            ),
            if (code != null) ...[
              const SizedBox(height: 10),
              _row(
                code.localizedTitle,
                '-${_formatNum(p.discount)} $currency',
                color: _green,
              ),
            ],
            const SizedBox(height: 14),
            Divider(height: 1, color: AppColors.borderOf(context)),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.totalPayment,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                Text(
                  '${_formatNum(p.finalAmount)} $currency',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _discountSection(),
          ],
        );
      }),
    );
  }

  Widget _row(String label, String value, {bool strike = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color ?? AppColors.textSecondaryOf(context),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            decoration: strike ? TextDecoration.lineThrough : null,
            color: color ??
                (strike
                    ? AppColors.textSecondaryOf(context)
                    : AppColors.textPrimaryOf(context)),
          ),
        ),
      ],
    );
  }

  Widget _discountSection() {
    final accent = AppColors.primaryAccentOf(context);
    final applied = discountController.currentValidCode.value;
    final original = widget.isOnline
        ? widget.doctor.priceForOnline
        : widget.doctor.price;

    if (applied != null) {
      return Container(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: _green.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _green.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: _green, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                applied.code,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                  color: _green,
                ),
              ),
            ),
            IconButton(
              onPressed: () => discountController.removeDiscountCode(),
              icon: const Icon(Icons.close_rounded, size: 20),
              color: AppColors.red,
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () =>
          DiscountInputWidget.show(context, doctorId: widget.doctor.id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.30)),
        ),
        child: Row(
          children: [
            Icon(Icons.local_offer_rounded, color: accent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _tr(
                  context,
                  'هل لديك كوبون خصم؟',
                  'Do you have a discount coupon?',
                  'יש לך קופון הנחה?',
                ),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.arrow_back_ios_new_rounded
                  : Icons.arrow_forward_ios_rounded,
              textDirection: TextDirection.ltr,
              size: 14,
              color: accent,
            ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 10),
    WelcomeDiscountToggleCard(
      serviceType: _welcomeServiceType,
      bookingPrice: original,
      isApplied: _useWelcomeDiscount,
      onToggle: (v) => setState(() => _useWelcomeDiscount = v),
    ),
  ],
);
}

  // ===========================================================================
  // Patient
  // ===========================================================================

  Widget _patientCard() {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);

    return Obx(() {
      final globalAuth = Get.find<GlobalAuthController>();
      final userData = globalAuth.currentUserData.value;
      final currentUser = FirebaseAuth.instance.currentUser;

      String name = l10n.guestPatient;
      String phone = l10n.notLinked;

      if (userData != null) {
        name = NameUtils.fromUserMap(
          userData,
          fallback: currentUser?.displayName ?? l10n.guestPatient,
        );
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

      final initial = name.trim().isEmpty ? '?' : name.trim().characters.first;

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [accent, accent.withValues(alpha: 0.6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Text(
                initial.toUpperCase(),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.phone_rounded,
                        size: 14,
                        color: AppColors.textSecondaryOf(context),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          phone,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  // ===========================================================================
  // Bottom bar
  // ===========================================================================

  Widget _bottomBar() {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: Row(
            children: [
              Obx(() {
                final currency =
                    Get.find<AppConstantsController>().currencySymbol.value;
                final p = _price();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.totalPayment,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_formatNum(p.finalAmount)} $currency',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: accent,
                      ),
                    ),
                  ],
                );
              }),
              const SizedBox(width: 16),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: CommonButton(
                    type: CommonButtonType.primary,
                    backgroundColor: AppColors.primary,
                    borderRadius: BorderRadius.circular(18),
                    isLoading: _isBooking,
                    onPressed: _confirm,
                    icon: Icons.check_circle_outline_rounded,
                    iconSize: 18,
                    text: l10n.confirm,
                    textStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // Booking logic (unchanged behaviour)
  // ===========================================================================

  Future<void> _confirm() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _isBooking = true);
    try {
      final controller = Get.find<AppointmentBookingController>(
        tag: widget.controllerTag,
      );

      controller.selectedDate.value = widget.selectedDate;
      controller.selectedTime.value = widget.selectedTime;

      if (widget.selectedTime.trim().isEmpty) {
        CommonSnackbar.showError(
          title: l10n.error,
          message: l10n.timeIsNotAvailable,
        );
        return;
      }

      final globalAuth = Get.find<GlobalAuthController>();
      final userData = globalAuth.currentUserData.value;
      final currentUser = FirebaseAuth.instance.currentUser;

      String name = l10n.guestPatient;
      String countryCode = "";
      String number = l10n.notLinked;

      if (userData != null) {
        name = NameUtils.fromUserMap(
          userData,
          fallback: currentUser?.displayName ?? l10n.guestPatient,
        );
        if (userData['phone'] != null && userData['phone'] is Map) {
          countryCode = userData['phone']['countryCode']?.toString() ?? "";
          number = userData['phone']['number']?.toString() ?? l10n.notLinked;
        } else if (userData['phoneNumber'] != null) {
          number = userData['phoneNumber'].toString();
        }
      } else if (currentUser != null) {
        name = currentUser.displayName ?? l10n.guestPatient;
        number = currentUser.phoneNumber ?? l10n.notLinked;
      }

      final user = BookingUserInfo(
        userId: currentUser?.uid ?? 'guest',
        name: name,
        countryCode: countryCode,
        number: number,
      );

      Map<String, dynamic>? discountData;
      final code = discountController.currentValidCode.value;
      final type = discountController.discountTypes.firstWhereOrNull(
        (t) => t.id == code?.discountTypeId,
      );
      final price = _price();

      if (code != null && type != null) {
        discountData = {
          "code_id": code.id,
          "code": code.code,
          "type": type.calculationMethod,
          "discount_value": price.discount,
          "original_amount": price.original,
          if (code.doctorId != null) "doctor_id": code.doctorId,
          if (code.doctorName != null) "doctor_name": code.doctorName,
        };
      } else if (_useWelcomeDiscount &&
          price.discount > 0 &&
          Get.isRegistered<WelcomeDiscountController>()) {
        discountData = {
          "code_id": "welcome_discount",
          "code": "WELCOME_DISCOUNT",
          "type": "welcome",
          "discount_value": price.discount,
          "original_amount": price.original,
        };
      }

      final res = await controller.confirmBooking(
        user: user,
        durationMinutes: 30,
        clinicName: "O2 Clinic - Main Branch",
        floor: "4",
        room: "",
        paymentStatus: "pending",
        paymentMethod: "cash",
        currency: Get.find<AppConstantsController>().currencyName.value,
        amountOverride: price.finalAmount,
        appVersion: "8.8",
        discountData: discountData,
        isOnline: widget.isOnline,
      );

      if (!res.success) {
        debugPrint(
          "❌ [ConfirmBookingScreen] Booking unsuccessful: ${res.message}",
        );

        String userMessage = res.message;
        if (userMessage.toLowerCase().contains("failed:") ||
            userMessage.toLowerCase().contains("error") ||
            userMessage.toLowerCase().contains("exception")) {
          userMessage = l10n.couldNotCompleteYourBooking;
        }

        CommonSnackbar.showError(
          title: l10n.bookingFailed,
          message: userMessage,
        );
        return;
      }

      final bookingId = res.bookingId ?? '';
      // Welcome discount redemption and patient/doctor notifications are now
      // executed atomically / post-commit inside createBookingAtomic on the backend.

      O2Nav.to(
        () => BookingSuccessScreen(
          doctor: widget.doctor,
          selectedDate: widget.selectedDate,
          selectedTime: widget.selectedTime,
          bookingId: bookingId,
          isOnline: widget.isOnline,
        ),
        type: O2TransitionType.fadeScale,
      );
    } catch (e, st) {
      debugPrint("❌ [ConfirmBookingScreen] Error: $e");
      debugPrint("❌ [ConfirmBookingScreen] StackTrace: $st");
      CommonSnackbar.showError(
        title: l10n.bookingFailed,
        message: l10n.anUnexpectedErrorOccurred,
      );
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }
}

/// Dashed "ticket" divider.
class _Dashed extends StatelessWidget {
  final Color color;
  const _Dashed({required this.color});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const dash = 6.0;
        const gap = 5.0;
        final count = (c.maxWidth / (dash + gap)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(width: dash, height: 1.5, color: color),
          ),
        );
      },
    );
  }
}

/// Fade + slide-up entrance.
class _Reveal extends StatelessWidget {
  final int delayMs;
  final Widget child;

  const _Reveal({required this.delayMs, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}