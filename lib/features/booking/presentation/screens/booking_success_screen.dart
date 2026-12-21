import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

class BookingSuccessScreen extends StatelessWidget {
  final DoctorModel doctor;
  final DateTime selectedDate;
  final String selectedTime;
  final String bookingId;
  final bool isOnline;

  const BookingSuccessScreen({
    super.key,
    required this.doctor,
    required this.selectedDate,
    required this.selectedTime,
    required this.bookingId,
    this.isOnline = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    var name = doctor.nameEn;
    if (lang == 'ar' && doctor.nameAr.isNotEmpty) name = doctor.nameAr;
    if (lang == 'he' && doctor.nameHe.isNotEmpty) name = doctor.nameHe;
    var title = doctor.titleEn;
    if (lang == 'ar' && doctor.titleAr.isNotEmpty) title = doctor.titleAr;
    if (lang == 'he' && doctor.titleHe.isNotEmpty) title = doctor.titleHe;

    return BkSuccessView(
      pending: isOnline,
      title: isOnline ? l10n.pending : l10n.bookingConfirmed,
      message: isOnline
          ? l10n.mustContactDoctorWarning
          : l10n.yourAppointmentHasBeenScheduled,
      rows: [
        MapEntry(l10n.doctor, name),
        if (title.isNotEmpty) MapEntry(l10n.specialty, title),
        MapEntry(l10n.date,
            DateFormat('EEEE, d MMM yyyy', lang).format(selectedDate)),
        MapEntry(l10n.time, bkTime(context, selectedTime)),
      ],
      bookingId: bookingId,
      homeLabel: l10n.backToHome,
    );
  }
}
