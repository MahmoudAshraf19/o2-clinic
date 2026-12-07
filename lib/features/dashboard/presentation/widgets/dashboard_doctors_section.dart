import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/features/booking/utils/booking_helper.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../common/controllers/app_constants_controller.dart';
import '../../../../common/models/fs_doctor_model.dart';
import '../../../../common/widgets/common_button.dart';
import '../../../../core/theme/app_colors.dart';
import '../controllers/dashboard_controller.dart';

/// Section with a pill tab switcher (Top Doctors / Upcoming Doctors)
/// and restaurant-style doctor cards.
class DashboardDoctorsSection extends StatefulWidget {
  const DashboardDoctorsSection({super.key});

  @override
  State<DashboardDoctorsSection> createState() =>
      _DashboardDoctorsSectionState();
}

class _DashboardDoctorsSectionState extends State<DashboardDoctorsSection> {
  bool _isTop = true;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<DashboardController>();
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TabsSelector(
          isFirstSelected: _isTop,
          firstLabel: l10n.topDoctors,
          secondLabel: l10n.upcomingDoctors,
          onChanged: (v) => setState(() => _isTop = v),
        ),
        const SizedBox(height: 20),
        Obx(() {
          final doctors = _isTop
              ? controller.topDoctors.toList()
              : controller.upcomingDoctors.toList();

          if (doctors.isEmpty) return const SizedBox.shrink();

          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Column(
              key: ValueKey(_isTop),
              children: [
                for (int i = 0; i < doctors.length; i++) ...[
                  _DoctorCard(doctor: doctors[i], showAvailability: !_isTop),
                  if (i != doctors.length - 1) const SizedBox(height: 20),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }
}

// ───────────────────────── Tabs ─────────────────────────

class _TabsSelector extends StatelessWidget {
  const _TabsSelector({
    required this.isFirstSelected,
    required this.firstLabel,
    required this.secondLabel,
    required this.onChanged,
  });

  final bool isFirstSelected;
  final String firstLabel;
  final String secondLabel;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surfaceSubtleLight,
        borderRadius: BorderRadius.circular(120),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabItem(
              label: firstLabel,
              selected: isFirstSelected,
              onTap: () => onChanged(true),
            ),
          ),
          Expanded(
            child: _TabItem(
              label: secondLabel,
              selected: !isFirstSelected,
              onTap: () => onChanged(false),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(120),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: selected
                ? AppColors.white
                : (isDark ? AppColors.white70 : AppColors.grey500),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Doctor card ─────────────────────────

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.doctor, required this.showAvailability});

  final DoctorModel doctor;
  final bool showAvailability;

  static const double _imageHeight = 220;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<DashboardController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = Get.locale?.languageCode ?? 'ar';
    final isArabic = lang == 'ar';
    final l10n = AppLocalizations.of(context)!;

    final specialty = controller.getLocalizedSpecialty(doctor.specialty, lang);
    final name = isArabic && doctor.nameAr.isNotEmpty
        ? doctor.nameAr
        : doctor.nameEn;
    final title = isArabic && doctor.titleAr.isNotEmpty
        ? doctor.titleAr
        : doctor.titleEn;
    final currency = Get.isRegistered<AppConstantsController>()
        ? Get.find<AppConstantsController>().currencySymbol.value
        : 'EGP';
    final availability = showAvailability
        ? _buildAvailability(doctor.availabilityDay)
        : const <String>[];

    final titleColor = isDark ? AppColors.white : AppColors.colorFF081F1D;
    final subColor = isDark ? AppColors.white70 : AppColors.grey500;

    return GestureDetector(
      onTap: () => BookingHelper.onBookNowClicked(context, doctor),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: AppColors.colorFF0F766E.withValues(alpha: 0.06),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image + gradient + overlapping chips
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: SizedBox(
                    height: _imageHeight,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // 1. Background: blurred fill of the doctor's photo
                        CachedImageWidget(
                          imageUrl: doctor.image,
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
                                color: isDark
                                    ? AppColors.colorFF2A3A39
                                    : AppColors.colorFFF3F8F7,
                                child: Icon(
                                  Icons.person_rounded,
                                  size: 72,
                                  color: AppColors.primary.withValues(
                                    alpha: 0.5,
                                  ),
                                ),
                              ),
                        ),
                        ClipRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                            child: Container(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.35 : 0.20,
                              ),
                            ),
                          ),
                        ),

                        // 2. Foreground: full doctor photo completely visible with zero cropping
                        CachedImageWidget(
                          imageUrl: doctor.image,
                          fit: BoxFit.contain,
                          alignment: Alignment.center,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox.shrink(),
                        ),

                        // 3. Subtle bottom gradient overlay for chips
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.65, 1],
                              colors: [
                                Colors.black.withValues(alpha: 0),
                                const Color(0xFF111827).withValues(alpha: 0.85),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Top badge
                PositionedDirectional(
                  top: 12,
                  start: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          doctor.theTop
                              ? Icons.workspace_premium_rounded
                              : Icons.star_rounded,
                          size: 14,
                          color: const Color(0xFFFFC857),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          doctor.theTop ? 'THE TOP' : l10n.featuredDoctor,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Overlapping chips (bottom of image)
                PositionedDirectional(
                  bottom: -16,
                  end: 12,
                  start: 12,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        _OverlapChip(
                          icon: Icons.timelapse_rounded,
                          text: '${doctor.yearsExperience}+ ${l10n.years}',
                          color: AppColors.primary,
                          isDark: isDark,
                        ),
                        _OverlapChip(
                          icon: Icons.payments_rounded,
                          text: '${doctor.price} $currency',
                          color: AppColors.brandBlue,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),

            // ── Info
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: subColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.local_hospital_rounded,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          specialty.isNotEmpty ? specialty : doctor.specialty,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark
                                ? AppColors.white70
                                : AppColors.colorFF334155,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (availability.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final item in availability)
                          _AvailabilityChip(text: item, isDark: isDark),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: CommonButton(
                      text: l10n.book,
                      onPressed: () =>
                          BookingHelper.onBookNowClicked(context, doctor),
                      type: CommonButtonType.primary,
                      size: CommonButtonSize.medium,
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<String> _buildAvailability(Map<String, String> days) {
    if (days.isEmpty) return const [];
    final entries = days.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return entries.take(2).map((e) => '${_dayLabel(e.key)}: ${e.value}').toList();
  }

  String _dayLabel(String day) {
    switch (day.toLowerCase()) {
      case 'monday':
        return 'Mon';
      case 'tuesday':
        return 'Tue';
      case 'wednesday':
        return 'Wed';
      case 'thursday':
        return 'Thu';
      case 'friday':
        return 'Fri';
      case 'saturday':
        return 'Sat';
      case 'sunday':
        return 'Sun';
      default:
        return day;
    }
  }
}

class _OverlapChip extends StatelessWidget {
  const _OverlapChip({
    required this.icon,
    required this.text,
    required this.color,
    required this.isDark,
  });

  final IconData icon;
  final String text;
  final Color color;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isDark
            ? Color.alphaBlend(
                color.withValues(alpha: 0.25),
                AppColors.colorFF2A3A39,
              )
            : Color.alphaBlend(color.withValues(alpha: 0.12), AppColors.white),
        borderRadius: BorderRadius.circular(120),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isDark ? AppColors.white : color,
            ),
          ),
        ],
      ),
    );
  }
}

class _AvailabilityChip extends StatelessWidget {
  const _AvailabilityChip({required this.text, required this.isDark});

  final String text;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.colorFF2A3A39 : AppColors.colorFFF3F8F7,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_rounded, size: 13, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.white70 : AppColors.colorFF334155,
            ),
          ),
        ],
      ),
    );
  }
}
