import 'package:flutter/material.dart';
import 'package:o2_clinic/common/widgets/common_avatar.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_empty_state.dart';
import 'package:o2_clinic/common/widgets/common_text_field.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/core/widgets/o2_status_badge.dart';

// ============================================================================
// Localization helpers
// ============================================================================

String deptT(String lang, String ar, String en, String he) {
  if (lang == 'ar') return ar;
  if (lang == 'he') return he;
  return en;
}

String deptDoctorsLabel(String lang, int count) {
  if (lang == 'ar') {
    if (count == 0) return 'لا يوجد أطباء';
    if (count == 1) return 'طبيب واحد';
    if (count == 2) return 'طبيبان';
    return count <= 10 ? '$count أطباء' : '$count طبيب';
  }
  if (lang == 'he') {
    if (count == 0) return 'אין רופאים';
    return count == 1 ? 'רופא אחד' : '$count רופאים';
  }
  if (count == 0) return 'No doctors';
  return count == 1 ? '1 Doctor' : '$count Doctors';
}

String deptTranslateDay(String day, String lang) {
  final key = day.trim().toLowerCase();
  switch (key) {
    case 'saturday':
      return deptT(lang, 'السبت', 'Saturday', 'שבת');
    case 'sunday':
      return deptT(lang, 'الأحد', 'Sunday', 'ראשון');
    case 'monday':
      return deptT(lang, 'الاثنين', 'Monday', 'שני');
    case 'tuesday':
      return deptT(lang, 'الثلاثاء', 'Tuesday', 'שלישי');
    case 'wednesday':
      return deptT(lang, 'الأربعاء', 'Wednesday', 'רביעי');
    case 'thursday':
      return deptT(lang, 'الخميس', 'Thursday', 'חמישי');
    case 'friday':
      return deptT(lang, 'الجمعة', 'Friday', 'שישי');
    default:
      return day;
  }
}

// ============================================================================
// Header
// ============================================================================

class DeptHeader extends StatelessWidget {
  const DeptHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.onBack,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      child: Row(
        children: [
          O2BackButton(onTap: onBack ?? () => Navigator.of(context).maybePop()),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                    color: AppColors.textPrimaryOf(context),
                    height: 1.12,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      height: 1.35,
                      color: AppColors.textSecondaryOf(context),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [accent, accent.withValues(alpha: 0.72)],
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(icon, size: 22, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// State message (empty / error)
// ============================================================================

class DeptStateMessage extends StatelessWidget {
  const DeptStateMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
  });

  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return CommonEmptyState(icon: icon, title: title, subtitle: message);
  }
}

// ============================================================================
// Search
// ============================================================================

class DeptSearchField extends StatelessWidget {
  const DeptSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 14),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          return CommonTextField(
            controller: controller,
            hint: hint,
            type: CommonTextFieldType.search,
            onChanged: onChanged,
            suffixWidget: value.text.isNotEmpty
                ? IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.textSecondaryOf(context),
                    ),
                    onPressed: onClear,
                  )
                : null,
          );
        },
      ),
    );
  }
}

// ============================================================================
// Entrance animation
// ============================================================================

class DeptAnimatedEntry extends StatefulWidget {
  const DeptAnimatedEntry({
    super.key,
    required this.delayMs,
    required this.child,
  });

  final int delayMs;
  final Widget child;

  @override
  State<DeptAnimatedEntry> createState() => _DeptAnimatedEntryState();
}

class _DeptAnimatedEntryState extends State<DeptAnimatedEntry> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.06),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

// ============================================================================
// Expandable card
// ============================================================================

class DeptExpandCard extends StatelessWidget {
  const DeptExpandCard({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    required this.badge,
    this.badgeIcon,
    this.fallbackIcon,
    required this.expanded,
    this.onTap,
    this.child,
  });

  final String imageUrl;
  final String title;
  final String subtitle;
  final String badge;
  final IconData? badgeIcon;
  final IconData? fallbackIcon;
  final bool expanded;
  final VoidCallback? onTap;
  final Widget? child;

  Widget _fallback(Color accent) => Center(
        child: Icon(
          fallbackIcon ?? Icons.medical_services_rounded,
          size: 28,
          color: accent,
        ),
      );

  Widget _image(Color accent) {
    final url = imageUrl.trim();
    if (url.isEmpty) return _fallback(accent);

    if (url.startsWith('http')) {
      return CachedImageWidget(
        imageUrl: url,
        width: 66,
        height: 66,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(accent),
      );
    }

    return Image.asset(
      url,
      width: 66,
      height: 66,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _fallback(accent),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.primaryAccentOf(context);
    final surface = AppColors.surfaceOf(context);
    final canExpand = onTap != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: expanded
            ? Color.alphaBlend(
                accent.withValues(alpha: isDark ? 0.08 : 0.03),
                surface,
              )
            : surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: expanded
              ? accent.withValues(alpha: 0.55)
              : AppColors.borderOf(context),
          width: expanded ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (expanded ? accent : Colors.black).withValues(
              alpha: expanded ? 0.15 : (isDark ? 0.0 : 0.05),
            ),
            blurRadius: expanded ? 26 : 12,
            offset: Offset(0, expanded ? 10 : 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.18),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _image(accent),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 250),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: (theme.textTheme.titleMedium ??
                                    const TextStyle())
                                .copyWith(
                              fontSize: 16,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: expanded
                                  ? accent
                                  : AppColors.textPrimaryOf(context),
                            ),
                            child: Text(title),
                          ),
                          if (subtitle.trim().isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                height: 1.35,
                                color: AppColors.textSecondaryOf(context),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          O2StatusBadge(
                            label: badge,
                            color: accent,
                            icon: badgeIcon,
                            showDot: badgeIcon == null,
                          ),
                        ],
                      ),
                    ),
                    if (canExpand) ...[
                      const SizedBox(width: 10),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: expanded
                              ? accent
                              : accent.withValues(alpha: 0.10),
                        ),
                        child: AnimatedRotation(
                          turns: expanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 24,
                            color: expanded ? Colors.white : accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: (expanded && child != null)
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Divider(
                            height: 1,
                            color: AppColors.borderOf(context),
                          ),
                          const SizedBox(height: 14),
                          child!,
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// Note box
// ============================================================================

class DeptNoteBox extends StatelessWidget {
  const DeptNoteBox({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.14)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      height: 1.55,
                      color: AppColors.textSecondaryOf(context),
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// Doctor tile
// ============================================================================

class DeptDoctorTile extends StatelessWidget {
  const DeptDoctorTile({
    super.key,
    required this.name,
    required this.title,
    required this.specialty,
    required this.imageUrl,
    required this.isTopRated,
    required this.topRatedLabel,
    required this.profileLabel,
    required this.bookLabel,
    required this.onProfile,
    required this.onBook,
  });

  final String name;
  final String title;
  final String specialty;
  final String imageUrl;
  final bool isTopRated;
  final String topRatedLabel;
  final String profileLabel;
  final String bookLabel;
  final VoidCallback onProfile;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.elevatedSurfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [accent, accent.withValues(alpha: 0.35)],
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.elevatedSurfaceOf(context),
                      ),
                      child: CommonAvatar(
                        size: 54,
                        imageUrl: imageUrl.isNotEmpty ? imageUrl : null,
                        backgroundColor: accent.withValues(alpha: 0.12),
                        fallbackWidget: Icon(
                          Icons.person_rounded,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                  if (isTopRated)
                    PositionedDirectional(
                      end: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.warning,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.elevatedSurfaceOf(context),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.star_rounded,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    if (title.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (specialty.trim().isNotEmpty)
                          _SpecialtyChip(label: specialty),
                        if (isTopRated)
                          O2StatusBadge(
                            label: topRatedLabel,
                            color: AppColors.warning,
                            icon: Icons.star_rounded,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CommonButton(
                  onPressed: onProfile,
                  text: profileLabel,
                  type: CommonButtonType.outline,
                  height: 42,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CommonButton(
                  onPressed: onBook,
                  text: bookLabel,
                  type: CommonButtonType.primary,
                  height: 42,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpecialtyChip extends StatelessWidget {
  const _SpecialtyChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.medical_services_outlined, size: 12, color: accent),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}