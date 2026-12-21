import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../booking/presentation/screens/confirm_booking_screen.dart';
import '../controllers/clinical_booking_controller.dart';

class OnlineConsultationBookingScreen extends StatefulWidget {
  final DoctorModel doctor;

  const OnlineConsultationBookingScreen({super.key, required this.doctor});

  @override
  State<OnlineConsultationBookingScreen> createState() =>
      _OnlineConsultationBookingScreenState();
}

class _OnlineConsultationBookingScreenState
    extends State<OnlineConsultationBookingScreen> {
  DateTime? selectedDate;
  String? selectedTime;
  final List<DateTime> availableDates = [];

  @override
  void initState() {
    super.initState();
    _calculateAvailableDates();
  }

  void _calculateAvailableDates() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final allowedDays = widget.doctor.availabilityDayOnline.keys
        .map((d) => d.toLowerCase())
        .toList();

    for (int i = 0; i < 30; i++) {
      final date = today.add(Duration(days: i));
      final dayName = DateFormat('EEEE', 'en').format(date).toLowerCase();
      if (allowedDays.contains(dayName)) availableDates.add(date);
    }
  }

  List<String> _getAvailableTimeSlots(DateTime date) {
    final dayName = DateFormat('EEEE', 'en').format(date).toLowerCase();
    final daySchedules = widget.doctor.availabilityDayOnline[dayName];
    if (daySchedules == null || daySchedules.isEmpty) return [];

    final slots = <String>[];
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;

    for (var s in daySchedules) {
      final from = int.tryParse(s['from'] ?? '');
      final to = int.tryParse(s['to'] ?? '');
      if (from == null || to == null || to <= from) continue;

      for (int i = from; i < to; i++) {
        final endHour24 = i + 1;

        // Hide slots that already ended today.
        if (isToday &&
            (endHour24 < now.hour ||
                (endHour24 == now.hour && now.minute > 0))) {
          continue;
        }

        final startHour = i > 12 ? i - 12 : (i == 0 ? 12 : i);
        final endHour = endHour24 > 12
            ? endHour24 - 12
            : (endHour24 == 0 ? 12 : endHour24);
        final startAmPm = i >= 12 ? 'PM' : 'AM';
        final endAmPm = endHour24 >= 12 && endHour24 < 24 ? 'PM' : 'AM';

        slots.add('$startHour:00 $startAmPm - $endHour:00 $endAmPm');
      }
    }
    return slots;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final d = widget.doctor;

    var name = d.nameEn;
    if (lang == 'ar' && d.nameAr.isNotEmpty) name = d.nameAr;
    if (lang == 'he' && d.nameHe.isNotEmpty) name = d.nameHe;
    var title = d.titleEn;
    if (lang == 'ar' && d.titleAr.isNotEmpty) title = d.titleAr;
    if (lang == 'he' && d.titleHe.isNotEmpty) title = d.titleHe;

    final ready = selectedDate != null && selectedTime != null;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            BkHeader(
              title: l10n.onlineConsultation,
              subtitle: l10n.selectDateTime,
              icon: Icons.videocam_rounded,
            ),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                children: [
                  BkReveal(
                    child: BkEntityCard(
                      title: name,
                      subtitle: title,
                      imageUrl: d.image,
                    ),
                  ),
                  const SizedBox(height: 16),
                  BkAlert(
                    icon: Icons.info_rounded,
                    color: AppColors.amber,
                    text: l10n.mustContactDoctorWarning,
                  ),
                  const SizedBox(height: 26),
                  BkScheduleSection(
                    selectedDate: selectedDate,
                    dates: availableDates,
                    onDate: (date) => setState(() {
                      selectedDate = date;
                      selectedTime = null;
                    }),
                    times: selectedDate == null
                        ? const []
                        : _getAvailableTimeSlots(selectedDate!),
                    selectedTime: selectedTime,
                    onTime: (t) => setState(() => selectedTime = t),
                    noDatesText: bkTr(
                      context,
                      'لا توجد مواعيد أونلاين متاحة حاليًا',
                      'No online schedules available',
                      'אין מועדים מקוונים זמינים',
                    ),
                  ),
                ],
              ),
            ),
            BkBookBar(
              date: selectedDate,
              time: selectedTime,
              buttonText: l10n.bookAppointment,
              onPressed: ready ? _processBooking : null,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processBooking() async {
    final l10n = AppLocalizations.of(context)!;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      CommonSnackbar.showError(
        title: l10n.error,
        message: bkTr(context, 'يرجى تسجيل الدخول أولاً',
            'Please login first', 'נא להתחבר תחילה'),
      );
      return;
    }

    final tag = 'online_${widget.doctor.id}';
    if (!Get.isRegistered<AppointmentBookingController>(tag: tag)) {
      Get.put(AppointmentBookingController(widget.doctor), tag: tag);
    }

    O2Nav.to(
      () => ConfirmBookingScreen(
        doctor: widget.doctor,
        selectedDate: selectedDate!,
        selectedTime: selectedTime!,
        controllerTag: tag,
        isOnline: true,
      ),
      type: O2TransitionType.sharedAxisHorizontal,
    );
  }
}
