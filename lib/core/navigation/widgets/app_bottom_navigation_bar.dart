import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../features/dashboard/presentation/tour/dashboard_tour_targets.dart';
import '../controllers/navigation_controller.dart';
import 'navigation_book_button.dart';
import 'navigation_tab_item.dart';

class AppBottomNavigationBar extends StatelessWidget {
  const AppBottomNavigationBar({super.key});

  @override
  Widget build(BuildContext context) {
    final NavigationController controller = Get.find<NavigationController>();
    final isDark = AppColors.isDark(context);
    final l10n = AppLocalizations.of(context)!;
    final tourKeys = DashboardTourTargets.of(context);

    return SafeArea(
      top: false,
      bottom: false,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(28),
            ),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                constraints: const BoxConstraints(minHeight: 74),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurface.withValues(alpha: 0.94)
                      : AppColors.pureWhite.withValues(alpha: 0.94),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border(
                    top: BorderSide(
                      color: AppColors.borderOf(context),
                      width: 1,
                    ),
                  ),
                  boxShadow: AppShadows.floatingBar(context),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Obx(() {
                    final int index = controller.currentIndex.value;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: NavigationTabItem(
                            icon: Icons.home_rounded,
                            label: l10n.home,
                            isActive: index == 0,
                            onTap: () => controller.changeTab(0),
                          ),
                        ),
                        Expanded(
                          child: NavigationTabItem(
                            icon: Icons.medical_services_rounded,
                            label: l10n.doctors,
                            isActive: index == 1,
                            onTap: () => controller.changeTab(1),
                          ),
                        ),
                        Expanded(
                          child: _BookTabLabel(
                            isActive: index == 2,
                            onTap: () => controller.changeTab(2),
                          ),
                        ),
                        Expanded(
                          child: NavigationTabItem(
                            icon: Icons.support_agent_rounded,
                            label: l10n.contactUs,
                            isActive: index == 3,
                            onTap: () => controller.changeTab(3),
                          ),
                        ),
                        Expanded(
                          child: NavigationTabItem(
                            key: tourKeys.profileTabKey,
                            icon: Icons.person_rounded,
                            label: l10n.profile,
                            isActive: index == 4,
                            onTap: () => controller.changeTab(4),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ),
          Positioned(
            top: -20,
            left: 0,
            right: 0,
            child: Center(
              child: Obx(() {
                final bool isActive = controller.currentIndex.value == 2;
                return NavigationBookButton(
                  key: tourKeys.bookButtonKey,
                  isActive: isActive,
                  onTap: () => controller.changeTab(2),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _BookTabLabel extends StatelessWidget {
  const _BookTabLabel({required this.isActive, required this.onTap});

  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final Color color = isActive
        ? AppColors.primaryAccentOf(context)
        : (isDark ? AppColors.darkTextSecondary : AppColors.grey500);

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.mdAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 25),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                AppLocalizations.of(context)!.book,
                maxLines: 1,
                style: TextStyle(
                  fontSize: isActive ? 10.5 : 10,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
