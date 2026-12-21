import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_empty_state.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/common_text_field.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:o2_clinic/core/routes/app_routes.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/theme/app_tokens.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../booking/presentation/screens/cosmetic_booking_screen.dart';
import '../../../booking/presentation/screens/radiology_profile_screen.dart';
import '../../../doctors/presentation/screens/all_doctor_profile_page.dart';
import '../controllers/global_search_controller.dart';
import '../widgets/search_result_tile.dart';

class GlobalSearchScreen extends StatelessWidget {
  const GlobalSearchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(GlobalSearchController());
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: AppColors.surfaceOf(context),
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: AppSpacing.md,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: AppColors.borderOf(context),
          ),
        ),
        title: Row(
          children: [
            O2BackButton(onTap: () => Get.back()),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: CommonTextField(
                controller: controller.textController,
                autofocus: true,
                onChanged: controller.onSearchChanged,
                onSubmitted: controller.submitSearch,
                hint: l10n.globalSearchHint,
                type: CommonTextFieldType.search,
                showBorder: false,
                filled: false,
              ),
            ),
          ],
        ),
        actions: [
          Obx(() {
            if (controller.query.value.isNotEmpty) {
              return IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  color: AppColors.textSecondaryOf(context),
                  size: 20,
                ),
                onPressed: () {
                  controller.textController.clear();
                  controller.onSearchChanged('');
                },
              );
            }
            return const SizedBox.shrink();
          }),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Obx(() {
        if (controller.isLoading.value) {
          return Center(
            child: CommonLoadingIndicator(
              color: AppColors.primaryAccentOf(context),
            ),
          );
        }

        if (controller.query.value.isEmpty) {
          return _buildRecentSearches(context, controller, l10n);
        }

        final hasResults =
            controller.filteredDoctors.isNotEmpty ||
            controller.filteredSpecialties.isNotEmpty ||
            controller.filteredRadiology.isNotEmpty ||
            controller.filteredCosmetics.isNotEmpty;

        if (!hasResults) {
          return CommonEmptyState(
            icon: Icons.search_off_rounded,
            title: l10n.noResultsFound,
          );
        }

        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (controller.filteredDoctors.isNotEmpty) ...[
              _buildSectionHeader(context, l10n.doctors),
              ...controller.filteredDoctors.map((d) {
                final doctorName = d.name(lang);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: SearchResultTile(
                    title: doctorName,
                    subtitle: d.specialty,
                    imageUrl: d.image,
                    icon: Icons.person_rounded,
                    onTap: () {
                      controller.submitSearch(doctorName);
                      O2Nav.to(
                        () => DoctorProfilePage(doctor: d),
                        type: O2TransitionType.fadeScale,
                      );
                    },
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.md),
            ],
            if (controller.filteredSpecialties.isNotEmpty) ...[
              _buildSectionHeader(context, l10n.specialties),
              ...controller.filteredSpecialties.map((s) {
                final term = s.getLocalizedName(lang);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: SearchResultTile(
                    title: term,
                    subtitle: l10n.medicalDepartment,
                    imageUrl: s.image,
                    icon: Icons.medical_services_rounded,
                    onTap: () {
                      controller.submitSearch(term);
                      Get.toNamed(AppRoutes.departmentDoctors, arguments: s);
                    },
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.md),
            ],
            if (controller.filteredRadiology.isNotEmpty) ...[
              _buildSectionHeader(context, l10n.radiologyServices),
              ...controller.filteredRadiology.map((r) {
                final radName = r.getName(lang);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: SearchResultTile(
                    title: radName,
                    subtitle: l10n.radiologyService,
                    icon: Icons.personal_injury_rounded,
                    onTap: () {
                      controller.submitSearch(radName);
                      O2Nav.to(
                        () => RadiologyProfileScreen(service: r),
                        type: O2TransitionType.fadeScale,
                      );
                    },
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.md),
            ],
            if (controller.filteredCosmetics.isNotEmpty) ...[
              _buildSectionHeader(context, l10n.cosmeticServices),
              ...controller.filteredCosmetics.map((c) {
                final cosName = c.getName(lang);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: SearchResultTile(
                    title: cosName,
                    subtitle: l10n.cosmeticService,
                    icon: Icons.face_retouching_natural_rounded,
                    onTap: () {
                      controller.submitSearch(cosName);
                      O2Nav.to(
                        () => CosmeticBookingScreen(model: c),
                        type: O2TransitionType.fadeScale,
                      );
                    },
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.md),
            ],
          ],
        );
          }),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        bottom: AppSpacing.sm,
        start: AppSpacing.xxs,
        end: AppSpacing.xxs,
      ),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.primaryAccentOf(context),
            ),
      ),
    );
  }

  Widget _buildRecentSearches(
    BuildContext context,
    GlobalSearchController controller,
    AppLocalizations l10n,
  ) {
    if (controller.recentSearches.isEmpty) {
      return CommonEmptyState(
        icon: Icons.search_rounded,
        title: l10n.searchClinicPrompt,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.recentSearches,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimaryOf(context),
                  ),
            ),
            CommonButton(
              onPressed: controller.clearRecentSearches,
              text: l10n.clearAll,
              type: CommonButtonType.text,
              padding: EdgeInsets.zero,
              foregroundColor: AppColors.error,
              textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: 10,
          children: controller.recentSearches
              .map((term) => _buildRecentChip(context, term, controller))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildRecentChip(
    BuildContext context,
    String term,
    GlobalSearchController controller,
  ) {
    return InkWell(
      onTap: () {
        controller.textController.text = term;
        controller.onSearchChanged(term);
      },
      borderRadius: AppRadius.pillAll,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.elevatedSurfaceOf(context),
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.history_rounded,
              size: 14,
              color: AppColors.textSecondaryOf(context),
            ),
            const SizedBox(width: 6),
            Text(
              term,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimaryOf(context),
                  ),
            ),
            const SizedBox(width: AppSpacing.xs),
            GestureDetector(
              onTap: () => controller.removeRecentSearch(term),
              child: Icon(
                Icons.close_rounded,
                size: 14,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
