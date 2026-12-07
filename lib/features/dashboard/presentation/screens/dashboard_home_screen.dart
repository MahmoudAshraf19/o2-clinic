import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_colors.dart';
import '../controllers/dashboard_controller.dart';
import '../widgets/dashboard_discount_banners.dart';
import '../widgets/dashboard_doctors_section.dart';
import '../widgets/dashboard_external_link_banners.dart';
import '../widgets/dashboard_quick_actions.dart';
import '../widgets/dashboard_search_bar.dart';

class DashboardHomeScreen extends StatelessWidget {
  const DashboardHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<DashboardController>();

    return RefreshIndicator(
      color: AppColors.primaryAccentOf(context),
      backgroundColor: AppColors.surfaceOf(context),
      onRefresh: () => controller.loadDashboard(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardSearchBar(),
            SizedBox(height: 18),
            DiscountBannersSection(),
            SizedBox(height: 22),
            DashboardQuickActions(),
            SizedBox(height: 22),
            ExternalLinkBannersSection(),
            SizedBox(height: 26),
            DashboardDoctorsSection(),
          ],
        ),
      ),
    );
  }
}
