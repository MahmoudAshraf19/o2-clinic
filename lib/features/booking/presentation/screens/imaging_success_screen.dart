import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

class ImagingSuccessScreen extends StatelessWidget {
  final String imagingType;
  final DateTime selectedDate;
  final String selectedTime;
  final String bookingId;

  const ImagingSuccessScreen({
    super.key,
    required this.imagingType,
    required this.selectedDate,
    required this.selectedTime,
    required this.bookingId,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    return BkSuccessView(
      title: l10n.imagingConfirmed,
      message: l10n.yourImagingAppointmentHasBeen,
      rows: [
        MapEntry(l10n.type, imagingType),
        MapEntry(l10n.date, DateFormat('EEEE, d MMM yyyy', lang).format(selectedDate)),
        MapEntry(l10n.time, bkTime(context, selectedTime)),
      ],
      bookingId: bookingId,
      homeLabel: l10n.home,
    );
  }
}
