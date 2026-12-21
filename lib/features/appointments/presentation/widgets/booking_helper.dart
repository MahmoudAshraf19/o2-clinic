import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../booking/data/models/fs_booking_model.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';

/// Pure presentation helpers shared by the card, hero card and details sheet.
class BookingHelper {
  BookingHelper._();

  static bool isArabic(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'ar';

  /// Prefers the current language, falls back to the other one if empty.
  static String _pick(bool isAr, String ar, String en) {
    final primary = (isAr ? ar : en).trim();
    if (primary.isNotEmpty) return primary;
    return (isAr ? en : ar).trim();
  }

  static String title(BuildContext context, BookingModel booking) {
    final isAr = isArabic(context);

    final doctor = booking.doctor;
    if (doctor != null) {
      final name = _pick(isAr, doctor.nameAr, doctor.nameEn);
      if (name.isNotEmpty) return name;
    }
    final service = booking.service;
    if (service != null) {
      final name = _pick(isAr, service.serviceNameAr, service.serviceNameEn);
      if (name.isNotEmpty) return name;
    }
    final imaging = booking.imaging;
    if (imaging != null) {
      final name = _pick(isAr, imaging.nameAr, imaging.nameEn);
      if (name.isNotEmpty) return name;
    }
    final cosmetic = booking.cosmetic;
    if (cosmetic != null && cosmetic.serviceName.trim().isNotEmpty) {
      return cosmetic.serviceName.trim();
    }
    return AppLocalizations.of(context)!.appointmentOnly;
  }

  static String subtitle(BuildContext context, BookingModel booking) {
    final rawSpecialty = booking.doctor?.specialty.trim() ?? '';
    if (rawSpecialty.isNotEmpty) {
      final lang = Localizations.localeOf(context).languageCode;
      if (Get.isRegistered<DashboardController>()) {
        final ctrl = Get.find<DashboardController>();
        // Touch observable length so callers wrapped in Obx rebuild once specialties load
        final _ = ctrl.specializedServices.length;
        final localized = ctrl.getLocalizedSpecialty(rawSpecialty, lang);
        if (localized.isNotEmpty && localized != rawSpecialty) {
          return localized;
        }
      }
      // Fallback: humanize snake_case ID if catalog hasn't matched
      if (rawSpecialty.contains('_')) {
        return rawSpecialty
            .split('_')
            .where((w) => w.isNotEmpty)
            .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
      }
      return rawSpecialty;
    }
    final clinic = booking.location.clinic.trim();
    if (clinic.isNotEmpty) return clinic;
    return typeFriendly(context, booking.type);
  }

  static String typeFriendly(BuildContext context, String type) {
    final t = type.toLowerCase();
    final l10n = AppLocalizations.of(context)!;
    if (t == 'clinical') return l10n.clinicVisit;
    if (t == 'online') return l10n.onlineConsult;
    if (t.contains('doctor')) return l10n.doctorType;
    if (t.contains('service')) return l10n.serviceTypeLabel;
    if (t.contains('imaging')) return l10n.imagingType;
    if (t.contains('cosmetic')) return l10n.cosmeticType;
    return l10n.bookingWord;
  }

  static IconData typeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'clinical':
        return Icons.local_hospital_rounded;
      case 'online':
        return Icons.videocam_rounded;
      case 'imaging':
        return Icons.image_search_rounded;
      case 'cosmetic':
        return Icons.spa_rounded;
      default:
        return Icons.event_note_rounded;
    }
  }

  // ---------------------------------------------------------------------------
  // Date / time
  // ---------------------------------------------------------------------------

  static String dateText(BuildContext context, BookingModel booking) {
    final date = booking.schedule.timestamp?.toDate();
    if (date == null) return booking.schedule.date;
    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  static String timeText(BuildContext context, BookingModel booking) {
    final date = booking.schedule.timestamp?.toDate();
    if (date == null) return booking.schedule.time;
    return MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(date));
  }

  static String whenText(BuildContext context, BookingModel booking) =>
      '${dateText(context, booking)} • ${timeText(context, booking)}';

  /// "Today", "Tomorrow", "In 3 days"… or null when the date is in the past.
  static String? relativeDay(BuildContext context, DateTime? date) {
    if (date == null) return null;
    final isAr = isArabic(context);
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final target = DateTime.utc(date.year, date.month, date.day);
    final diff = target.difference(today).inDays;

    final l10n = AppLocalizations.of(context)!;
    if (diff < 0) return null;
    if (diff == 0) return l10n.todayWord;
    if (diff == 1) return l10n.tomorrowWord;
    if (isAr) {
      if (diff == 2) return 'بعد يومين';
      if (diff <= 10) return 'بعد $diff أيام';
      return 'بعد $diff يوماً';
    }
    return 'In $diff days';
  }

  // ---------------------------------------------------------------------------
  // Location
  // ---------------------------------------------------------------------------

  /// "Clinic - Floor 2 - Room 5", skipping empty parts (online / imaging).
  static String locationText(BuildContext context, BookingModel booking) {

    final loc = booking.location;
    final parts = <String>[];

    final clinic = loc.clinic.trim();
    if (clinic.isNotEmpty) parts.add(clinic);

    final l10n = AppLocalizations.of(context)!;
    final floor = loc.floor.toString().trim();
    if (floor.isNotEmpty && floor != 'null') {
      parts.add('${l10n.floorWord} $floor');
    }
    final room = loc.room.toString().trim();
    if (room.isNotEmpty && room != 'null') {
      parts.add('${l10n.roomWord} $room');
    }
    return parts.join(' - ');
  }

  // ---------------------------------------------------------------------------
  // Online Consultation External Meeting Link Helpers
  // ---------------------------------------------------------------------------

  static bool isValidMeetingUrl(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }

  static String meetingProviderLabel(BuildContext context, String? provider) {
    final lang = Localizations.localeOf(context).languageCode;
    switch (provider?.toLowerCase()) {
      case 'zoom':
        return 'Zoom';
      case 'google_meet':
        return 'Google Meet';
      default:
        return lang == 'ar'
            ? 'رابط الاجتماع'
            : (lang == 'he' ? 'קישור לפגישה' : 'Meeting Link');
    }
  }

  static Future<void> launchMeetingLink(
    BuildContext context,
    String? rawUrl,
  ) async {
    final lang = Localizations.localeOf(context).languageCode;
    final errTitle = lang == 'ar' ? 'تنبيه' : (lang == 'he' ? 'הודעה' : 'Notice');

    if (!isValidMeetingUrl(rawUrl)) {
      CommonSnackbar.showError(
        title: errTitle,
        message: lang == 'ar'
            ? 'رابط الاجتماع غير متوفر أو غير صالح حالياً.'
            : (lang == 'he'
                  ? 'הקישור לפגישה אינו זמין או אינו תקין כרגע.'
                  : 'The consultation meeting link is not available or invalid yet.'),
      );
      return;
    }

    final uri = Uri.parse(rawUrl!.trim());
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        CommonSnackbar.showError(
          title: errTitle,
          message: lang == 'ar'
              ? 'تعذر فتح تطبيق الاجتماع. تأكد من تثبيت التطبيق أو المتصفح.'
              : (lang == 'he'
                    ? 'לא ניתן לפתוח את קישור הפגישה במכשיר שלך.'
                    : 'Could not open the meeting application on this device.'),
        );
      }
    } catch (_) {
      CommonSnackbar.showError(
        title: errTitle,
        message: lang == 'ar'
            ? 'حدث خطأ أثناء فتح رابط الاجتماع.'
            : (lang == 'he'
                  ? 'אירעה שגיאה בפתיחת קישור הפגישה.'
                  : 'An error occurred while opening the meeting link.'),
      );
    }
  }
}
