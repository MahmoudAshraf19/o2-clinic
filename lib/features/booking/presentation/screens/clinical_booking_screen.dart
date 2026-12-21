import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/common/widgets/common_avatar.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/features/booking/presentation/controllers/clinical_booking_controller.dart';
import 'package:o2_clinic/features/chat_support/presentation/widgets/support_chat_widgets.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import 'confirm_booking_screen.dart';

String _tr(BuildContext context, String ar, String en, String he) {
  final lang = Localizations.localeOf(context).languageCode;
  if (lang == 'ar') return ar;
  if (lang == 'he') return he;
  return en;
}

class ClinicalBookingScreen extends StatelessWidget {
  final DoctorModel doctor;

  const ClinicalBookingScreen({super.key, required this.doctor});

  static const _green = Color(0xFF22C55E);
  static const _amber = Color(0xFFFFB400);
  static const _red = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(
      AppointmentBookingController(doctor),
      tag: doctor.id,
    );
    final loggedIn = (() { final u = FirebaseAuth.instance.currentUser; return u != null && !u.isAnonymous; })();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: loggedIn
                  ? ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                      children: [
                        _Reveal(delayMs: 0, child: _doctorCard(context)),
                        const SizedBox(height: 26),
                        _Reveal(
                          delayMs: 90,
                          child: _daysSection(context, controller),
                        ),
                        const SizedBox(height: 26),
                        _timeSection(context, controller),
                      ],
                    )
                  : const Center(child: SupportAuthPrompt()),
            ),
            if (loggedIn) _bottomBar(context, controller),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // Header
  // ===========================================================================

  Widget _header(BuildContext context) {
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
                  l10n.booking,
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
                  l10n.selectDateTime,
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
            child: Icon(Icons.event_available_rounded, color: accent, size: 22),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // Doctor card
  // ===========================================================================

  Widget _doctorCard(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final accent = AppColors.primaryAccentOf(context);

    var name = doctor.nameEn;
    if (lang == 'ar' && doctor.nameAr.isNotEmpty) name = doctor.nameAr;
    if (lang == 'he' && doctor.nameHe.isNotEmpty) name = doctor.nameHe;

    var title = doctor.titleEn;
    if (lang == 'ar' && doctor.titleAr.isNotEmpty) title = doctor.titleAr;
    if (lang == 'he' && doctor.titleHe.isNotEmpty) title = doctor.titleHe;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [accent, accent.withValues(alpha: 0.35)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.surfaceOf(context),
              ),
              child: CommonAvatar(
                size: 56,
                imageUrl: doctor.image.trim().isEmpty ? null : doctor.image,
                assetPath: 'assets/images/common/Doctor_avatar.jpg',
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                if (title.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.verified_rounded, color: accent, size: 24),
        ],
      ),
    );
  }

  // ===========================================================================
  // Sections
  // ===========================================================================

  Widget _sectionTitle(
    BuildContext context,
    IconData icon,
    String text,
    String step,
  ) {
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
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
        ),
        Text(
          step,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.textSecondaryOf(context),
          ),
        ),
      ],
    );
  }

  Widget _daysSection(
    BuildContext context,
    AppointmentBookingController controller,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    return Obx(() {
      final selected = controller.selectedDate.value;
      final dates = controller.availableDates;
      final now = DateTime.now();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            context,
            Icons.calendar_month_rounded,
            l10n.availableDays,
            '1/2',
          ),
          const SizedBox(height: 14),
          if (dates.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.event_busy_rounded,
                    color: AppColors.textSecondaryOf(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.noAvailableDatesForThis,
                      style: TextStyle(
                        color: AppColors.textSecondaryOf(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: dates.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) {
                  final date = dates[i];
                  final isSelected = selected == date;
                  final isToday = date.year == now.year &&
                      date.month == now.month &&
                      date.day == now.day;

                  final fg = isSelected
                      ? Colors.white
                      : AppColors.textPrimaryOf(context);
                  final sub = isSelected
                      ? Colors.white.withValues(alpha: 0.8)
                      : AppColors.textSecondaryOf(context);

                  return GestureDetector(
                    onTap: () => controller.selectDate(date),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      width: 70,
                      transform: Matrix4.identity()
                        ..scale(isSelected ? 1.0 : 0.96),
                      transformAlignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: isSelected
                            ? LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  AppColors.primary,
                                  AppColors.primary.withValues(alpha: 0.78),
                                ],
                              )
                            : null,
                        color: isSelected ? null : AppColors.surfaceOf(context),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? Colors.transparent
                              : AppColors.borderOf(context),
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.32,
                                  ),
                                  blurRadius: 16,
                                  offset: const Offset(0, 8),
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            DateFormat('MMM', lang).format(date).toUpperCase(),
                            style: TextStyle(
                              fontSize: 10.5,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w700,
                              color: sub,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${date.day}',
                            style: TextStyle(
                              fontSize: 23,
                              height: 1,
                              fontWeight: FontWeight.w900,
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isToday
                                ? _tr(context, 'اليوم', 'Today', 'היום')
                                : DateFormat('E', lang).format(date),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: sub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      );
    });
  }

  Widget _timeSection(
    BuildContext context,
    AppointmentBookingController controller,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    return Obx(() {
      final date = controller.selectedDate.value;
      if (date == null) return const SizedBox.shrink();

      final booked = controller.bookedCount;
      final max = controller.maxBookings;
      final percent = max == 0 ? 0.0 : (booked / max).clamp(0.0, 1.0);
      final remaining = (max - booked).clamp(0, max);
      final isAvailable = max > 0 ? booked < max : true;

      final timeStr = controller.selectedTime.value ?? '';
      var translatedTime = timeStr;
      if (lang == 'ar') {
        translatedTime =
            translatedTime.replaceAll('AM', 'ص').replaceAll('PM', 'م');
      } else if (lang == 'he') {
        translatedTime = translatedTime
            .replaceAll('AM', 'לפנה״צ')
            .replaceAll('PM', 'אחה״צ');
      }

      final displayDate = DateFormat('EEEE, d MMM yyyy', lang).format(date);
      final statusColor =
          !isAvailable ? _red : (percent < 0.6 ? _green : _amber);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(context, Icons.schedule_rounded, l10n.time, '2/2'),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.06),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: timeStr.trim().isEmpty
                ? Container(
                    key: const ValueKey('empty'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.timer_off_rounded,
                          color: AppColors.textSecondaryOf(context),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _tr(
                              context,
                              'لا يوجد وقت متاح في هذا اليوم.',
                              'No time available for this day.',
                              'אין שעה זמינה ביום זה.',
                            ),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Container(
                    key: ValueKey('$timeStr-$booked-$max'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.primary,
                          AppColors.primary.withValues(alpha: 0.78),
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.28),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.access_time_filled_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    translatedTime,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    displayDate,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white.withValues(
                                        alpha: 0.78,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    isAvailable ? l10n.available : l10n.full,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.capacityStatus,
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.82),
                              ),
                            ),
                            Text(
                              '${(percent * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: percent),
                            duration: const Duration(milliseconds: 700),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) =>
                                LinearProgressIndicator(
                              value: v,
                              minHeight: 7,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.2),
                              valueColor:
                                  const AlwaysStoppedAnimation(Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isAvailable
                              ? _tr(
                                  context,
                                  'متبقي $remaining ${remaining == 1 ? 'مكان' : 'أماكن'}',
                                  '$remaining ${remaining == 1 ? 'spot' : 'spots'} left',
                                  'נותרו $remaining מקומות',
                                )
                              : _tr(
                                  context,
                                  'اكتمل العدد لهذا الموعد',
                                  'This slot is fully booked',
                                  'המועד מלא',
                                ),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      );
    });
  }

  // ===========================================================================
  // Bottom bar
  // ===========================================================================

  Widget _bottomBar(
    BuildContext context,
    AppointmentBookingController controller,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Obx(() {
                final date = controller.selectedDate.value;
                final time = controller.selectedTime.value ?? '';
                if (date == null) return const SizedBox.shrink();

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Icon(Icons.event_rounded, size: 18, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          time.isEmpty
                              ? DateFormat('d MMM yyyy', lang).format(date)
                              : '${DateFormat('d MMM', lang).format(date)}  •  $time',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: CommonButton(
                  onPressed: () {
                    try {
                      final date = controller.selectedDate.value;
                      if (date == null) {
                        CommonSnackbar.showError(
                          title: l10n.selectionRequired,
                          message: l10n.pleaseSelectDateFirst,
                        );
                        return;
                      }

                      final time = controller.selectedTime.value ?? '';
                      if (time.isEmpty) {
                        CommonSnackbar.showError(
                          title: l10n.selectionRequired,
                          message: l10n.pleaseSelectTimeFirst,
                        );
                        return;
                      }

                      final isAvailable = controller.maxBookings > 0
                          ? controller.bookedCount < controller.maxBookings
                          : true;

                      if (!isAvailable) {
                        CommonSnackbar.showError(
                          title: l10n.slotFull,
                          message: l10n.thisSlotHasReachedItsMaximumCapacity,
                        );
                        return;
                      }

                      Get.to(
                        () => ConfirmBookingScreen(
                          doctor: controller.doctor,
                          selectedDate: date,
                          selectedTime: time,
                          controllerTag: controller.doctor.id,
                        ),
                      );
                    } catch (e, st) {
                      debugPrint("❌ [BookingPage] Error: $e");
                      debugPrint("❌ [BookingPage] StackTrace: $st");
                      CommonSnackbar.showError(
                        title: l10n.error,
                        message: l10n.anUnexpectedErrorOccurred,
                      );
                    }
                  },
                  icon: Icons.arrow_forward_rounded,
                  iconSize: 18,
                  text: l10n.bookAppointment,
                  type: CommonButtonType.primary,
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  elevation: 0,
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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