import 'package:flutter/material.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import '../../../booking/data/models/fs_booking_model.dart';
import 'doctor_avatar.dart';
import 'booking_helper.dart';
import 'status_badge.dart';

class AppointmentCard extends StatelessWidget {
  final BookingModel booking;
  final VoidCallback onTap;

  const AppointmentCard({
    super.key,
    required this.booking,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isAr = BookingHelper.isArabic(context);
    final accent = AppColors.primaryAccentOf(context);
    final status = booking.status.current.toLowerCase();
    final date = booking.schedule.timestamp?.toDate();
    final isOpen = !{
      'completed',
      'cancelled',
      'no_show',
      'under_investigation',
    }.contains(status);
    final relative = isOpen ? BookingHelper.relativeDay(context, date) : null;
    final title = BookingHelper.title(context, booking);
    final when = BookingHelper.whenText(context, booking);

    return Semantics(
      button: true,
      label: '$title, $when',
      child: Material(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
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
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            BookingHelper.subtitle(context, booking),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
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
                const SizedBox(height: 14),
                Divider(height: 1, color: AppColors.borderOf(context)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.calendar_month_rounded, size: 18, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        when,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    if (relative != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          relative,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      size: 22,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}