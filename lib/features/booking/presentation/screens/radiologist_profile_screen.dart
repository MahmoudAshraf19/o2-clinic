import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_avatar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/theme/app_tokens.dart';
import 'package:o2_clinic/core/widgets/o2_card.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';

import '../../../services/data/models/radiologist_model.dart';

class RadiologistProfileScreen extends StatelessWidget {
  final RadiologistModel radiologist;

  const RadiologistProfileScreen({super.key, required this.radiologist});

  @override
  Widget build(BuildContext context) {
    final langCode = Get.locale?.languageCode ?? 'en';
    final name = radiologist.getName(langCode);
    final title = radiologist.getTitle(langCode);
    final desc = radiologist.getDesc(langCode);
    final price = radiologist.price;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2PageAppBar(title: name),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            children: [
              _buildDoctorHeader(context, name, title),
              const SizedBox(height: 18),
              if (desc.isNotEmpty) _buildAboutCard(context, langCode, desc),
              const SizedBox(height: 18),
              _buildPriceCard(context, langCode, price),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDoctorHeader(BuildContext context, String name, String title) {
    final accent = AppColors.primaryAccentOf(context);

    return O2Card(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderRadius: AppRadius.xlAll,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: accent.withValues(alpha: 0.25),
                width: 3,
              ),
            ),
            child: CommonAvatar(
              size: 104,
              imageUrl: radiologist.image.isNotEmpty ? radiologist.image : null,
              backgroundColor: AppColors.elevatedSurfaceOf(context),
              fallbackWidget: Image.asset(
                'assets/images/common/Doctor_avatar.jpg',
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutCard(BuildContext context, String langCode, String desc) {
    final accent = AppColors.primaryAccentOf(context);
    final label = langCode == 'ar'
        ? 'نبذة عن الطبيب'
        : (langCode == 'he' ? 'אודות הרופא' : 'About the Doctor');

    return O2Card(
      padding: const EdgeInsets.all(18),
      borderRadius: AppRadius.xlAll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_rounded, color: accent, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Text(
                label,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            desc,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.textSecondaryOf(context),
                  fontWeight: FontWeight.w500,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceCard(BuildContext context, String langCode, int price) {
    final accent = AppColors.primaryAccentOf(context);
    final label = langCode == 'ar'
        ? 'سعر الاستشارة'
        : (langCode == 'he' ? 'מחיר ייעוץ' : 'Consultation Price');

    return O2Card(
      padding: const EdgeInsets.all(18),
      borderRadius: AppRadius.xlAll,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(
                Icons.monetization_on_rounded,
                color: accent,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                label,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                    ),
              ),
            ],
          ),
          Text(
            '$price₪',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
          ),
        ],
      ),
    );
  }
}
