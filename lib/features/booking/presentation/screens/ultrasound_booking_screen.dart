import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/features/chat_support/presentation/widgets/support_chat_widgets.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../controllers/ultrasound_booking_controller.dart';
import '../widgets/Ultrasound/ultrasound_data.dart';
import 'ultrasound_confirm_screen.dart';

class UltrasoundBookingScreen extends StatelessWidget {
  final UltrasoundModel model;

  const UltrasoundBookingScreen({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final controller = Get.put(UltrasoundBookingController());
    controller.setModel(model);

    final loggedIn = (() { final u = FirebaseAuth.instance.currentUser; return u != null && !u.isAnonymous; })();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            BkHeader(
              title: l10n.booking,
              subtitle: l10n.selectDateTime,
              icon: Icons.graphic_eq_rounded,
            ),
            Expanded(
              child: loggedIn
                  ? ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                      children: [
                        BkReveal(
                          child: BkEntityCard(
                            title: model.titleForLanguage(lang),
                            subtitle: l10n.chooseYourPreferredDateAnd,
                            fallbackIcon: Icons.graphic_eq_rounded,
                          ),
                        ),
                        const SizedBox(height: 26),
                        BkSectionTitle(Icons.calendar_month_rounded,
                            l10n.availableDays,
                            step: '1/2'),
                        const SizedBox(height: 14),
                        _days(controller, context),
                        const SizedBox(height: 26),
                        BkSectionTitle(
                            Icons.schedule_rounded, l10n.timeSlots,
                            step: '2/2'),
                        const SizedBox(height: 14),
                        _slots(controller, context),
                      ],
                    )
                  : const Center(child: SupportAuthPrompt()),
            ),
            if (loggedIn)
              Obx(
                () => BkBookBar(
                  time: controller.selectedSlot.value?.time,
                  buttonText: l10n.continueBooking,
                  onPressed: () => _continue(controller, context),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _days(UltrasoundBookingController c, BuildContext context) {
    return Obx(() {
      final selected = c.selectedDay.value;
      return SizedBox(
        height: 84,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: c.days.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            final day = c.days[i];
            return BkDayTile(
              big: _localizeDayName(day.day, context),
              bigSize: 14,
              width: 88,
              selected: selected == day,
              onTap: () => c.selectDay(i),
            );
          },
        ),
      );
    });
  }

  String _localizeDayName(String day, BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final lower = day.toLowerCase();
    if (lower.contains('mon')) return l.monday;
    if (lower.contains('tue')) return l.tuesday;
    if (lower.contains('wed')) return l.wednesday;
    if (lower.contains('thu')) return l.thursday;
    if (lower.contains('fri')) return l.friday;
    if (lower.contains('sat')) return l.saturday;
    if (lower.contains('sun')) return l.sunday;
    return day;
  }

  Widget _slots(UltrasoundBookingController c, BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Obx(() {
      final day = c.selectedDay.value;
      if (day == null) {
        return BkEmptyNote(
          icon: Icons.touch_app_rounded,
          text: l10n.pleaseSelectDateFirst,
        );
      }

      final selectedIdx = c.selectedSlotIndex.value;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: List.generate(day.slots.length, (i) {
          final slot = day.slots[i];
          return BkSlotChip(
            label: bkTime(context, slot.time),
            sub: slot.isFull
                ? l10n.full
                : '${slot.remainingSlots} ${l10n.available}',
            selected: selectedIdx == i,
            disabled: slot.isFull,
            onTap: () => c.selectSlot(i),
          );
        }),
      );
    });
  }

  void _continue(UltrasoundBookingController c, BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (!c.canContinue()) {
      CommonSnackbar.showError(
        title: l10n.error,
        message: l10n.selectionRequired,
      );
      return;
    }

    Get.to(
      () => UltrasoundConfirmScreen(
        model: model,
        date: DateTime.now(),
        time: c.selectedSlot.value!.time,
      ),
    );
  }
}
