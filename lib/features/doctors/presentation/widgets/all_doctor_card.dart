import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../common/widgets/common_button.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../chat_doctors/presentation/screens/patient_chat_screen.dart';
import '../../../dashboard/presentation/controllers/dashboard_controller.dart';

class DoctorCard extends StatelessWidget {
  const DoctorCard({
    super.key,
    required this.doctor,
    required this.onViewProfile,
    required this.onBook,
    this.localizedSpecialty,
    this.heroTag,
  });

  final DoctorModel doctor;
  final VoidCallback onViewProfile;
  final VoidCallback onBook;
  final String? localizedSpecialty;
  final String? heroTag;

  String _name(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar' && doctor.nameAr.isNotEmpty) return doctor.nameAr;
    if (lang == 'he' && doctor.nameHe.isNotEmpty) return doctor.nameHe;
    return doctor.nameEn;
  }

  String _title(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar' && doctor.titleAr.isNotEmpty) return doctor.titleAr;
    if (lang == 'he' && doctor.titleHe.isNotEmpty) return doctor.titleHe;
    return doctor.titleEn;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final title = _title(context);
    final lang = Localizations.localeOf(context).languageCode;
    String specialty = (localizedSpecialty ?? '').trim();
    if (specialty.isEmpty || specialty.contains('_')) {
      if (Get.isRegistered<DashboardController>()) {
        specialty = Get.find<DashboardController>()
            .getLocalizedSpecialty(doctor.specialty, lang);
      } else {
        specialty = doctor.specialty;
      }
    }

    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 420),
      tween: Tween(begin: 0, end: 1),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - value)),
          child: child,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.borderOf(context)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.0 : 0.06),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onViewProfile,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildImage(context),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    _name(context),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      height: 1.22,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimaryOf(context),
                                    ),
                                  ),
                                ),
                                if (doctor.isTopRateEnable) ...[
                                  const SizedBox(width: 8),
                                  _topBadge(),
                                ],
                              ],
                            ),
                            if (title.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: AppFonts.inter,
                                  fontSize: 12.5,
                                  height: 1.3,
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (specialty.trim().isNotEmpty)
                                  _chip(
                                    context,
                                    Icons.medical_services_outlined,
                                    specialty,
                                    accent,
                                  ),
                                _chip(
                                  context,
                                  Icons.workspace_premium_rounded,
                                  '${doctor.yearsExperience} ${l10n.years}',
                                  AppColors.textSecondaryOf(context),
                                  neutral: true,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () =>
                            Get.to(() => PatientChatScreen(doctor: doctor)),
                        child: Container(
                          width: 46,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Tooltip(
                            message: l10n.chatMessage,
                            child: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 20,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: CommonButton(
                          onPressed: onViewProfile,
                          text: l10n.viewProfile,
                          type: CommonButtonType.outline,
                          height: 44,
                          borderRadius: BorderRadius.circular(14),
                          foregroundColor:
                              isDark ? AppColors.white : AppColors.primary,
                          borderColor: isDark
                              ? AppColors.white.withValues(alpha: 0.5)
                              : AppColors.primary,
                          textStyle: TextStyle(
                            fontFamily: AppFonts.poppins,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: CommonButton(
                          onPressed: onBook,
                          icon: Icons.calendar_today_outlined,
                          iconSize: 15,
                          text: l10n.book,
                          type: CommonButtonType.primary,
                          height: 44,
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          elevation: 0,
                          textStyle: TextStyle(
                            fontFamily: AppFonts.poppins,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context) {
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 96,
        height: 118,
        color: AppColors.elevatedSurfaceOf(context),
        child: CachedImageWidget(
          imageUrl: doctor.image,
          width: 96,
          height: 118,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Center(
            child: Icon(Icons.person_rounded, size: 44, color: AppColors.grey),
          ),
        ),
      ),
    );
    if (heroTag == null) return image;
    return Hero(tag: heroTag!, child: image);
  }

  Widget _topBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFB400),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: 12, color: Colors.white),
          SizedBox(width: 2),
          Text(
            'Top',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    IconData icon,
    String label,
    Color color, {
    bool neutral = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: neutral
            ? AppColors.elevatedSurfaceOf(context)
            : color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: neutral ? Border.all(color: AppColors.borderOf(context)) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppFonts.inter,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}