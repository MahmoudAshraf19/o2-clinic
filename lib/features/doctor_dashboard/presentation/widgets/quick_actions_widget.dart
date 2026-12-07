import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../controllers/doctor_appointments_controller.dart';
import '../controllers/doctor_navigation_controller.dart';
import '../screens/doctor_reviews_screen.dart';
import '../screens/doctor_statistics_screen.dart';

class QuickActionsWidget extends StatelessWidget {
  const QuickActionsWidget({super.key});

  int _getTodaysAppointmentsCount(DoctorAppointmentsController ctrl) {
    final now = DateTime.now();
    int count = 0;
    for (var doc in ctrl.bookings) {
      final data = doc.data() as Map<String, dynamic>?;
      if (data != null && data['schedule'] != null) {
        final dateStr = data['schedule']['date'] as String?;
        if (dateStr != null && dateStr.isNotEmpty) {
          try {
            final dt = DateTime.parse(dateStr);
            if (dt.year == now.year &&
                dt.month == now.month &&
                dt.day == now.day) {
              count++;
            }
          } catch (_) {}
        }
      }
    }
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ctrl = Get.put(DoctorAppointmentsController());
    final accent = AppColors.primaryAccentOf(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.quickActions,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimaryOf(context),
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 14),
          Obx(() {
            final _ = ctrl.bookings.length;
            final count = _getTodaysAppointmentsCount(ctrl);

            return Column(
              children: [
                // Primary hero action: Today's Appointments
                Material(
                  color: Colors.transparent,
                  borderRadius: AppRadius.lgAll,
                  child: InkWell(
                    borderRadius: AppRadius.lgAll,
                    onTap: () {
                      final navCtrl = Get.find<DoctorNavigationController>();
                      navCtrl.changeIndex(1);
                      final apptCtrl = Get.put(DoctorAppointmentsController());
                      apptCtrl.setSelectedTargetDate(DateTime.now());
                      apptCtrl.targetStatus.value = 'upcoming';
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.brandBlue, AppColors.primaryDark],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: AppRadius.lgAll,
                        boxShadow: AppShadows.primaryButton,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.pureWhite.withValues(alpha: 0.16),
                              borderRadius: AppRadius.smAll,
                            ),
                            child: const Icon(
                              Icons.calendar_today_rounded,
                              color: AppColors.pureWhite,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              l10n.todaysAppointments,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.pureWhite,
                              ),
                            ),
                          ),
                          if (count > 0) ...[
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
                                '$count',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.scaffoldDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: AppColors.pureWhite,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Secondary 3-column workspace actions
                Row(
                  children: [
                    Expanded(
                      child: _WorkspaceActionTile(
                        icon: Icons.bar_chart_rounded,
                        label: l10n.statistics,
                        accent: accent,
                        onTap: () => Get.to(() => const DoctorStatisticsScreen()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _WorkspaceActionTile(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: l10n.messages,
                        accent: AppColors.vibrantCyan,
                        onTap: () =>
                            Get.find<DoctorNavigationController>().changeIndex(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _WorkspaceActionTile(
                        icon: Icons.star_outline_rounded,
                        label: l10n.reviewTitle,
                        accent: AppColors.warning,
                        onTap: () => Get.to(() => const DoctorReviewsScreen()),
                      ),
                    ),
                  ],
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _WorkspaceActionTile extends StatelessWidget {
  const _WorkspaceActionTile({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return Material(
      color: AppColors.surfaceOf(context),
      borderRadius: AppRadius.lgAll,
      child: InkWell(
        borderRadius: AppRadius.lgAll,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.borderOf(context)),
            boxShadow: AppShadows.soft(context),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: AppRadius.smAll,
                ),
                child: Icon(icon, size: 20, color: accent),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
