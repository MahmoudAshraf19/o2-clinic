import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/theme/app_tokens.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/navigation/widgets/navigation_tab_item.dart';
import '../controllers/doctor_navigation_controller.dart';

class DoctorBottomNavigationBar extends StatelessWidget {
  const DoctorBottomNavigationBar({super.key});

  @override
  Widget build(BuildContext context) {
    final DoctorNavigationController controller =
        Get.find<DoctorNavigationController>();
    final isDark = AppColors.isDark(context);
    final l10n = AppLocalizations.of(context)!;

    return SafeArea(
      top: false,
      bottom: false,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Obx(() {
                final int index = controller.currentIndex.value;

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: NavigationTabItem(
                        icon: Icons.home_rounded,
                        label: l10n.doctorHome,
                        isActive: index == 0,
                        onTap: () => controller.changeIndex(0),
                      ),
                    ),
                    Expanded(
                      child: NavigationTabItem(
                        icon: Icons.calendar_month_rounded,
                        label: l10n.doctorAppointments,
                        isActive: index == 1,
                        onTap: () => controller.changeIndex(1),
                      ),
                    ),
                    Expanded(
                      child: NavigationTabItem(
                        icon: Icons.chat_rounded,
                        label: l10n.doctorChats,
                        isActive: index == 2,
                        onTap: () => controller.changeIndex(2),
                      ),
                    ),
                    Expanded(
                      child: NavigationTabItem(
                        icon: Icons.person_rounded,
                        label: l10n.doctorProfile,
                        isActive: index == 3,
                        onTap: () => controller.changeIndex(3),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
