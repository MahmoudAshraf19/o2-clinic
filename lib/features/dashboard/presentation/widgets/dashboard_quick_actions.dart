import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../controllers/dashboard_controller.dart';
import '../../data/models/dashboard_quick_action_model.dart';

import '../../../appointments/presentation/screens/my_appointments_screen.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../booking/presentation/screens/radiology_services_screen.dart';
import '../../../booking/presentation/screens/cosmetic_services_screen.dart';
import '../../../booking/presentation/screens/lab_tests_screen.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../services/presentation/screens/medical_devices_screen.dart';

class DashboardQuickActions extends StatelessWidget {
  const DashboardQuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final DashboardController controller = Get.find<DashboardController>();

    return Obx(() {
      final items = controller.quickActions;

      if (items.isEmpty) {
        return const SizedBox.shrink();
      }

      return GridView.builder(
        itemCount: items.length,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.85,
        ),
        itemBuilder: (context, index) {
          final item = items[index];

          return _QuickActionCard(data: item);
        },
      );
    });
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({required this.data});

  final DashboardQuickActionModel data;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = AppColors.primaryAccentOf(context);

    return Material(
      color: AppColors.surfaceOf(context),
      borderRadius: AppRadius.xlAll,
      child: InkWell(
        borderRadius: AppRadius.xlAll,
        onTap: () {
          if (data.id == 'appointments') {
            Get.to(() => const MyAppointmentsScreen());
          } else if (data.id == 'location') {
            Get.to(() => const BookingScreen(showBackButton: true));
          } else if (data.id == 'doctor') {
            Get.toNamed(AppRoutes.allDoctors);
          } else if (data.id == 'radiology') {
            Get.to(() => const RadiologyServicesScreen());
          } else if (data.id == 'medical_device') {
            Get.to(() => const MedicalDevicesScreen());
          } else if (data.id == 'cosmetic') {
            Get.to(() => const CosmeticServicesScreen());
          } else if (data.id == 'lab') {
            Get.to(() => const LabTestsScreen());
          }
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: AppColors.borderOf(context)),
            boxShadow: AppShadows.soft(context),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
                    borderRadius: AppRadius.mdAll,
                  ),
                  child: SvgPicture.asset(
                    data.imagePath,
                    fit: BoxFit.contain,
                    colorFilter: ColorFilter.mode(
                      accent,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: Text(
                    _getLocalizedTitle(context),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimaryOf(context),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.18,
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

  String _getLocalizedTitle(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    if (data.id == 'location') return lang == 'ar' ? 'موقعنا' : lang == 'he' ? 'המיקום\nשלנו' : 'Our\nLocation';
    if (data.id == 'doctor') return lang == 'ar' ? 'ابحث عن\nطبيب' : lang == 'he' ? 'חפש\nרופא' : 'Find\nDoctor';
    if (data.id == 'radiology') return lang == 'ar' ? 'حجز\nأشعة' : lang == 'he' ? 'הזמנת\nרדיולוגיה' : 'Radiology\nBooking';
    if (data.id == 'lab') return lang == 'ar' ? 'تحاليل\nمخبرية' : lang == 'he' ? 'בדיקות\nמעבדה' : 'Lab\nTests';
    if (data.id == 'cosmetic') return lang == 'ar' ? 'حجز\nتجميل' : lang == 'he' ? 'הזמנת\nקוסמטיקה' : 'Cosmetic\nBooking';
    if (data.id == 'appointments') return lang == 'ar' ? 'مواعيدي' : lang == 'he' ? 'התורים\nשלי' : 'My\nAppointments';
    return data.title;
  }
}
