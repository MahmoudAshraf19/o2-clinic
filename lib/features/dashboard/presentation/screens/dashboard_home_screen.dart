import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../controllers/dashboard_controller.dart';
import '../controllers/home_feed_controller.dart';
import '../tour/dashboard_tour_targets.dart';
import '../widgets/home/home_banners.dart';
import '../widgets/home/home_doctors_section.dart';
import '../widgets/home/home_next_appointment.dart';
import '../widgets/home/home_search_bar.dart';
import '../widgets/home/home_services_grid.dart';

/// Patient home, ordered by what the patient needs first:
/// search, their next visit, services, offers, doctors, links.
class DashboardHomeScreen extends StatefulWidget {
  const DashboardHomeScreen({super.key});

  @override
  State<DashboardHomeScreen> createState() => _DashboardHomeScreenState();
}

class _DashboardHomeScreenState extends State<DashboardHomeScreen> {
  late final DashboardController _dashboard = Get.find<DashboardController>();
  late final HomeFeedController _feed;

  @override
  void initState() {
    super.initState();
    _feed = Get.isRegistered<HomeFeedController>()
        ? Get.find<HomeFeedController>()
        : Get.put(HomeFeedController());
  }

  Future<void> _refresh() =>
      Future.wait([_dashboard.loadDashboard(), _feed.reload()]);

  @override
  Widget build(BuildContext context) {
    final tourKeys = DashboardTourTargets.of(context);
    return RefreshIndicator(
      color: AppColors.primaryAccentOf(context),
      backgroundColor: AppColors.surfaceOf(context),
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.only(top: AppSpacing.md, bottom: 48),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: AppSpacing.screenPadding,
                  child: HomeSearchBar(key: tourKeys.searchBarKey),
                ),
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding: AppSpacing.screenPadding,
                  child: HomeNextAppointment(
                    key: tourKeys.nextAppointmentKey,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                HomeServicesGrid(key: tourKeys.overviewServicesKey),
                const HomeOffers(),
                const HomeDoctorsSection(),
                const HomeLinks(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
