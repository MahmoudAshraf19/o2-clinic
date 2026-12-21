import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/common/widgets/common_dialogs.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';

import '../../../booking/data/models/fs_booking_model.dart';
import '../../../booking/data/services/fs_bookings_firestore_service.dart';
import '../../../booking/presentation/screens/radiology_confirm_booking_screen.dart';
import '../../../services/data/models/radiology_category_model.dart';
import '../screens/report_issue_screen.dart';

import 'booking_helper.dart';
import 'doctor_avatar.dart';
import 'status_badge.dart';

class BookingDetailsSheet extends StatelessWidget {
  final BookingModel booking;
  const BookingDetailsSheet({super.key, required this.booking});

  static Future<void> show(BuildContext context, BookingModel booking) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
      builder: (_) => BookingDetailsSheet(booking: booking),
    );
  }

  static const Set<String> _nonCancellable = {
    'cancelled',
    'rejected',
    'completed',
    'in_progress',
    'no_show',
    'under_investigation',
  };

  static const Set<String> _reschedulable = {
    'upcoming',
    'confirmed',
    'pending',
  };

  @override
  Widget build(BuildContext context) {
    final isAr = BookingHelper.isArabic(context);
    final l10n = AppLocalizations.of(context)!;
    final status = booking.status.current.toLowerCase();
    final scheduledAt = booking.schedule.timestamp?.toDate();
    final isPast =
        scheduledAt != null && scheduledAt.isBefore(DateTime.now());

    final canCancel = !_nonCancellable.contains(status) && !isPast;
    final canReschedule = _reschedulable.contains(status) && !isPast;
    final canReport = status == 'completed';
    final canContinueImaging = booking.type.toLowerCase() == 'imaging' &&
        booking.imaging != null &&
        (status == 'pending_price' || status == 'pending');

    final location = BookingHelper.locationText(context, booking);
    final maxHeight = MediaQuery.of(context).size.height * 0.9;
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderOf(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  DoctorAvatar(
                    imageUrl: booking.doctor?.image,
                    fallbackIcon: BookingHelper.typeIcon(booking.type),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          BookingHelper.title(context, booking),
                          style: TextStyle(
                            fontSize: 19,
                            height: 1.2,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          BookingHelper.subtitle(context, booking),
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(status: status, isAr: isAr),
                ],
              ),
              if (status == 'under_investigation') ...[
                const SizedBox(height: 16),
                BkAlert(
                  icon: Icons.info_rounded,
                  color: AppColors.amber,
                  text: isAr
                      ? 'تم استلام بلاغك وهو قيد المراجعة من فريقنا.'
                      : 'Your report was received and is being reviewed by our team.',
                ),
              ],
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Column(
                  children: [
                    _DetailRow(
                      icon: Icons.calendar_month_rounded,
                      label: l10n.date,
                      value: BookingHelper.dateText(context, booking),
                    ),
                    _divider(context),
                    _DetailRow(
                      icon: Icons.access_time_filled_rounded,
                      label: l10n.time,
                      value: BookingHelper.timeText(context, booking),
                    ),
                    if (location.isNotEmpty) ...[
                      _divider(context),
                      _DetailRow(
                        icon: Icons.location_on_rounded,
                        label: l10n.location,
                        value: location,
                      ),
                    ],
                    _divider(context),
                    _DetailRow(
                      icon: Icons.confirmation_number_rounded,
                      label: l10n.bookingRef,
                      value: _shortRef(booking.id),
                      ltr: true,
                      trailing: Icon(
                        Icons.copy_rounded,
                        size: 18,
                        color: accent,
                      ),
                      onTap: () => _copyRef(context, isAr),
                    ),
                  ],
                ),
              ),
              if (booking.type.toLowerCase() == 'online') ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.videocam_rounded, color: accent, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              booking.hasValidMeetingLink
                                  ? BookingHelper.meetingProviderLabel(
                                      context,
                                      booking.meetingProvider,
                                    )
                                  : l10n.onlineConsultation,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        booking.hasValidMeetingLink
                            ? (isAr
                                  ? 'رابط الاستشارة جاهز. اضغط أدناه للانضمام عبر التطبيق الخارجي.'
                                  : 'Your consultation link is ready. Tap below to join in the external app.')
                            : (isAr
                                  ? 'سيقوم الطبيب أو إدارة المركز بإضافة رابط الاجتماع قبل الموعد.'
                                  : 'The doctor or clinic team will provide the meeting link before your appointment.'),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                      if (booking.hasValidMeetingLink &&
                          const {
                            'upcoming',
                            'confirmed',
                            'in_progress',
                          }.contains(status)) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: CommonButton(
                            onPressed: () => BookingHelper.launchMeetingLink(
                              context,
                              booking.meetingLink,
                            ),
                            icon: Icons.open_in_new_rounded,
                            iconSize: 17,
                            text: isAr
                                ? 'الانضمام للاستشارة'
                                : (Localizations.localeOf(context).languageCode ==
                                          'he'
                                      ? 'הצטרף לייעוץ'
                                      : 'Join Consultation'),
                            type: CommonButtonType.primary,
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            elevation: 0,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              if (canContinueImaging) ...[
                _action(
                  child: CommonButton(
                    onPressed: () => _continueImagingBooking(context, isAr),
                    text: l10n.continueBookingOrChat,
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
                const SizedBox(height: 10),
              ],
              if (canReport) ...[
                _action(
                  child: CommonButton(
                    onPressed: () {
                      Get.back(); // close sheet
                      Get.to(
                        () => ReportIssueScreen(
                          bookingId: booking.id,
                          isPatient: true,
                        ),
                      );
                    },
                    icon: Icons.flag_outlined,
                    iconSize: 18,
                    text: l10n.reportIssue,
                    type: CommonButtonType.outline,
                    borderColor: AppColors.borderOf(context),
                    foregroundColor: AppColors.textPrimaryOf(context),
                    borderRadius: BorderRadius.circular(18),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (canReschedule) ...[
                _action(
                  child: CommonButton(
                    onPressed: () => _rescheduleBooking(context, isAr),
                    icon: Icons.edit_calendar_rounded,
                    iconSize: 18,
                    text: isAr
                        ? 'تعديل الموعد'
                        : (Localizations.localeOf(context).languageCode == 'he'
                            ? 'שינוי מועד התור'
                            : 'Reschedule Appointment'),
                    type: CommonButtonType.outline,
                    borderColor: accent.withValues(alpha: 0.55),
                    foregroundColor: accent,
                    borderRadius: BorderRadius.circular(18),
                    textStyle: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (canCancel) ...[
                _action(
                  child: CommonButton(
                    onPressed: () => _cancelBooking(context, isAr),
                    type: CommonButtonType.outline,
                    text: l10n.cancelBooking,
                    borderColor: AppColors.error.withValues(alpha: 0.5),
                    foregroundColor: AppColors.error,
                    borderRadius: BorderRadius.circular(18),
                    textStyle: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.error,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              _action(
                child: CommonButton(
                  onPressed: () => Get.back(),
                  text: l10n.close,
                  type: CommonButtonType.text,
                  foregroundColor: AppColors.textSecondaryOf(context),
                  borderRadius: BorderRadius.circular(18),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _action({required Widget child}) =>
      SizedBox(width: double.infinity, height: 52, child: child);

  // ---------------------------------------------------------------------------
  // Actions (unchanged behaviour)
  // ---------------------------------------------------------------------------

  static String _shortRef(String id) {
    final clean = id.trim();
    if (clean.length <= 8) return clean.toUpperCase();
    return clean.substring(clean.length - 8).toUpperCase();
  }

  Future<void> _copyRef(BuildContext context, bool isAr) async {
    final l10n = AppLocalizations.of(context)!;
    await Clipboard.setData(ClipboardData(text: booking.id));
    CommonSnackbar.showSuccess(
      title: l10n.copiedStatus,
      message: isAr
          ? 'تم نسخ رقم الحجز.'
          : 'Booking reference copied to clipboard.',
    );
  }

  void _showLoading() {
    Get.dialog(
      const Center(child: CommonLoadingIndicator(color: AppColors.primary)),
      barrierDismissible: false,
    );
  }

  Future<void> _continueImagingBooking(BuildContext context, bool isAr) async {
    final l10n = AppLocalizations.of(context)!;
    final imaging = booking.imaging;
    if (imaging == null) return;

    var loadingOpen = true;
    void closeLoading() {
      if (loadingOpen) {
        loadingOpen = false;
        Get.back();
      }
    }

    _showLoading();
    try {
      final catDoc = await FirebaseFirestore.instance
          .collection('radiology')
          .doc(imaging.categoryId)
          .get();
      closeLoading();

      final data = catDoc.data();
      if (!catDoc.exists || data == null) {
        CommonSnackbar.showError(
          title: l10n.errorTitle,
          message: l10n.serviceNotFound,
        );
        return;
      }

      final service = RadiologyCategoryModel.fromMap(catDoc.id, data);
      Get.back(); // close bottom sheet
      Get.to(
        () => RadiologyConfirmBookingScreen(
          service: service,
          selectedDate:
              booking.schedule.timestamp?.toDate() ?? DateTime.now(),
          selectedTime: booking.schedule.time,
          controllerTag: service.id,
          bookingId: booking.id,
        ),
      );
    } catch (_) {
      closeLoading();
      CommonSnackbar.showError(
        title: l10n.errorTitle,
        message: l10n.failedToLoadDetails,
      );
    }
  }

  Future<void> _cancelBooking(BuildContext context, bool isAr) async {
    final l10n = AppLocalizations.of(context)!;
    final confirm = await CommonDialogs.showConfirmationDialog(
      context,
      title: l10n.cancelBooking,
      message: isAr
          ? 'هل أنت متأكد من إلغاء حجزك؟'
          : 'Are you sure you want to cancel your booking?',
      confirmText: l10n.yesCancel,
      cancelText: l10n.keepIt,
      isDestructive: true,
    );
    if (confirm != true) return;

    var loadingOpen = true;
    void closeLoading() {
      if (loadingOpen) {
        loadingOpen = false;
        Get.back();
      }
    }

    _showLoading();
    try {
      await BookingsFirestoreService().cancelBooking(booking);
      closeLoading();
      Get.back(); // close sheet
      CommonSnackbar.showSuccess(
        title: l10n.bookingCancelled,
        message: isAr
            ? 'تم إلغاء حجزك بنجاح.'
            : 'Your booking has been cancelled successfully.',
      );
    } catch (_) {
      closeLoading();
      CommonSnackbar.showError(
        title: l10n.errorTitle,
        message: l10n.failedToCancelBooking,
      );
    }
  }

  Future<void> _rescheduleBooking(BuildContext context, bool isAr) async {
    final lang = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    final initialDate = now.add(const Duration(days: 1));
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
    );
    if (pickedDate == null || !context.mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (pickedTime == null || !context.mounted) return;

    final formattedTime =
        '${pickedTime.hour.toString().padLeft(2, '0')}:${pickedTime.minute.toString().padLeft(2, '0')}';

    var loadingOpen = true;
    void closeLoading() {
      if (loadingOpen) {
        loadingOpen = false;
        Get.back();
      }
    }

    _showLoading();
    try {
      final result = await BookingsFirestoreService().rescheduleBooking(
        bookingId: booking.id,
        newDate: pickedDate,
        newTime: formattedTime,
      );
      closeLoading();
      if (result.success) {
        Get.back(); // close details sheet
        CommonSnackbar.showSuccess(
          title: lang == 'ar'
              ? 'تم تعديل الموعد'
              : (lang == 'he' ? 'המועד עודכן' : 'Rescheduled'),
          message: lang == 'ar'
              ? 'تم نقل موعدك بنجاح.'
              : (lang == 'he'
                  ? 'התור שלך הועבר בהצלחה.'
                  : 'Your appointment has been rescheduled successfully.'),
        );
      } else {
        CommonSnackbar.showError(
          title: lang == 'ar'
              ? 'تعذر تعديل الموعد'
              : (lang == 'he' ? 'שגיאה' : 'Reschedule Failed'),
          message: result.message,
        );
      }
    } catch (_) {
      closeLoading();
      CommonSnackbar.showError(
        title: lang == 'ar'
            ? 'خطأ'
            : (lang == 'he' ? 'שגיאה' : 'Error'),
        message: lang == 'ar'
            ? 'حدث خطأ أثناء تعديل الموعد. يرجى المحاولة لاحقاً.'
            : (lang == 'he'
                ? 'אירעה שגיאה בעת שינוי המועד.'
                : 'Could not reschedule appointment. Please try again.'),
      );
    }
  }

  Widget _divider(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Divider(height: 1, color: AppColors.borderOf(context)),
      );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool ltr;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.onTap,
    this.ltr = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    final row = Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                textDirection: ltr ? TextDirection.ltr : null,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );

    if (onTap == null) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: row,
    );
  }
}