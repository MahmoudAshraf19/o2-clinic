import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../services/data/models/cosmetic_category_model.dart';

class CosmeticSuccessScreen extends StatelessWidget {
  final CosmeticCategoryModel model;
  final DateTime selectedDate;
  final String selectedTime;
  final String bookingId;

  const CosmeticSuccessScreen({
    super.key,
    required this.model,
    required this.selectedDate,
    required this.selectedTime,
    required this.bookingId,
  });

  bool get _isDirect =>
      model.id == 'Sleep_study' || model.id == 'pulmonary_function';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    return BkSuccessView(
      title: _isDirect
          ? bkTr(context, 'تم تأكيد الحجز!', 'Booking Confirmed!', 'ההזמנה אושרה!')
          : bkTr(context, 'تم تأكيد الحجز التجميلي!', 'Cosmetic Confirmed!',
              'הזמנה קוסמטית אושרה!'),
      message: _isDirect
          ? bkTr(
              context,
              'تم تحديد موعدك بنجاح.',
              'Your appointment has been scheduled successfully.',
              'התור שלך נקבע בהצלחה.',
            )
          : bkTr(
              context,
              'تم تحديد موعدك التجميلي بنجاح.',
              'Your cosmetic appointment has been scheduled successfully.',
              'התור הקוסמטי שלך נקבע בהצלחה.',
            ),
      rows: [
        MapEntry(l10n.type, model.getName(lang)),
        MapEntry(l10n.date,
            DateFormat('EEEE, d MMM yyyy', lang).format(selectedDate)),
        MapEntry(l10n.time, bkTime(context, selectedTime)),
      ],
      bookingId: bookingId,
      homeLabel: l10n.backToHome,
    );
  }
}
