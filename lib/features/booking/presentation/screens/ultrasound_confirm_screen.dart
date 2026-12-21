// ignore_for_file: use_build_context_synchronously
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
import '../widgets/Ultrasound/ultrasound_data.dart';
import 'ultrasound_success_screen.dart';

class UltrasoundConfirmScreen extends StatefulWidget {
  final UltrasoundModel model;
  final DateTime date;
  final String time;

  const UltrasoundConfirmScreen({
    super.key,
    required this.model,
    required this.date,
    required this.time,
  });

  @override
  State<UltrasoundConfirmScreen> createState() =>
      _UltrasoundConfirmScreenState();
}

class _UltrasoundConfirmScreenState extends State<UltrasoundConfirmScreen> {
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
                        icon: Icons.graphic_eq_rounded,
                        onDark: true,
                      ),
                      eyebrow: l10n.type,
                      title: widget.model.titleForLanguage(lang),
                      details: [
                        BkDetail(
                            Icons.calendar_month_rounded,
                            l10n.date,
                            DateFormat('EEEE, d MMM yyyy', lang)
                                .format(widget.date)),
                        BkDetail(Icons.access_time_filled_rounded, l10n.time,
                            bkTime(context, widget.time)),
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
                      price: bkCalcPrice(widget.model.price, discountController),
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
              final p = bkCalcPrice(widget.model.price, discountController);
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
      final price = bkCalcPrice(widget.model.price, discountController);
      final discountData = bkDiscountData(discountController, price);

      final currentUser = FirebaseAuth.instance.currentUser;
      final bookingRes = await BookingsFirestoreService().createImagingBooking(
        user: BookingUserInfo(
          userId: currentUser?.uid ?? 'guest',
          name: currentUser?.displayName ?? 'Guest Patient',
          countryCode: '',
          number: currentUser?.phoneNumber ?? '',
        ),
        categoryId: widget.model.title,
        subcategoryId: '',
        nameEn: widget.model.title,
        nameAr: widget.model.title,
        selectedDate: widget.date,
        selectedTime: widget.time,
        amount: price.finalAmount,
        discountData: discountData,
      );

      if (bookingRes.success) {
        Get.offAll(
          () => UltrasoundSuccessScreen(
            model: widget.model,
            date: widget.date,
            time: widget.time,
            bookingId: bookingRes.bookingId ??
                'ULS_${DateTime.now().millisecondsSinceEpoch % 10000}',
          ),
        );
      } else {
        CommonSnackbar.showError(
            title: l10n.bookingFailed, message: bookingRes.message);
      }
    } catch (e) {
      debugPrint('❌ [UltrasoundConfirmScreen] $e');
      CommonSnackbar.showError(
        title: l10n.bookingFailed,
        message: l10n.anUnexpectedErrorOccurred,
      );
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }
}
