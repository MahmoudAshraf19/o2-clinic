import 'package:o2_clinic/core/widgets/cached_image_widget.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:get/get.dart';
import '../controllers/doctor_navigation_controller.dart';
import '../../../../features/notifications/presentation/controllers/notifications_controller.dart';
import '../../../../features/notifications/presentation/widgets/notification_dropdown_widget.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class DoctorAppBar extends StatelessWidget implements PreferredSizeWidget {
  const DoctorAppBar({super.key, this.onNotificationTap});

  final VoidCallback? onNotificationTap;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final doctorNav = Get.find<DoctorNavigationController>();

    return Obx(() {
      final user = doctorNav.doctorData.value;

      final locale = Get.locale?.languageCode ?? 'en';
      final drName = locale == 'ar'
          ? (user?['name_ar'] ?? 'طبيب')
          : (locale == 'he'
                ? (user?['name_he'] ?? 'רוֹפֵא')
                : (user?['name_en'] ?? 'Doctor'));

      final image = user?['image'];

      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          border: Border(
            bottom: BorderSide(color: AppColors.borderOf(context), width: 1),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {},
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.borderOf(context),
                              width: 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child:
                              image == null || image.toString().trim().isEmpty
                              ? Icon(Icons.person, color: accent)
                              : CachedImageWidget(
                                  imageUrl: image.toString(),
                                  key: ValueKey(image.toString()),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Image.asset(
                                      'assets/icons/user.png',
                                      fit: BoxFit.cover,
                                    );
                                  },
                                  loadingBuilder:
                                      (context, child, loadingProgress) {
                                        if (loadingProgress == null) {
                                          return child;
                                        }
                                        return Center(
                                          child: CommonLoadingIndicator(
                                            strokeWidth: 2,
                                            value:
                                                loadingProgress
                                                        .expectedTotalBytes !=
                                                    null
                                                ? loadingProgress
                                                          .cumulativeBytesLoaded /
                                                      loadingProgress
                                                          .expectedTotalBytes!
                                                : null,
                                          ),
                                        );
                                      },
                                ),
                        ),
                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.hiName(drName),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimaryOf(
                                              context,
                                            ),
                                            height: 1.1,
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                DateFormat(
                                  'd MMMM, yyyy',
                                ).format(DateTime.now()),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondaryOf(context),
                                      height: 1.1,
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                GestureDetector(
                  onTap: () {
                    if (onNotificationTap != null) {
                      onNotificationTap!();
                    } else {
                      Get.dialog(
                        const NotificationDropdownWidget(),
                        barrierColor: AppColors.transparent,
                      );
                    }
                  },
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.elevatedSurfaceOf(context),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.notifications_none,
                          size: 20,
                          color: accent,
                        ),
                      ),
                      Obx(() {
                        final notificationsController =
                            Get.isRegistered<NotificationsController>()
                            ? Get.find<NotificationsController>()
                            : Get.put(
                                NotificationsController(),
                                permanent: true,
                              );
                        final unreadCount = notificationsController
                            .notifications
                            .where((n) => !n.isRead)
                            .length;
                        if (unreadCount == 0) {
                          return const SizedBox.shrink();
                        }

                        final displayCount = unreadCount > 99
                            ? '99+'
                            : unreadCount.toString();

                        return PositionedDirectional(
                          top: -4,
                          end: -4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.error,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.surfaceOf(context),
                                width: 1.5,
                              ),
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 18,
                              minHeight: 18,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              displayCount,
                              style: const TextStyle(
                                color: AppColors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                height: 1,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
