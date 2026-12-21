import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/core/services/offline/offline_manager.dart';
import 'package:o2_clinic/core/widgets/offline/o2_offline_screen.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_empty_state.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/services/notification_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/o2_page_header.dart';
import '../../../appointments/presentation/screens/my_appointments_screen.dart';
import '../../../doctor_dashboard/presentation/controllers/doctor_appointments_controller.dart';
import '../../../doctor_dashboard/presentation/controllers/doctor_navigation_controller.dart';
import '../../../doctor_dashboard/presentation/screens/doctor_reviews_screen.dart';
import '../../data/models/notification_model.dart';
import '../../presentation/controllers/notifications_controller.dart';
import '../../presentation/utils/notification_time_helper.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);
    final NotificationsController controller =
        Get.isRegistered<NotificationsController>()
            ? Get.find<NotificationsController>()
            : Get.put(NotificationsController(), permanent: true);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2PageAppBar(
        title: l10n.notifications,
        actions: [
          Obx(() {
            if (controller.unreadCount > 0) {
              return CommonButton(
                onPressed: () => controller.markAllAsRead(),
                text: l10n.markAllAsRead,
                type: CommonButtonType.text,
                foregroundColor: accent,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 768),
            child: Obx(() {
              if (controller.isLoading.value &&
                  controller.notifications.isEmpty) {
                return const Center(child: CommonLoadingIndicator());
              }

              if (controller.notifications.isEmpty) {
                final isOffline =
                    Get.isRegistered<OfflineManager>() &&
                    OfflineManager.instance.isOffline;
                if (isOffline || controller.errorMessage.value.isNotEmpty) {
                  return O2OfflineScreen(
                    embedded: true,
                    onRetry: () async => controller.retry(),
                  );
                }
                return CommonEmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: l10n.noNotificationsYet,
                  subtitle: l10n.noNotificationsSubtitle,
                );
              }

              final groups = <(String, List<NotificationModel>)>[
                (l10n.notifSectionNew, controller.newNotifications.toList()),
                (l10n.notifSectionToday, controller.todayNotifications.toList()),
                (
                  l10n.notifSectionYesterday,
                  controller.yesterdayNotifications.toList()
                ),
                (
                  l10n.notifSectionEarlier,
                  controller.earlierNotifications.toList()
                ),
              ];

              return ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                children: [
                  for (final g in groups)
                    if (g.$2.isNotEmpty) ...[
                      _SectionTitle(title: g.$1),
                      for (final n in g.$2) _buildTile(n, context),
                    ],
                ],
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildTile(NotificationModel n, BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final l10n = AppLocalizations.of(context)!;
    final style = _typeStyle(n.type, context);

    final langCode = Get.locale?.languageCode ?? 'en';

    return _NotificationTile(
      icon: style.$1,
      tone: style.$2,
      unread: !n.isRead,
      title: n.getTitle(langCode),
      body: n.getBody(langCode),
      time: NotificationTimeHelper.getFullDateTime(n.createdAt, context: context),
      onTap: () async {
        if (!n.isRead) {
          Get.find<NotificationsController>().markAsRead(n.id);
        }
        if (n.type == 'review' && n.data['reviewId'] != null) {
          Get.to(
            () => const DoctorReviewsScreen(),
            arguments: {'highlightReviewId': n.data['reviewId'].toString()},
          );
          return;
        }

        if (n.type == 'message' && n.data.isNotEmpty) {
          NotificationRouter.handleNotificationTap(n.data);
          return;
        }

        if (n.data.isNotEmpty &&
            n.data['bookingId'] != null &&
            n.data['bookingId'].toString().isNotEmpty) {
          Get.dialog(
            Center(child: CommonLoadingIndicator(color: accent)),
            barrierDismissible: false,
            barrierColor: AppColors.overlayLight,
          );

          try {
            final doc = await FirebaseFirestore.instance
                .collection('bookings')
                .doc(n.data['bookingId'].toString())
                .get();
            Get.back(); // close loading

            if (doc.exists) {
              if (Get.isRegistered<DoctorNavigationController>()) {
                final navCtrl = Get.find<DoctorNavigationController>();
                navCtrl.changeIndex(1); // Appts tab
                Get.until(
                  (route) =>
                      route.settings.name == AppRoutes.doctorNavigation ||
                      route.isFirst,
                );

                if (Get.isRegistered<DoctorAppointmentsController>()) {
                  final apptsCtrl = Get.find<DoctorAppointmentsController>();
                  final bookingData = doc.data();
                  if (bookingData != null && bookingData['schedule'] != null) {
                    final dateStr = bookingData['schedule']['date'] as String?;
                    if (dateStr != null && dateStr.isNotEmpty) {
                      try {
                        apptsCtrl.setSelectedTargetDate(DateTime.parse(dateStr));
                      } catch (e) {
                        debugPrint('Could not parse booking date: $e');
                      }
                    }
                  }
                }
              } else {
                Get.to(
                  () => const MyAppointmentsScreen(),
                  arguments: {'showBookingId': doc.id},
                );
              }
            } else {
              CommonSnackbar.showError(
                title: l10n.errorTitle,
                message: l10n.bookingNotFound,
              );
            }
          } catch (e) {
            Get.back(); // close loading
            CommonSnackbar.showError(
              title: l10n.errorTitle,
              message: l10n.couldNotLoadBookingDetails,
            );
          }
        }
      },
    );
  }
}

(IconData, Color) _typeStyle(String type, BuildContext context) {
  switch (type) {
    case 'booking':
    case 'booking_confirmation':
      return (Icons.event_available_rounded, AppColors.primaryAccentOf(context));
    case 'message':
      return (Icons.chat_bubble_rounded, AppColors.vibrantCyan);
    case 'payment':
      return (Icons.receipt_long_rounded, AppColors.success);
    case 'reminder':
      return (Icons.schedule_rounded, AppColors.error);
    case 'review':
      return (Icons.star_rounded, AppColors.amber);
    default:
      return (
        Icons.notifications_rounded,
        AppColors.textSecondaryOf(context),
      );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Divider(height: 1, color: AppColors.borderOf(context)),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.icon,
    required this.tone,
    required this.unread,
    required this.title,
    required this.body,
    required this.time,
    required this.onTap,
  });

  final IconData icon;
  final Color tone;
  final bool unread;
  final String title;
  final String body;
  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: unread
            ? accent.withValues(alpha: 0.06)
            : AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: unread
                    ? accent.withValues(alpha: 0.28)
                    : AppColors.borderOf(context),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 22, color: tone),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.3,
                          fontWeight: unread ? FontWeight.w800 : FontWeight.w700,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                      if (body.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          body,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: unread
                              ? accent
                              : AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedOpacity(
                  opacity: unread ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    margin: const EdgeInsets.only(top: 6),
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}