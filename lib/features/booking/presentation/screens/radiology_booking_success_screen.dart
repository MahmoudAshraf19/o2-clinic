import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../services/data/models/radiology_category_model.dart';

class RadiologyBookingSuccessScreen extends StatelessWidget {
  final RadiologyCategoryModel service;
  final DateTime selectedDate;
  final String selectedTime;
  final String bookingId;

  const RadiologyBookingSuccessScreen({
    super.key,
    required this.service,
    required this.selectedDate,
    required this.selectedTime,
    required this.bookingId,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    return BkSuccessView(
      title: l10n.bookingConfirmed,
      message: l10n.yourRadiologyAppointmentHasBeen,
      rows: [
        MapEntry(l10n.type, service.getName(lang)),
        MapEntry(l10n.radiologyDepartment, l10n.radiologyDepartment),
        MapEntry(l10n.date, DateFormat('EEEE, d MMM yyyy', lang).format(selectedDate)),
        MapEntry(l10n.time, bkTime(context, selectedTime)),
      ],
      bookingId: bookingId,
      homeLabel: l10n.backToHome,
    );
  }
}
