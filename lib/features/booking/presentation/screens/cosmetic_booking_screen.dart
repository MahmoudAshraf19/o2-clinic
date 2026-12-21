import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/features/chat_support/presentation/widgets/support_chat_widgets.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../services/data/models/cosmetic_category_model.dart';
import '../controllers/cosmetic_booking_controller.dart';
import 'cosmetic_confirm_screen.dart';

class CosmeticBookingScreen extends StatelessWidget {
  final CosmeticCategoryModel model;

  const CosmeticBookingScreen({super.key, required this.model});

  bool get _isDirect =>
      model.id == 'Sleep_study' || model.id == 'pulmonary_function';

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final controller = Get.put(
      CosmeticAppointmentBookingController(model),
      tag: model.id,
    );
    final loggedIn = (() { final u = FirebaseAuth.instance.currentUser; return u != null && !u.isAnonymous; })();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            BkHeader(
              title: bkTr(context, 'الحجز', 'Booking', 'הזמנה'),
              subtitle: bkTr(context, 'حدد التاريخ والوقت',
                  'Select Date & Time', 'בחר תאריך ושעה'),
              icon: Icons.spa_rounded,
            ),
            Expanded(
              child: loggedIn
                  ? ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                      children: [
                        BkReveal(
                          child: BkEntityCard(
                            title: model.getName(lang),
                            subtitle: _isDirect
                                ? bkTr(context, 'خدمات مباشرة',
                                    'Direct Services', 'שירותים ישירים')
                                : bkTr(context, 'قسم التجميل',
                                    'Cosmetic Department', 'מחלקת קוסמטיקה'),
                            imageUrl: model.image,
                            fallbackIcon: model.getBadgeIcon(),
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
                            noDatesText: bkTr(context, 'لا توجد أيام متاحة',
                                'No available dates', 'אין תאריכים פנויים'),
                            noTimesText: bkTr(context, 'لا توجد مواعيد متاحة.',
                                'No available time slots.', 'אין זמנים פנויים.'),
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
                  buttonText: bkTr(
                      context, 'احجز الموعد', 'Book Appointment', 'הזמן תור'),
                  onPressed: () => _submit(context, controller),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _submit(
    BuildContext context,
    CosmeticAppointmentBookingController controller,
  ) {
    final title =
        bkTr(context, 'مطلوب الاختيار', 'Selection Required', 'נדרשת בחירה');

    final date = controller.selectedDate.value;
    if (date == null) {
      CommonSnackbar.showError(
        title: title,
        message: bkTr(context, 'الرجاء تحديد التاريخ أولا',
            'Please select a date first', 'נא לבחור תאריך תחילה'),
      );
      return;
    }

    final time = controller.selectedTime.value;
    if (time.isEmpty) {
      CommonSnackbar.showError(
        title: title,
        message: bkTr(context, 'الرجاء تحديد الوقت أولا',
            'Please select a time first', 'נא לבחור זמן תחילה'),
      );
      return;
    }

    Get.to(
      () => CosmeticConfirmScreen(
        model: controller.service,
        selectedDate: date,
        selectedTime: time,
        controllerTag: controller.service.id,
        totalPrice: double.tryParse(controller.service.price) ?? 0.0,
      ),
    );
  }
}
