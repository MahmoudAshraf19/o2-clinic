import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../../common/controllers/app_constants_controller.dart';
import '../../../../../common/models/fs_doctor_model.dart';
import '../../../../../core/motion/app_motion.dart';
import '../../../../../core/motion/app_transitions.dart';
import '../../../../../core/routes/app_routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_tokens.dart';
import '../../../../../core/widgets/cached_image_widget.dart';
import '../../../../../core/widgets/o2_shimmer.dart';
import 'package:o2_clinic/features/doctors/presentation/screens/all_doctor_profile_page.dart';
import '../../../../booking/utils/booking_helper.dart';
import '../../controllers/dashboard_controller.dart';
import 'home_section_header.dart';

/// Short list of doctors; the full list lives behind "See all".
class HomeDoctorsSection extends StatefulWidget {
  const HomeDoctorsSection({super.key});

  @override
  State<HomeDoctorsSection> createState() => _HomeDoctorsSectionState();
}

class _HomeDoctorsSectionState extends State<HomeDoctorsSection> {
  static const _maxVisible = 4;
  bool _showTopRated = true;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<DashboardController>();
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HomeSectionHeader(
          title: l10n.doctors,
          actionLabel: l10n.seeAll,
          onAction: () => Get.toNamed(AppRoutes.allDoctors),
        ),
        Padding(
          padding: AppSpacing.screenPadding,
          child: Wrap(
            spacing: AppSpacing.xs,
            children: [
              _filter(context, l10n.topDoctors, true),
              _filter(context, l10n.homeFeaturedDoctors, false),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Padding(
          padding: AppSpacing.screenPadding,
          child: Obx(() {
            // `upcomingDoctors` holds the `the_top` doctors.
            final doctors =
                (_showTopRated
                        ? controller.topDoctors
                        : controller.upcomingDoctors)
                    .take(_maxVisible)
                    .toList();
            final loading = controller.isLoading.value;

            if (doctors.isEmpty && loading) {
              return const Column(
                children: [
                  O2CardSkeleton(),
                  SizedBox(height: AppSpacing.sm),
                  O2CardSkeleton(),
                ],
              );
            }
            if (doctors.isEmpty) {
              return _Empty(onRetry: controller.loadDashboard);
            }

            return AnimatedSwitcher(
              duration: AppDurations.normal,
              child: Column(
                key: ValueKey(_showTopRated),
                children: [
                  for (final doctor in doctors)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _DoctorTile(doctor: doctor),
                    ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _filter(BuildContext context, String label, bool value) {
    final selected = _showTopRated == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => setState(() => _showTopRated = value),
      selectedColor: AppColors.brandBlue,
      backgroundColor: AppColors.surfaceOf(context),
      side: BorderSide(
        color: selected ? AppColors.brandBlue : AppColors.borderOf(context),
      ),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: selected ? AppColors.white : AppColors.textPrimaryOf(context),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      children: [
        Text(
          l10n.homeNoDoctors,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondaryOf(context)),
        ),
        TextButton.icon(
          onPressed: onRetry,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primaryAccentOf(context),
          ),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.retry),
        ),
      ],
    );
  }
}

class _DoctorTile extends StatelessWidget {
  const _DoctorTile({required this.doctor});

  final DoctorModel doctor;

  static const _weekdays = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  /// Closest weekday (starting today) the doctor has hours on, localized.
  String? _nextDay(String lang) {
    final days = {
      for (final e in doctor.availabilityDay.entries)
        if (e.value.trim().isNotEmpty) e.key.trim().toLowerCase(),
    };
    final today = DateTime.now();

    for (var offset = 0; offset < 7; offset++) {
      final date = DateTime(today.year, today.month, today.day + offset);
      if (days.contains(_weekdays[date.weekday - 1])) {
        return DateFormat.EEEE(lang).format(date);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<DashboardController>();
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final accent = AppColors.primaryAccentOf(context);
    final secondary = AppColors.textSecondaryOf(context);

    final specialty = controller.getLocalizedSpecialty(doctor.specialty, lang);
    final title = doctor.title(lang);
    final nextDay = _nextDay(lang);
    final currency = Get.isRegistered<AppConstantsController>()
        ? Get.find<AppConstantsController>().currencySymbol.value
        : '₪';

    final heroTag = O2HeroTags.doctorAvatar(doctor.id, scope: 'home_doctors');
    void openProfile() => O2Nav.to(
          () => DoctorProfilePage(doctor: doctor, heroTag: heroTag),
          type: O2TransitionType.heroSurface,
        );
    void book() => BookingHelper.onBookNowClicked(context, doctor);

    return O2PressableScale(
      child: Material(
        color: AppColors.surfaceOf(context),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgAll,
          side: BorderSide(color: AppColors.borderOf(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openProfile,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Hero(
                  tag: heroTag,
                  child: ClipRRect(
                    borderRadius: AppRadius.mdAll,
                    child: Container(
                      width: 84,
                      height: 104,
                      color: AppColors.elevatedSurfaceOf(context),
                      child: CachedImageWidget(
                        imageUrl: doctor.image,
                        width: 84,
                        height: 104,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, _, _) =>
                            Icon(Icons.person_rounded, size: 40, color: accent),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            doctor.name(lang),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ),
                        if (doctor.ratingAverage > 0) ...[
                          const Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            doctor.ratingAverage.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      [specialty, title]
                          .where((s) => s.trim().isNotEmpty)
                          .join(lang == 'ar' ? '، ' : ', '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: secondary),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${doctor.yearsExperience}+ ${l10n.years}',
                      style: TextStyle(fontSize: 12, color: secondary),
                    ),
                    if (nextDay != null)
                      Text(
                        '${l10n.homeNextDay}: $nextDay',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${doctor.price} $currency',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ),
                        FilledButton(
                          onPressed: book,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.brandBlue,
                            foregroundColor: AppColors.white,
                            minimumSize: const Size(80, 40),
                            shape: RoundedRectangleBorder(
                              borderRadius: AppRadius.smAll,
                            ),
                          ),
                          child: Text(l10n.book),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
