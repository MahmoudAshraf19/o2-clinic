import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';

enum BookingStatus {
  pending,
  pendingPrice,
  upcoming,
  inProgress,
  completed,
  cancelled,
  rejected,
  noShow,
  underInvestigation;

  static BookingStatus fromString(String status) {
    switch (status.toLowerCase().trim()) {
      case 'pending':
        return BookingStatus.pending;
      case 'pending_price':
      case 'pendingprice':
        return BookingStatus.pendingPrice;
      case 'upcoming':
      case 'confirmed':
        return BookingStatus.upcoming;
      case 'in_progress':
      case 'inprogress':
        return BookingStatus.inProgress;
      case 'completed':
        return BookingStatus.completed;
      case 'cancelled':
      case 'canceled':
        return BookingStatus.cancelled;
      case 'rejected':
        return BookingStatus.rejected;
      case 'no_show':
      case 'noshow':
        return BookingStatus.noShow;
      case 'under_investigation':
        return BookingStatus.underInvestigation;
      default:
        return BookingStatus.pending;
    }
  }

  bool get isCancellable =>
      this == BookingStatus.pending ||
      this == BookingStatus.pendingPrice ||
      this == BookingStatus.upcoming;

  bool get isReschedulable =>
      this == BookingStatus.pending || this == BookingStatus.upcoming;

  String get value {
    switch (this) {
      case BookingStatus.pending:
        return 'pending';
      case BookingStatus.pendingPrice:
        return 'pending_price';
      case BookingStatus.upcoming:
        return 'upcoming';
      case BookingStatus.inProgress:
        return 'in_progress';
      case BookingStatus.completed:
        return 'completed';
      case BookingStatus.cancelled:
        return 'cancelled';
      case BookingStatus.rejected:
        return 'rejected';
      case BookingStatus.noShow:
        return 'no_show';
      case BookingStatus.underInvestigation:
        return 'under_investigation';
    }
  }

  String get labelEn {
    switch (this) {
      case BookingStatus.pending:
        return 'Pending';
      case BookingStatus.pendingPrice:
        return 'Pending Price';
      case BookingStatus.upcoming:
        return 'Confirmed';
      case BookingStatus.inProgress:
        return 'In Progress';
      case BookingStatus.completed:
        return 'Completed';
      case BookingStatus.cancelled:
        return 'Cancelled';
      case BookingStatus.rejected:
        return 'Rejected';
      case BookingStatus.noShow:
        return 'No Show';
      case BookingStatus.underInvestigation:
        return 'Under Review';
    }
  }

  String get labelAr {
    switch (this) {
      case BookingStatus.pending:
        return 'قيد الانتظار';
      case BookingStatus.pendingPrice:
        return 'بانتظار التسعير';
      case BookingStatus.upcoming:
        return 'مؤكد';
      case BookingStatus.inProgress:
        return 'قيد التنفيذ';
      case BookingStatus.completed:
        return 'مكتمل';
      case BookingStatus.cancelled:
        return 'ملغي';
      case BookingStatus.rejected:
        return 'مرفوض';
      case BookingStatus.noShow:
        return 'لم يحضر';
      case BookingStatus.underInvestigation:
        return 'قيد المراجعة';
    }
  }

  String get labelHe {
    switch (this) {
      case BookingStatus.pending:
        return 'ממתין';
      case BookingStatus.pendingPrice:
        return 'ממתין לתמחור';
      case BookingStatus.upcoming:
        return 'מאושר';
      case BookingStatus.inProgress:
        return 'בתהליך';
      case BookingStatus.completed:
        return 'הושלם';
      case BookingStatus.cancelled:
        return 'בוטל';
      case BookingStatus.rejected:
        return 'נדחה';
      case BookingStatus.noShow:
        return 'לא הגיע';
      case BookingStatus.underInvestigation:
        return 'בבדיקה';
    }
  }

  String get label {
    final code = Get.locale?.languageCode ?? 'en';
    if (code == 'ar') return labelAr;
    if (code == 'he') return labelHe;
    return labelEn;
  }

  Color get color {
    switch (this) {
      case BookingStatus.pending:
      case BookingStatus.pendingPrice:
      case BookingStatus.underInvestigation:
        return AppColors.orange;
      case BookingStatus.upcoming:
        return AppColors.blue;
      case BookingStatus.inProgress:
        return AppColors.purple;
      case BookingStatus.completed:
        return AppColors.green;
      case BookingStatus.cancelled:
      case BookingStatus.rejected:
        return AppColors.red;
      case BookingStatus.noShow:
        return AppColors.grey;
    }
  }

  Color get backgroundColor {
    switch (this) {
      case BookingStatus.pending:
      case BookingStatus.pendingPrice:
      case BookingStatus.underInvestigation:
        return AppColors.orange.withValues(alpha: 0.1);
      case BookingStatus.upcoming:
        return AppColors.blue.withValues(alpha: 0.1);
      case BookingStatus.inProgress:
        return AppColors.purple.withValues(alpha: 0.1);
      case BookingStatus.completed:
        return AppColors.green.withValues(alpha: 0.1);
      case BookingStatus.cancelled:
      case BookingStatus.rejected:
        return AppColors.red.withValues(alpha: 0.1);
      case BookingStatus.noShow:
        return AppColors.grey.withValues(alpha: 0.1);
    }
  }

  IconData get icon {
    switch (this) {
      case BookingStatus.pending:
      case BookingStatus.pendingPrice:
      case BookingStatus.underInvestigation:
        return Icons.schedule_rounded;
      case BookingStatus.upcoming:
        return Icons.event_available_rounded;
      case BookingStatus.inProgress:
        return Icons.play_circle_outline_rounded;
      case BookingStatus.completed:
        return Icons.check_circle_outline_rounded;
      case BookingStatus.cancelled:
      case BookingStatus.rejected:
        return Icons.cancel_outlined;
      case BookingStatus.noShow:
        return Icons.person_off_outlined;
    }
  }
}
