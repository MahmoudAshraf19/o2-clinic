import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../data/models/notification_model.dart';
import '../../presentation/controllers/notifications_controller.dart';
import '../../presentation/screens/notifications_screen.dart';
import '../../presentation/utils/notification_time_helper.dart';
import '../../../appointments/presentation/screens/my_appointments_screen.dart';
import '../../../doctor_dashboard/presentation/controllers/doctor_appointments_controller.dart';
import '../../../doctor_dashboard/presentation/controllers/doctor_navigation_controller.dart';
import '../../../doctor_dashboard/presentation/screens/doctor_reviews_screen.dart';
import '../../../../core/services/notification_router.dart';
import '../../../../core/theme/app_colors.dart';

class NotificationDropdownWidget extends StatelessWidget {
  const NotificationDropdownWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final NotificationsController controller =
        Get.isRegistered<NotificationsController>()
            ? Get.find<NotificationsController>()
            : Get.put(NotificationsController(), permanent: true);

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Get.back(),
              child: Container(color: Colors.black.withValues(alpha: 0.04)),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            left: 0,
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                builder: (_, v, child) => Opacity(
                  opacity: v,
                  child: Transform.translate(
                    offset: Offset(0, -10 * (1 - v)),
                    child: child,
                  ),
                ),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 380),
                  margin: const EdgeInsets.only(top: 72, right: 16, left: 16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.borderOf(context)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 32,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _header(context, controller),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 420),
                          child: Obx(() {
                            final latest = controller.latestFive;
                            if (latest.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 36, horizontal: 24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.notifications_none_rounded,
                                      size: 38,
                                      color: AppColors.textSecondaryOf(context)
                                          .withValues(alpha: 0.6),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      l10n.noNewNotifications,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            AppColors.textSecondaryOf(context),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }
                            return ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              shrinkWrap: true,
                              itemCount: latest.length,
                              separatorBuilder: (_, _) => Divider(
                                height: 1,
                                indent: 68,
                                endIndent: 16,
                                color: AppColors.borderOf(context),
                              ),
                              itemBuilder: (context, index) =>
                                  _buildItem(latest[index], controller, context),
                            );
                          }),
                        ),
                        _footer(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, NotificationsController controller) {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 12, 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderOf(context))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Obx(() {
              final unread = controller.unreadCount;
              return Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    l10n.notifications,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  if (unread > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.notifUnreadCount(unread),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                ],
              );
            }),
          ),
          Obx(() {
            if (controller.unreadCount == 0) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: CommonButton(
                onPressed: () => controller.markAllAsRead(),
                text: l10n.markAllRead,
                type: CommonButtonType.text,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                width: 0,
                height: 0,
                foregroundColor: accent,
                textStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
      ),
      child: SizedBox(
        width: double.infinity,
        child: CommonButton(
          onPressed: () {
            Get.back();
            Get.to(() => const NotificationsScreen());
          },
          text: AppLocalizations.of(context)!.viewAllNotifications,
          type: CommonButtonType.text,
          foregroundColor: accent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          icon: Icons.arrow_forward_rounded,
          iconPosition: IconPosition.right,
          textStyle: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
      ),
    );
  }

  (IconData, Color) _typeStyle(String type, BuildContext context) {
    switch (type) {
      case 'booking':
      case 'booking_confirmation':
        return (Icons.event_available_rounded,
            AppColors.primaryAccentOf(context));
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
          AppColors.textSecondaryOf(context)
        );
    }
  }

  Widget _buildItem(
    NotificationModel n,
    NotificationsController controller,
    BuildContext context,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);
    final style = _typeStyle(n.type, context);
    final tone = style.$2;

    final langCode = Get.locale?.languageCode ?? 'en';
    final title = n.getTitle(langCode);
    final body = n.getBody(langCode);
    final time =
        NotificationTimeHelper.getRelativeTime(n.createdAt, context: context);
    final unread = !n.isRead;

    Future<void> handleTap() async {
      if (!n.isRead) controller.markAsRead(n.id);

      if (n.type == 'review' && n.data['reviewId'] != null) {
        Get.back(); // close dropdown
        Get.to(
          () => const DoctorReviewsScreen(),
          arguments: {'highlightReviewId': n.data['reviewId'].toString()},
        );
        return;
      }

      if (n.type == 'message' && n.data.isNotEmpty) {
        Get.back(); // close dropdown
        NotificationRouter.handleNotificationTap(n.data);
        return;
      }

      if (n.data.isNotEmpty &&
          n.data['bookingId'] != null &&
          n.data['bookingId'].toString().isNotEmpty) {
        Get.back(); // close dropdown

        Get.dialog(
          Center(child: CommonLoadingIndicator(color: accent)),
          barrierDismissible: false,
          barrierColor: AppColors.black12,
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
    }

    return InkWell(
      onTap: handleTap,
      child: Container(
        color: unread ? accent.withValues(alpha: 0.05) : Colors.transparent,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(style.$1, size: 20, color: tone),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                unread ? FontWeight.w800 : FontWeight.w700,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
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
                  if (body.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (unread) ...[
              const SizedBox(width: 8),
              Container(
                margin: const EdgeInsets.only(top: 5),
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
            ],
          ],
        ),
      ),
    );
  }
}