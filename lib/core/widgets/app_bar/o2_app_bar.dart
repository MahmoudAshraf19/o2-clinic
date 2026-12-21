import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/theme/app_tokens.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';

import '../../../common/controllers/global_auth_controller.dart';
import '../../../core/utils/name_utils.dart';
import '../../../features/dashboard/presentation/tour/dashboard_tour_targets.dart';
import '../../../features/notifications/presentation/controllers/notifications_controller.dart';
import '../../../features/notifications/presentation/widgets/notification_dropdown_widget.dart';
import '../../../l10n/app_localizations.dart';
import '../../routes/app_routes.dart';

class O2AppBar extends StatelessWidget implements PreferredSizeWidget {
  const O2AppBar({super.key, this.onNotificationTap});

  final VoidCallback? onNotificationTap;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    final globalAuth = Get.find<GlobalAuthController>();
    final isDark = AppColors.isDark(context);
    final accent = AppColors.primaryAccentOf(context);
    final l10n = AppLocalizations.of(context)!;

    return Obx(() {
      final user = globalAuth.currentUserData.value;
      final firebaseUser = FirebaseAuth.instance.currentUser;
      final isGuest = firebaseUser == null || firebaseUser.isAnonymous;
      final extractedFirstName = NameUtils.partsFromUserMap(user).firstName;
      final firstName = extractedFirstName.isNotEmpty
          ? extractedFirstName
          : NameUtils.splitFullName(firebaseUser?.displayName).firstName;
      final isolatedFirstName =
          firstName.isNotEmpty ? '\u2068$firstName\u2069' : '';
      final image = user?['image'];

      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(
            bottom: BorderSide(
              color: AppColors.borderOf(context).withValues(alpha: 0.7),
              width: 1,
            ),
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
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (isGuest) {
                        Get.toNamed(AppRoutes.login);
                      }
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: accent.withValues(alpha: 0.25),
                              width: 1.5,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: isGuest ||
                                  image == null ||
                                  image.toString().trim().isEmpty
                              ? Icon(Icons.person_rounded, color: accent, size: 22)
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
                                    if (loadingProgress == null) return child;
                                    return Center(
                                      child: CommonLoadingIndicator(
                                        size: 18,
                                        strokeWidth: 2,
                                        value: loadingProgress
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
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      isGuest || isolatedFirstName.isEmpty
                                          ? l10n.helloGuest
                                          : l10n.hiName(isolatedFirstName),
                                      textDirection: Directionality.of(context),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimaryOf(context),
                                        height: 1.15,
                                      ),
                                    ),
                                  ),
                                  if (isGuest) ...[
                                    const SizedBox(width: 6),
                                    Icon(
                                      Icons.login_rounded,
                                      size: 15,
                                      color: accent,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isGuest
                                    ? l10n.tapToSignIn
                                    : l10n.yourHealthComesFirst,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: isGuest
                                      ? accent
                                      : AppColors.textSecondaryOf(context),
                                  height: 1.15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Material(
                  color: AppColors.surfaceOf(context),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      if (onNotificationTap != null) {
                        onNotificationTap!();
                      } else {
                        Get.dialog(
                          const NotificationDropdownWidget(),
                          barrierColor: Colors.black.withValues(alpha: 0.15),
                        );
                      }
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          key: DashboardTourTargets.of(context).notificationsKey,
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.borderOf(context)),
                            boxShadow: AppShadows.soft(context),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.notifications_outlined,
                            size: 21,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.brandBlue,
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
                            top: -2,
                            end: -2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.error,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Theme.of(context).scaffoldBackgroundColor,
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
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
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
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
