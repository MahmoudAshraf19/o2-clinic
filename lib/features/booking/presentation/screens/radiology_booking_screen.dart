import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/features/chat_support/presentation/widgets/support_chat_widgets.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../services/data/models/radiology_category_model.dart';
import '../controllers/radiology_booking_controller.dart';
import 'radiology_confirm_booking_screen.dart';

class RadiologyBookingScreen extends StatelessWidget {
  final RadiologyCategoryModel service;

  const RadiologyBookingScreen({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final controller = Get.put(
      RadiologyAppointmentBookingController(service),
      tag: service.id,
    );
    final loggedIn = (() { final u = FirebaseAuth.instance.currentUser; return u != null && !u.isAnonymous; })();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            BkHeader(
              title: l10n.booking,
              subtitle: l10n.selectDateTime,
              icon: Icons.monitor_heart_outlined,
            ),
            Expanded(
              child: loggedIn
                  ? ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                      children: [
                        BkReveal(
                          child: BkEntityCard(
                            title: service.getName(lang),
                            subtitle: l10n.radiologyDepartment,
                            imageUrl: service.image,
                            fallbackIcon: Icons.monitor_heart_outlined,
                          ),
                        ),
                        const SizedBox(height: 26),
                        Obx(
                          () => BkScheduleSection(
                            selectedDate: controller.selectedDate.value,
                            dates: controller.availableDates.toList(),
                            onDate: controller.selectDate,
                            times: controller.availableTimes.toList(),
                            selectedTime: controller.selectedTime.value,
                            disabledTimes: Set<String>.from(controller.fullTimes),
                            onTime: controller.selectTime,
                          ),
                        ),
                      ],
                    )
                  : const Center(child: SupportAuthPrompt()),
            ),
            if (loggedIn)
              Obx(
                () => BkBookBar(
                  date: controller.selectedDate.value,
                  time: controller.selectedTime.value,
                  buttonText: l10n.bookAppointment,
                  onPressed: () => _submit(context, controller),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit(
    BuildContext context,
    RadiologyAppointmentBookingController controller,
  ) async {
    final l10n = AppLocalizations.of(context)!;

    final date = controller.selectedDate.value;
    if (date == null) {
      CommonSnackbar.showError(
        title: l10n.selectionRequired,
        message: l10n.pleaseSelectDateFirst,
      );
      return;
    }

    final time = controller.selectedTime.value;
    if (time.isEmpty) {
      CommonSnackbar.showError(
        title: l10n.selectionRequired,
        message: l10n.pleaseSelectTimeFirst,
      );
      return;
    }

    Get.dialog(
      const Center(child: CommonLoadingIndicator(color: AppColors.primary)),
      barrierDismissible: false,
    );

    final result = await controller.createPendingBooking();

    Get.back(); // close loading

    if (result.success && result.bookingId != null) {
      Get.to(
        () => RadiologyConfirmBookingScreen(
          service: controller.service,
          selectedDate: date,
          selectedTime: time,
          controllerTag: controller.service.id,
          bookingId: result.bookingId!,
        ),
      );
    } else {
      CommonSnackbar.showError(title: l10n.error, message: result.message);
    }
  }
}
