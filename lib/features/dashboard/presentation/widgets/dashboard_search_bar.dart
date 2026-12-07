import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../search/presentation/screens/global_search_screen.dart';

class DashboardSearchBar extends StatelessWidget {
  const DashboardSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = AppColors.primaryAccentOf(context);

    return Material(
      color: AppColors.surfaceOf(context),
      borderRadius: AppRadius.xlAll,
      child: InkWell(
        onTap: () {
          Get.to(() => const GlobalSearchScreen(), transition: Transition.fadeIn);
        },
        borderRadius: AppRadius.xlAll,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: AppRadius.xlAll,
            border: Border.all(color: AppColors.borderOf(context)),
            boxShadow: AppShadows.soft(context),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: AppRadius.smAll,
                ),
                child: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  AppLocalizations.of(context)!.searchDoctorServiceClinic,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondaryOf(context),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.tune_rounded,
                size: 18,
                color: AppColors.textSecondaryOf(context).withValues(alpha: 0.7),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
