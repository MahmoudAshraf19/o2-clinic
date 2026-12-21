import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../../core/motion/app_transitions.dart';
import '../../../../../core/routes/app_routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_tokens.dart';
import '../../../../appointments/presentation/screens/my_appointments_screen.dart';
import '../../../../booking/presentation/screens/booking_screen.dart';
import '../../../../booking/presentation/screens/cosmetic_services_screen.dart';
import '../../../../booking/presentation/screens/lab_tests_screen.dart';
import '../../../../booking/presentation/screens/radiology_services_screen.dart';
import '../../../../services/presentation/screens/medical_devices_screen.dart';
import '../../../data/models/dashboard_quick_action_model.dart';
import '../../controllers/dashboard_controller.dart';
import 'home_section_header.dart';

/// Services enabled from Firestore (main_buttons_settings).
class HomeServicesGrid extends StatelessWidget {
  const HomeServicesGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<DashboardController>();

    return Obx(() {
      final items = controller.quickActions.toList();
      if (items.isEmpty) return const SizedBox.shrink();

      // Tile height follows the user's text size.
      final textScale = MediaQuery.textScalerOf(context).scale(12) / 12;

      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        child: Column(
          children: [
            HomeSectionHeader(
              title: AppLocalizations.of(context)!.homeServices,
            ),
            const SizedBox(height: AppSpacing.xs),
            Padding(
              padding: AppSpacing.screenPadding,
              child: LayoutBuilder(
                builder: (context, constraints) => GridView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: constraints.maxWidth >= 560 ? 6 : 3,
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    mainAxisExtent: 70 + 36 * textScale,
                  ),
                  itemBuilder: (_, i) => _ServiceTile(item: items[i]),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.item});

  final DashboardQuickActionModel item;

  void _open() {
    switch (item.id) {
      case 'appointments':
        Get.to(() => const MyAppointmentsScreen());
      case 'location':
        O2Nav.to(() => const BookingScreen(showBackButton: true), type: O2TransitionType.fadeScale);
      case 'doctor':
        Get.toNamed(AppRoutes.allDoctors);
      case 'radiology':
        Get.to(() => const RadiologyServicesScreen());
      case 'medical_device':
        Get.to(() => const MedicalDevicesScreen());
      case 'cosmetic':
        Get.to(() => const CosmeticServicesScreen());
      case 'lab':
        Get.to(() => const LabTestsScreen());
    }
  }

  String _title(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    String pick(String en, String ar, String he) =>
        lang == 'ar' ? ar : (lang == 'he' ? he : en);

    return switch (item.id) {
      'location' => pick('Book Service', 'احجز خدمة', 'הזמן שירות'),
      'doctor' => pick('Find Doctor', 'ابحث عن طبيب', 'חפש רופא'),
      'radiology' => pick('Radiology', 'حجز أشعة', 'רדיולוגיה'),
      'lab' => pick('Lab Tests', 'تحاليل', 'בדיקות מעבדה'),
      'medical_device' => pick(
        'Medical Devices',
        'أجهزة طبية',
        'מכשירים רפואיים',
      ),
      'cosmetic' => pick('Cosmetics', 'التجميل', 'קוסמטיקה'),
      'appointments' => pick('My Appointments', 'مواعيدي', 'התורים שלי'),
      _ => item.title.replaceAll('\n', ' '),
    };
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    return Material(
      color: AppColors.surfaceOf(context),
      borderRadius: AppRadius.lgAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _open,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                item.imagePath,
                width: 30,
                height: 30,
                colorFilter: ColorFilter.mode(accent, BlendMode.srcIn),
              ),
              const SizedBox(height: AppSpacing.xs),
              Flexible(
                child: Text(
                  _title(context),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
