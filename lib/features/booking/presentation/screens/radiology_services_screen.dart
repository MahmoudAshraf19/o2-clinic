import 'package:o2_clinic/common/widgets/common_empty_state.dart';
import 'package:o2_clinic/core/theme/app_tokens.dart';
import 'package:o2_clinic/core/widgets/o2_card.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:flutter/material.dart';
import '../../../../common/widgets/common_button.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../services/data/models/radiology_category_model.dart';
import '../controllers/radiology_services_controller.dart';
import 'radiology_profile_screen.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class RadiologyServicesScreen extends StatefulWidget {
  final VoidCallback? onBack;

  const RadiologyServicesScreen({super.key, this.onBack});

  @override
  State<RadiologyServicesScreen> createState() =>
      _RadiologyServicesScreenState();
}

class _RadiologyServicesScreenState extends State<RadiologyServicesScreen>
    with AutomaticKeepAliveClientMixin {
  final RadiologyServicesController c = Get.put(
    RadiologyServicesController(),
    permanent: true,
  );

  int expandedIndex = -1;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2PageAppBar(
        title: l10n.radiologyServices,
        subtitle: l10n.chooseImagingService,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    return Obx(() {
      if (c.loading) {
        return const Center(child: CommonLoadingIndicator());
      }

      if (c.error.isNotEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AppLocalizations.of(context)!.somethingWentWrong,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimaryOf(context),
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  c.error,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondaryOf(context),
                      ),
                ),
                const SizedBox(height: 14),
                CommonButton(
                  onPressed: () => c.load(forceRefresh: true),
                  text: AppLocalizations.of(context)!.retry,
                  type: CommonButtonType.primary,
                ),
              ],
            ),
          ),
        );
      }

      final services = c.services;
      if (services.isEmpty) {
        return CommonEmptyState(
          icon: Icons.medical_services_outlined,
          title: AppLocalizations.of(context)!.noServicesFound,
        );
      }

      return ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        itemCount: services.length,
        itemBuilder: (context, index) {
          final service = services[index];
          return _buildRadiologyCard(index: index, service: service);
        },
      );
    });
  }

  Widget _buildRadiologyCard({
    required int index,
    required RadiologyCategoryModel service,
  }) {
    final bool isExpanded = expandedIndex == index;
    final accent = AppColors.primaryAccentOf(context);

    return O2Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(14),
      borderRadius: AppRadius.lgAll,
      borderColor: isExpanded
          ? accent.withValues(alpha: 0.45)
          : AppColors.borderOf(context),
      onTap: () {
        O2Nav.to(
          () => RadiologyProfileScreen(service: service),
          type: O2TransitionType.fadeScale,
        );
      },
      child: Row(
        children: [
          _ServiceImage(
            urlOrAsset: service.image,
            isHighlighted: isExpanded,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.getName(Get.locale?.languageCode ?? 'en'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context)!.availableDaysCount(
                    service.availabilityDay.length.toString(),
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(context),
                        fontWeight: FontWeight.w500,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
            color: AppColors.textSecondaryOf(context),
            size: 22,
          ),
        ],
      ),
    );
  }

  // The bottom cross-fade and button section is deleted as we are navigating now.
}

// ✅ Image Widget - يشتغل مع assets أو network وبـ fallback (مفيش crash)
class _ServiceImage extends StatelessWidget {
  final String urlOrAsset;
  final bool isHighlighted;

  const _ServiceImage({required this.urlOrAsset, required this.isHighlighted});

  bool get _isNetwork => urlOrAsset.trim().startsWith("http");

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      width: 82,
      height: 82,
      decoration: BoxDecoration(
        color: AppColors.elevatedSurfaceOf(context),
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppShadows.soft(context),
        border: Border.all(
          color: isHighlighted
              ? accent.withValues(alpha: 0.4)
              : AppColors.transparent,
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: _isNetwork
          ? CachedImageWidget(
              imageUrl: urlOrAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const _ImageFallback(
                icon: Icons.image_not_supported_outlined,
              ),
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const _ImageFallback(icon: Icons.hourglass_bottom_rounded),
            )
          : Image.asset(
              urlOrAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const _ImageFallback(
                icon: Icons.image_not_supported_outlined,
              ),
            ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  final IconData icon;

  const _ImageFallback({required this.icon});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    return Container(
      color: AppColors.elevatedSurfaceOf(context),
      alignment: Alignment.center,
      child: Icon(
        icon,
        color: accent.withValues(alpha: 0.65),
        size: 28,
      ),
    );
  }
}
