import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../../core/navigation/controllers/navigation_controller.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_tokens.dart';
import '../../../../../core/widgets/o2_shimmer.dart';
import '../../../../appointments/presentation/screens/my_appointments_screen.dart';
import '../../../../appointments/presentation/widgets/booking_helper.dart';
import '../../../../booking/data/models/fs_booking_model.dart';
import '../../controllers/dashboard_controller.dart';
import '../../controllers/home_feed_controller.dart';

/// The one bold element of the home screen: the next visit,
/// or an invitation to book when there is none.
class HomeNextAppointment extends StatelessWidget {
  const HomeNextAppointment({super.key});

  @override
  Widget build(BuildContext context) {
    final feed = Get.find<HomeFeedController>();
    final l10n = AppLocalizations.of(context)!;

    return Obx(() {
      final booking = feed.nextAppointment.value;
      final Widget child;

      if (feed.appointmentLoading.value) {
        child = const O2ShimmerBox(
          height: 132,
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.xl)),
        );
      } else if (booking != null) {
        child = _AppointmentCard(booking: booking);
      } else if (feed.appointmentFailed.value) {
        child = _HeroSurface(
          onTap: feed.reload,
          child: Row(
            children: [
              const Icon(Icons.refresh_rounded, color: AppColors.white),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${l10n.homeBookingsError}\n${l10n.retry}',
                  style: const TextStyle(color: AppColors.white, height: 1.5),
                ),
              ),
            ],
          ),
        );
      } else {
        child = const _BookInvite();
      }

      return AnimatedSize(
        duration: AppDurations.normal,
        curve: AppDurations.defaultCurve,
        alignment: Alignment.topCenter,
        child: child,
      );
    });
  }
}

class _HeroSurface extends StatelessWidget {
  const _HeroSurface({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.brandBlue,
      borderRadius: AppRadius.xlAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: child,
        ),
      ),
    );
  }
}

class _BookInvite extends StatelessWidget {
  const _BookInvite();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    void book() => Get.find<NavigationController>().changeTab(2);

    return _HeroSurface(
      onTap: book,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.homeBookTitle,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            l10n.homeBookSubtitle,
            style: const TextStyle(
              color: AppColors.colorCCFFFFFF,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: book,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.vibrantCyan,
              foregroundColor: AppColors.onPrimaryFixed,
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
            ),
            child: Text(
              l10n.homeBookCta,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final date = booking.schedule.timestamp!.toDate();
    final when = BookingHelper.relativeDay(context, date) ?? l10n.soon;

    return _HeroSurface(
      onTap: () => Get.to(
        () => const MyAppointmentsScreen(),
        arguments: {'showBookingId': booking.id},
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.yourNextAppointment,
                  style: const TextStyle(
                    color: AppColors.colorCCFFFFFF,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.vibrantCyan,
                  borderRadius: AppRadius.pillAll,
                ),
                child: Text(
                  when,
                  style: const TextStyle(
                    color: AppColors.onPrimaryFixed,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 64),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: AppRadius.mdAll,
                ),
                child: Column(
                  children: [
                    Text(
                      DateFormat.d(lang).format(date),
                      style: const TextStyle(
                        color: AppColors.brandBlue,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      DateFormat.MMM(lang).format(date),
                      style: const TextStyle(
                        color: AppColors.brandBlue,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      BookingHelper.title(context, booking),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Builder(
                      builder: (context) {
                        Widget subtitleText() => Text(
                              BookingHelper.subtitle(context, booking),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.colorCCFFFFFF,
                                fontSize: 13,
                              ),
                            );
                        if (!Get.isRegistered<DashboardController>()) {
                          return subtitleText();
                        }
                        final dashboardController =
                            Get.find<DashboardController>();
                        return Obx(() {
                          // Touch specializedServices so Obx always registers a
                          // dependency even when booking.doctor?.specialty is empty.
                          final _ =
                              dashboardController.specializedServices.length;
                          return subtitleText();
                        });
                      },
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      BookingHelper.timeText(context, booking),
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              // Icons.chevron_right_rounded has matchTextDirection: true, so Flutter
              // automatically renders '>' in LTR and '<' in RTL without double-flipping.
              const Icon(Icons.chevron_right_rounded, color: AppColors.white),
            ],
          ),
        ],
      ),
    );
  }
}
