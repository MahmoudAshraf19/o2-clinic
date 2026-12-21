import 'package:flutter/material.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import '../../../booking/data/models/fs_booking_model.dart';
import 'action_button.dart';
import 'booking_helper.dart';
import 'doctor_avatar.dart';

/// Hero card highlighting the user's next upcoming appointment.
/// Same gradient language as the booking confirmation ticket.
class NextAppointmentCard extends StatelessWidget {
  final BookingModel booking;
  final VoidCallback onViewDetails;

  const NextAppointmentCard({
    super.key,
    required this.booking,
    required this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final date = booking.schedule.timestamp?.toDate();
    final countdown = BookingHelper.relativeDay(context, date) ?? l10n.soon;
    final isOnline = booking.type.toLowerCase() == 'online';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            AppColors.primary.withValues(alpha: 0.78),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.16),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.yourNextAppointment,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  countdown,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              DoctorAvatar(
                imageUrl: booking.doctor?.image,
                fallbackIcon: BookingHelper.typeIcon(booking.type),
                isHero: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      BookingHelper.title(context, booking),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      BookingHelper.subtitle(context, booking),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.access_time_filled_rounded,
                  size: 19,
                  color: Colors.white,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    BookingHelper.whenText(context, booking),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ActionButton(
                  text: l10n.viewDetails,
                  icon: Icons.visibility_rounded,
                  filled: true,
                  onTap: onViewDetails,
                ),
              ),
              if (isOnline && booking.hasValidMeetingLink) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: ActionButton(
                    text: l10n.onlineConsultation,
                    icon: Icons.videocam_rounded,
                    filled: false,
                    onTap: () => BookingHelper.launchMeetingLink(
                      context,
                      booking.meetingLink,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}