import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/features/chat_support/presentation/widgets/support_chat_widgets.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../controllers/imaging_booking_controller.dart';
import 'imaging_confirm_screen.dart';

class ImagingBookingScreen extends StatelessWidget {
  final String title;
  final String? controllerTag;

  const ImagingBookingScreen({
    super.key,
    required this.title,
    this.controllerTag,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tag =
        controllerTag ?? DateTime.now().millisecondsSinceEpoch.toString();

    final controller = Get.put(ImagingBookingController(), tag: tag);
    controller.loadSchedule(title: title);

    final loggedIn = (() { final u = FirebaseAuth.instance.currentUser; return u != null && !u.isAnonymous; })();
    final isCT = title == 'CT Scan';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            BkHeader(
              title: l10n.booking,
              subtitle: l10n.selectDateTime,
              icon: isCT
                  ? Icons.monitor_heart_outlined
                  : Icons.medical_services_outlined,
            ),
            Expanded(
              child: loggedIn
                  ? ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                      children: [
                        BkReveal(
                          child: BkEntityCard(
                            title: title,
                            subtitle: l10n.chooseYourPreferredDateAnd,
                            fallbackIcon: isCT
                                ? Icons.monitor_heart_outlined
                                : Icons.medical_services_outlined,
                          ),
                        ),
                        const SizedBox(height: 26),
                        Obx(() {
                          if (controller.isLoading.value) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 40),
                              child: Center(child: CommonLoadingIndicator()),
                            );
                          }

                          final days = controller.days.toList();
                          final slots = controller.slots.toList();
                          final selDay = controller.selectedDay.value;
                          final selSlot = controller.selectedSlot.value;

                          return BkScheduleSection(
                            selectedDate: selDay?.date,
                            dates: days.map<DateTime>((d) => d.date).toList(),
                            onDate: (date) => controller.selectDay(
                              days.firstWhere((d) => d.date == date),
                            ),
                            times: slots.map<String>((s) => s.time).toList(),
                            selectedTime: selSlot?.time,
                            onTime: (t) => controller.selectSlot(
                              slots.firstWhere((s) => s.time == t),
                            ),
                          );
                        }),
                      ],
                    )
                  : const Center(child: SupportAuthPrompt()),
            ),
            if (loggedIn)
              Obx(
                () => BkBookBar(
                  date: controller.selectedDay.value?.date,
                  time: controller.selectedSlot.value?.time,
                  buttonText: l10n.continueBooking,
                  onPressed: () => _continue(context, controller, tag),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _continue(
    BuildContext context,
    ImagingBookingController controller,
    String tag,
  ) {
    final l10n = AppLocalizations.of(context)!;

    if (controller.selectedDay.value == null) {
      CommonSnackbar.showError(
        title: l10n.error,
        message: l10n.pleaseSelectDateFirst,
      );
      return;
    }
    if (controller.selectedSlot.value == null) {
      CommonSnackbar.showError(
        title: l10n.error,
        message: l10n.pleaseSelectTimeFirst,
      );
      return;
    }

    final args = Get.arguments as Map<String, dynamic>? ?? {};
    final totalPrice = (args['totalPrice'] as num?)?.toDouble() ?? 0.0;

    Get.to(
      () => ImagingConfirmScreen(
        imagingType: title,
        selectedDate: controller.selectedDay.value!.date,
        selectedTime: controller.selectedSlot.value!.time,
        controllerTag: tag,
        totalPrice: totalPrice,
      ),
    );
  }
}
