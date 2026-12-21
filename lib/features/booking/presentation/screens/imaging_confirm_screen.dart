import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/common/controllers/app_constants_controller.dart';
import 'package:o2_clinic/common/controllers/global_auth_controller.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/features/booking/data/models/booking_request_models.dart';
import 'package:o2_clinic/features/booking/data/services/fs_bookings_firestore_service.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../discounts/presentation/controllers/discount_controller.dart';
import '../../../discounts/presentation/widgets/discount_input_widget.dart';
import '../controllers/imaging_booking_controller.dart';
import 'imaging_success_screen.dart';

class ImagingConfirmScreen extends StatefulWidget {
  final String imagingType;
  final DateTime selectedDate;
  final String selectedTime;
  final String controllerTag;
  final double totalPrice;

  const ImagingConfirmScreen({
    super.key,
    required this.imagingType,
    required this.selectedDate,
    required this.selectedTime,
    required this.controllerTag,
    required this.totalPrice,
  });

  @override
  State<ImagingConfirmScreen> createState() => _ImagingConfirmScreenState();
}

class _ImagingConfirmScreenState extends State<ImagingConfirmScreen> {
  bool _isBooking = false;
  final DiscountController discountController = Get.put(DiscountController());

  @override
  void dispose() {
    discountController.removeDiscountCode();
    super.dispose();
  }

  String get _currency =>
      Get.find<AppConstantsController>().currencySymbol.value;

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
                      leading: const BkRingAvatar(
                        icon: Icons.medical_services_rounded,
                        onDark: true,
                      ),
                      eyebrow: l10n.type,
                      title: widget.imagingType,
                      details: [
                        BkDetail(
                            Icons.calendar_month_rounded,
                            l10n.date,
                            DateFormat('EEEE, d MMM yyyy', lang)
                                .format(widget.selectedDate)),
                        BkDetail(Icons.access_time_filled_rounded, l10n.time,
                            bkTime(context, widget.selectedTime)),
                        BkDetail(Icons.location_on_rounded, l10n.clinicLocation,
                            l10n.o2ImagingCenterDowntownHubn124),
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
                      currency: _currency,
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
                totalText: '${bkNum(p.finalAmount)} $_currency',
                buttonText: l10n.confirm,
                loading: _isBooking,
                onPressed: _isBooking ? null : _confirm,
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

      var name = data?['name'] ??
          data?['first_name'] ??
          user?.displayName ??
          l10n.guestPatient;
      var phone = user?.phoneNumber ?? l10n.notLinked;
      if (data != null) {
        if (data['phone'] is Map) {
          phone = data['phone']['full'] ?? data['phone']['number'] ?? phone;
        } else if (data['phoneNumber'] != null) {
          phone = data['phoneNumber'].toString();
        }
      }
      return BkPatientCard(name: name.toString(), contact: phone.toString());
    });
  }

  Future<void> _confirm() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _isBooking = true);
    try {
      final controller = Get.find<ImagingBookingController>(
        tag: widget.controllerTag,
      );

      final result = controller.handleBooking();
      if (!result.success) {
        CommonSnackbar.showError(title: l10n.error, message: result.message);
        return;
      }

      final price = bkCalcPrice(widget.totalPrice, discountController);
      final discountData = bkDiscountData(discountController, price);

      final currentUser = FirebaseAuth.instance.currentUser;
      final bookingRes = await BookingsFirestoreService().createImagingBooking(
        user: BookingUserInfo(
          userId: currentUser?.uid ?? 'guest',
          name: currentUser?.displayName ?? 'Guest Patient',
          countryCode: '',
          number: currentUser?.phoneNumber ?? '',
        ),
        categoryId: widget.imagingType,
        subcategoryId: '',
        nameEn: widget.imagingType,
        nameAr: widget.imagingType,
        selectedDate: widget.selectedDate,
        selectedTime: widget.selectedTime,
        amount: price.finalAmount,
        discountData: discountData,
      );

      if (bookingRes.success) {
        O2Nav.to(
          () => ImagingSuccessScreen(
            imagingType: widget.imagingType,
            selectedDate: widget.selectedDate,
            selectedTime: widget.selectedTime,
            bookingId: bookingRes.bookingId ?? _generateBookingId(),
          ),
          type: O2TransitionType.fadeScale,
        );
      } else {
        CommonSnackbar.showError(
            title: l10n.bookingFailed, message: bookingRes.message);
      }
    } catch (e) {
      debugPrint('❌ [ImagingConfirmScreen] $e');
      CommonSnackbar.showError(
        title: l10n.bookingFailed,
        message: l10n.anUnexpectedErrorOccurred,
      );
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }

  String _generateBookingId() =>
      'IMG_${DateTime.now().millisecondsSinceEpoch % 10000}';
}
