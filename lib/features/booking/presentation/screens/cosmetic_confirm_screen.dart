import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/common/app_constants.dart';
import 'package:o2_clinic/common/controllers/global_auth_controller.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/common/controllers/global_auth_controller.dart';
import 'package:o2_clinic/core/utils/name_utils.dart';
import 'package:o2_clinic/features/booking/data/models/booking_request_models.dart';
import 'package:o2_clinic/features/booking/data/services/fs_bookings_firestore_service.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../discounts/presentation/controllers/discount_controller.dart';
import '../../../discounts/presentation/widgets/discount_input_widget.dart';
import '../../../services/data/models/cosmetic_category_model.dart';
import '../controllers/cosmetic_booking_controller.dart';
import 'cosmetic_success_screen.dart';

class CosmeticConfirmScreen extends StatefulWidget {
  final CosmeticCategoryModel model;
  final DateTime selectedDate;
  final String selectedTime;
  final String controllerTag;
  final double totalPrice;

  const CosmeticConfirmScreen({
    super.key,
    required this.model,
    required this.selectedDate,
    required this.selectedTime,
    required this.controllerTag,
    required this.totalPrice,
  });

  @override
  State<CosmeticConfirmScreen> createState() => _CosmeticConfirmScreenState();
}

class _CosmeticConfirmScreenState extends State<CosmeticConfirmScreen> {
  bool _isBooking = false;
  final DiscountController discountController = Get.put(DiscountController());

  bool get _isDirect =>
      widget.model.id == 'Sleep_study' ||
      widget.model.id == 'pulmonary_function';

  @override
  void dispose() {
    discountController.removeDiscountCode();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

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
                  BkReveal(
                    child: BkTicketCard(
                      leading: BkRingAvatar(
                        imageUrl: widget.model.image,
                        icon: widget.model.getBadgeIcon(),
                        onDark: true,
                      ),
                      eyebrow: bkTr(context, 'الخدمة', 'Service', 'שירות'),
                      title: widget.model.getName(lang),
                      subtitle: _isDirect
                          ? bkTr(context, 'خدمات مباشرة', 'Direct Services',
                              'שירותים ישירים')
                          : bkTr(context, 'قسم التجميل', 'Cosmetic Department',
                              'מחלקת קוסמטיקה'),
                      details: [
                        BkDetail(
                            Icons.calendar_month_rounded,
                            l10n.date,
                            DateFormat('EEEE, d MMM yyyy', lang)
                                .format(widget.selectedDate)),
                        BkDetail(Icons.access_time_filled_rounded, l10n.time,
                            bkTime(context, widget.selectedTime)),
                        BkDetail(
                            Icons.location_on_rounded,
                            l10n.clinicLocation,
                            bkTr(context, 'مقر o2 clinic',
                                'O2 Clinic Headquarters', 'מטה o2 clinic')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  BkSectionTitle(Icons.receipt_long_rounded, l10n.paymentSummary),
                  const SizedBox(height: 12),
                  Obx(() {
                    final code = discountController.currentValidCode.value;
                    return BkPaymentCard(
                      price: bkCalcPrice(widget.totalPrice, discountController),
                      currency: AppConstants.currencySymbol,
                      originalLabel:
                          bkTr(context, 'سعر الخدمة', 'Service fee', 'עלות השירות'),
                      totalLabel: l10n.totalPayment,
                      discountTitle: code?.localizedTitle,
                      footer: BkDiscountSection(
                        appliedCode: code?.code,
                        onApply: () => DiscountInputWidget.show(context),
                        onRemove: discountController.removeDiscountCode,
                      ),
                    );
                  }),
                  const SizedBox(height: 22),
                  BkSectionTitle(Icons.person_rounded, l10n.patientInfo),
                  const SizedBox(height: 12),
                  _patient(l10n),
                ],
              ),
            ),
            Obx(() {
              final p = bkCalcPrice(widget.totalPrice, discountController);
              return BkConfirmBar(
                totalLabel: l10n.totalPayment,
                totalText:
                    '${bkNum(p.finalAmount)} ${AppConstants.currencySymbol}',
                buttonText: l10n.confirm,
                loading: _isBooking,
                onPressed: _isBooking ? null : _confirmBooking,
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _patient(AppLocalizations l10n) {
    return Obx(() {
      final auth = Get.isRegistered<GlobalAuthController>()
          ? Get.find<GlobalAuthController>()
          : null;
      final data = auth?.currentUserData.value;
      final user = FirebaseAuth.instance.currentUser;

      String name = user?.displayName ?? l10n.guestPatient;
      String contact = user?.phoneNumber ?? user?.email ?? l10n.notLinked;

      if (data != null) {
        name = (data['name'] ??
                data['first_name'] ??
                user?.displayName ??
                l10n.guestPatient)
            .toString();
        final contactMap = data['contact'] as Map<String, dynamic>?;
        final phoneMap = data['phone'] as Map<String, dynamic>?;
        contact = (contactMap?['phone'] ??
                phoneMap?['full_phone'] ??
                user?.email ??
                l10n.notLinked)
            .toString();
      }
      return BkPatientCard(name: name, contact: contact);
    });
  }

  Future<void> _confirmBooking() async {
    final l10n = AppLocalizations.of(context)!;
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      CommonSnackbar.showError(
        title: l10n.error,
        message: bkTr(context, 'يجب تسجيل الدخول', 'Please log in first',
            'נא להתחבר תחילה'),
      );
      return;
    }

    if (_isBooking) return;
    setState(() => _isBooking = true);

    try {
      final price = bkCalcPrice(widget.totalPrice, discountController);
      final discountData = bkDiscountData(discountController, price);
      final userData = Get.isRegistered<GlobalAuthController>()
          ? Get.find<GlobalAuthController>().currentUserData.value
          : null;
      final phoneMap = userData?['phone'] is Map
          ? Map<String, dynamic>.from(userData!['phone'] as Map)
          : null;

      final bookingUser = BookingUserInfo(
        userId: user.uid,
        name: NameUtils.fromUserMap(
          userData,
          fallback: user.displayName ?? 'Patient',
        ),
        countryCode: phoneMap?['country_code']?.toString() ??
            phoneMap?['countryCode']?.toString() ??
            '',
        number: phoneMap?['number']?.toString() ?? user.phoneNumber ?? '',
      );

      final BookingResult bookingRes = _isDirect
          ? await BookingsFirestoreService().createDirectBooking(
              user: bookingUser,
              serviceId: widget.model.id,
              nameEn: widget.model.getName('en'),
              nameAr: widget.model.getName('ar'),
              selectedDate: widget.selectedDate,
              selectedTime: widget.selectedTime,
              amount: price.finalAmount,
              discountData: discountData,
            )
          : await BookingsFirestoreService().createCosmeticBooking(
              user: bookingUser,
              cosmeticId: widget.model.id,
              nameEn: widget.model.getName('en'),
              nameAr: widget.model.getName('ar'),
              selectedDate: widget.selectedDate,
              selectedTime: widget.selectedTime,
              amount: price.finalAmount,
              discountData: discountData,
            );

      if (bookingRes.success) {
        if (Get.isRegistered<CosmeticAppointmentBookingController>(
            tag: widget.controllerTag)) {
          Get.delete<CosmeticAppointmentBookingController>(
              tag: widget.controllerTag);
        }

        O2Nav.off(
          () => CosmeticSuccessScreen(
            model: widget.model,
            selectedDate: widget.selectedDate,
            selectedTime: widget.selectedTime,
            bookingId: bookingRes.bookingId ?? 'Unknown',
          ),
          type: O2TransitionType.fadeScale,
        );
      } else {
        CommonSnackbar.showError(
            title: l10n.bookingFailed, message: bookingRes.message);
      }
    } catch (e) {
      debugPrint('❌ [CosmeticConfirmScreen] $e');
      CommonSnackbar.showError(
        title: l10n.bookingFailed,
        message: l10n.anUnexpectedErrorOccurred,
      );
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }
}
