import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

class UltrasoundSuccessScreen extends StatelessWidget {
  final String bookingId;
  final String time;
  final DateTime date;
  final dynamic model;

  const UltrasoundSuccessScreen({
    super.key,
    required this.bookingId,
    required this.time,
    required this.date,
    required this.model,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    return BkSuccessView(
      title: l10n.imagingConfirmed,
      message: l10n.yourImagingAppointmentHasBeen,
      rows: [
        MapEntry(l10n.type, model.titleForLanguage(lang) as String),
        MapEntry(l10n.date, DateFormat('EEEE, d MMM yyyy', lang).format(date)),
        MapEntry(l10n.time, bkTime(context, time)),
      ],
      bookingId: bookingId,
      homeLabel: l10n.home,
    );
  }
}
