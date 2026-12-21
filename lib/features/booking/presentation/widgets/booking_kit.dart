// ignore_for_file: use_build_context_synchronously
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:o2_clinic/common/controllers/global_auth_controller.dart';
import 'package:o2_clinic/common/widgets/common_avatar.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/features/discounts/presentation/controllers/discount_controller.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

/// ============================================================================
/// Booking UI kit — one visual language for every booking flow
/// (online consultation, radiology, imaging, ultrasound, cosmetic).
/// Same look as clinical_booking_screen / confirm_booking_screen.
/// ============================================================================

const _kGreen = Color(0xFF22C55E);
const _kDoctorAsset = 'assets/images/common/Doctor_avatar.jpg';

// ─────────────────────────────── helpers ────────────────────────────────────

String bkTr(BuildContext context, String ar, String en, String he) {
  final lang = Localizations.localeOf(context).languageCode;
  if (lang == 'ar') return ar;
  if (lang == 'he') return he;
  return en;
}

/// Translates the AM/PM suffix of "3:00 PM" style strings for display only.
String bkTime(BuildContext context, String time) {
  final l = AppLocalizations.of(context)!;
  return time.replaceAll('AM', l.am).replaceAll('PM', l.pm);
}

String bkNum(num v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

class BkPrice {
  final num original;
  final num discount;
  final num finalAmount;
  const BkPrice(this.original, this.discount, this.finalAmount);
}

/// Single source of truth for discount maths (UI + submit use the same code).
BkPrice bkCalcPrice(num original, DiscountController dc) {
  final code = dc.currentValidCode.value;
  final type = dc.discountTypes.firstWhereOrNull(
    (t) => t.id == code?.discountTypeId,
  );
  num finalAmount = original;
  num discount = 0;

  if (code != null && type != null) {
    if (type.calculationMethod == 'percentage') {
      discount = original * (code.value / 100);
      if (code.maximumDiscountAmount != null &&
          discount > code.maximumDiscountAmount!) {
        discount = code.maximumDiscountAmount!;
      }
      finalAmount = original - discount;
    } else if (type.calculationMethod == 'fixed') {
      discount = code.value;
      finalAmount = original - discount;
    } else if (type.calculationMethod == 'free') {
      discount = original;
      finalAmount = 0;
    }
    if (finalAmount < 0) finalAmount = 0;
  }
  return BkPrice(original, discount, finalAmount);
}

Map<String, dynamic>? bkDiscountData(DiscountController dc, BkPrice p) {
  final code = dc.currentValidCode.value;
  final type = dc.discountTypes.firstWhereOrNull(
    (t) => t.id == code?.discountTypeId,
  );
  if (code == null || type == null) return null;
  return {
    "code_id": code.id,
    "code": code.code,
    "type": type.calculationMethod,
    "discount_value": p.discount,
    "original_amount": p.original,
  };
}

// ─────────────────────────────── motion ─────────────────────────────────────

/// Fade + slide-up entrance (use once per screen, on the hero element).
class BkReveal extends StatelessWidget {
  final int delayMs;
  final Widget child;
  const BkReveal({super.key, this.delayMs = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - v)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Dashed "ticket" divider.
class BkDashed extends StatelessWidget {
  final Color? color;
  const BkDashed({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.borderOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        const dash = 6.0;
        const gap = 5.0;
        final count = (box.maxWidth / (dash + gap)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(width: dash, height: 1.5, color: c),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────── header / titles ────────────────────────────

class BkHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onBack;

  const BkHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.event_available_rounded,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Row(
        children: [
          O2BackButton(onTap: onBack ?? () => Get.back()),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                    height: 1.1,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
        ],
      ),
    );
  }
}

class BkSectionTitle extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? step;
  const BkSectionTitle(this.icon, this.text, {super.key, this.step});

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 18, color: accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
        ),
        if (step != null)
          Text(
            step!,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────── cards ──────────────────────────────────────

/// Avatar with a soft accent ring (image, or icon fallback).
class BkRingAvatar extends StatelessWidget {
  final String? imageUrl;
  final IconData? icon;
  final String assetPath;
  final bool onDark;
  const BkRingAvatar({
    super.key,
    this.imageUrl,
    this.icon,
    this.assetPath = _kDoctorAsset,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final hasImage = (imageUrl ?? '').trim().isNotEmpty;

    final inner = (!hasImage && icon != null)
        ? Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.1),
            ),
            child: Icon(icon, color: AppColors.primary, size: 28),
          )
        : CommonAvatar(
            size: 56,
            imageUrl: hasImage ? imageUrl : null,
            assetPath: assetPath,
          );

    if (onDark) {
      return Container(
        padding: const EdgeInsets.all(3),
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: inner,
      );
    }

    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [accent, accent.withValues(alpha: 0.35)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surfaceOf(context),
        ),
        child: inner,
      ),
    );
  }
}

class BkEntityCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? imageUrl;
  final IconData? fallbackIcon;
  final String assetPath;

  const BkEntityCard({
    super.key,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.fallbackIcon,
    this.assetPath = _kDoctorAsset,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          BkRingAvatar(
            imageUrl: imageUrl,
            icon: fallbackIcon,
            assetPath: assetPath,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                if ((subtitle ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.verified_rounded, color: accent, size: 24),
        ],
      ),
    );
  }
}

/// Tinted notice. Pass [onTap] to make it an action row.
class BkAlert extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final VoidCallback? onTap;

  const BkAlert({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(
                  rtl
                      ? Icons.arrow_back_ios_new_rounded
                      : Icons.arrow_forward_ios_rounded,
                  textDirection: TextDirection.ltr,
                  size: 14,
                  color: color,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class BkEmptyNote extends StatelessWidget {
  final IconData icon;
  final String text;
  const BkEmptyNote({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.textSecondaryOf(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: AppColors.textSecondaryOf(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────── date & time ────────────────────────────────

class BkDayTile extends StatelessWidget {
  final String? top;
  final String big;
  final String? bottom;
  final bool selected;
  final VoidCallback onTap;
  final double width;
  final double bigSize;

  const BkDayTile({
    super.key,
    this.top,
    required this.big,
    this.bottom,
    required this.selected,
    required this.onTap,
    this.width = 70,
    this.bigSize = 23,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.textPrimaryOf(context);
    final sub = selected
        ? Colors.white.withValues(alpha: 0.8)
        : AppColors.textSecondaryOf(context);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        width: width,
        transform: Matrix4.identity()..scale(selected ? 1.0 : 0.96),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.primary,
                    AppColors.primary.withValues(alpha: 0.78),
                  ],
                )
              : null,
          color: selected ? null : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? Colors.transparent : AppColors.borderOf(context),
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.32),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (top != null) ...[
              Text(
                top!,
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  color: sub,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              big,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: bigSize,
                height: 1,
                fontWeight: FontWeight.w900,
                color: fg,
              ),
            ),
            if (bottom != null) ...[
              const SizedBox(height: 6),
              Text(
                bottom!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: sub,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class BkDatesStrip extends StatelessWidget {
  final List<DateTime> dates;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;

  const BkDatesStrip({
    super.key,
    required this.dates,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();

    return SizedBox(
      height: 104,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: dates.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final d = dates[i];
          final isToday =
              d.year == now.year && d.month == now.month && d.day == now.day;
          return BkDayTile(
            top: DateFormat('MMM', lang).format(d).toUpperCase(),
            big: '${d.day}',
            bottom: isToday
                ? bkTr(context, 'اليوم', 'Today', 'היום')
                : DateFormat('E', lang).format(d),
            selected: selected == d,
            onTap: () => onSelect(d),
          );
        },
      ),
    );
  }
}

class BkSlotChip extends StatelessWidget {
  final String label;
  final String? sub;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  const BkSlotChip({
    super.key,
    required this.label,
    this.sub,
    required this.selected,
    this.disabled = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSelected = selected && !disabled;
    final fg = isSelected
        ? Colors.white
        : disabled
            ? AppColors.textSecondaryOf(context).withValues(alpha: 0.72)
            : AppColors.textPrimaryOf(context);

    return GestureDetector(
      onTap: disabled ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Opacity(
        opacity: disabled ? 0.52 : 1.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary
                : disabled
                    ? (isDark
                        ? Colors.black.withValues(alpha: 0.42)
                        : AppColors.textSecondaryOf(context)
                            .withValues(alpha: 0.14))
                    : AppColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : disabled
                      ? AppColors.borderOf(context).withValues(alpha: 0.5)
                      : AppColors.borderOf(context),
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: fg,
                  decoration: disabled ? TextDecoration.lineThrough : null,
                  decorationColor: fg,
                ),
              ),
              if (sub != null) ...[
                const SizedBox(height: 2),
                Text(
                  sub!,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.85)
                        : AppColors.textSecondaryOf(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Days strip + time chips. Stateless: wrap in Obx / setState in the screen.
class BkScheduleSection extends StatelessWidget {
  final DateTime? selectedDate;
  final List<DateTime> dates;
  final ValueChanged<DateTime> onDate;
  final List<String> times;
  final String? selectedTime;
  final ValueChanged<String> onTime;
  final Set<String> disabledTimes;
  final String? noDatesText;
  final String? noTimesText;

  const BkScheduleSection({
    super.key,
    required this.selectedDate,
    required this.dates,
    required this.onDate,
    required this.times,
    required this.selectedTime,
    required this.onTime,
    this.disabledTimes = const {},
    this.noDatesText,
    this.noTimesText,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BkSectionTitle(Icons.calendar_month_rounded, l10n.availableDays,
            step: '1/2'),
        const SizedBox(height: 14),
        if (dates.isEmpty)
          BkEmptyNote(
            icon: Icons.event_busy_rounded,
            text: noDatesText ?? l10n.noAvailableDates,
          )
        else
          BkDatesStrip(dates: dates, selected: selectedDate, onSelect: onDate),
        if (selectedDate != null) ...[
          const SizedBox(height: 26),
          BkSectionTitle(Icons.schedule_rounded, l10n.time, step: '2/2'),
          const SizedBox(height: 14),
          if (times.isEmpty)
            BkEmptyNote(
              icon: Icons.timer_off_rounded,
              text: noTimesText ??
                  bkTr(
                    context,
                    'لا توجد مواعيد متاحة في هذا اليوم.',
                    'No time slots available for this day.',
                    'אין שעות פנויות ביום זה.',
                  ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: times
                  .map(
                    (t) {
                      final isDisabled = disabledTimes.contains(t);
                      return BkSlotChip(
                        label: bkTime(context, t),
                        sub: isDisabled
                            ? bkTr(context, 'مكتمل', 'Full', 'מלא')
                            : null,
                        selected: !isDisabled && selectedTime == t,
                        disabled: isDisabled,
                        onTap: () => onTime(t),
                      );
                    },
                  )
                  .toList(),
            ),
        ],
      ],
    );
  }
}

// ─────────────────────────────── bars ───────────────────────────────────────

class _BarShell extends StatelessWidget {
  final Widget child;
  const _BarShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: child,
        ),
      ),
    );
  }
}

/// Bottom bar of the date/time step: selection summary + primary action.
class BkBookBar extends StatelessWidget {
  final DateTime? date;
  final String? time;
  final String buttonText;
  final VoidCallback? onPressed;
  final bool loading;

  const BkBookBar({
    super.key,
    this.date,
    this.time,
    required this.buttonText,
    required this.onPressed,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final accent = AppColors.primaryAccentOf(context);

    final parts = <String>[
      if (date != null) DateFormat('EEE, d MMM', lang).format(date!),
      if ((time ?? '').isNotEmpty) bkTime(context, time!),
    ];

    return _BarShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: parts.isEmpty
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Icon(Icons.event_rounded, size: 18, color: accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            parts.join('  •  '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: CommonButton(
              onPressed: onPressed,
              isLoading: loading,
              icon: Icons.arrow_forward_rounded,
              iconSize: 18,
              text: buttonText,
              type: CommonButtonType.primary,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              borderRadius: BorderRadius.circular(18),
              elevation: 0,
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom bar of the confirm step: total on the left, confirm on the right.
class BkConfirmBar extends StatelessWidget {
  final String totalLabel;
  final String totalText;
  final String buttonText;
  final bool loading;
  final VoidCallback? onPressed;

  const BkConfirmBar({
    super.key,
    required this.totalLabel,
    required this.totalText,
    required this.buttonText,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    return _BarShell(
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                totalLabel,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                totalText,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: SizedBox(
              height: 54,
              child: CommonButton(
                type: CommonButtonType.primary,
                backgroundColor: AppColors.primary,
                borderRadius: BorderRadius.circular(18),
                isLoading: loading,
                onPressed: onPressed,
                icon: Icons.check_circle_outline_rounded,
                iconSize: 18,
                text: buttonText,
                textStyle: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────── confirm pieces ─────────────────────────────

class BkDetail {
  final IconData icon;
  final String label;
  final String value;
  const BkDetail(this.icon, this.label, this.value);
}

/// Gradient header (service) + dashed edge + detail rows (date/time/location).
class BkTicketCard extends StatelessWidget {
  final Widget leading;
  final String eyebrow;
  final String title;
  final String? subtitle;
  final List<BkDetail> details;

  const BkTicketCard({
    super.key,
    required this.leading,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    required this.details,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.16),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.primary,
                    AppColors.primary.withValues(alpha: 0.78),
                  ],
                ),
              ),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          eyebrow,
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 0.6,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            height: 1.2,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        if ((subtitle ?? '').isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(Icons.verified_rounded,
                      color: Colors.white, size: 24),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                border: Border.all(color: AppColors.borderOf(context)),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(26),
                  bottomRight: Radius.circular(26),
                ),
              ),
              child: Column(
                children: [
                  const BkDashed(),
                  const SizedBox(height: 16),
                  for (var i = 0; i < details.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(details[i].icon, size: 19, color: accent),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                details[i].label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondaryOf(context),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                details[i].value,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  height: 1.3,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimaryOf(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BkPaymentCard extends StatelessWidget {
  final BkPrice price;
  final String currency;
  final String originalLabel;
  final String totalLabel;
  final String? discountTitle;
  final Widget? footer;

  const BkPaymentCard({
    super.key,
    required this.price,
    required this.currency,
    required this.originalLabel,
    required this.totalLabel,
    this.discountTitle,
    this.footer,
  });

  Widget _row(BuildContext context, String label, String value,
      {bool strike = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color ?? AppColors.textSecondaryOf(context),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            decoration: strike ? TextDecoration.lineThrough : null,
            color: color ??
                (strike
                    ? AppColors.textSecondaryOf(context)
                    : AppColors.textPrimaryOf(context)),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final hasDiscount = discountTitle != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        children: [
          _row(context, originalLabel, '${bkNum(price.original)} $currency',
              strike: hasDiscount),
          if (hasDiscount) ...[
            const SizedBox(height: 10),
            _row(context, discountTitle!,
                '-${bkNum(price.discount)} $currency',
                color: _kGreen),
          ],
          const SizedBox(height: 14),
          Divider(height: 1, color: AppColors.borderOf(context)),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                totalLabel,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              Text(
                '${bkNum(price.finalAmount)} $currency',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
              ),
            ],
          ),
          if (footer != null) ...[const SizedBox(height: 16), footer!],
        ],
      ),
    );
  }
}

class BkDiscountSection extends StatelessWidget {
  final String? appliedCode;
  final VoidCallback onApply;
  final VoidCallback onRemove;

  const BkDiscountSection({
    super.key,
    required this.appliedCode,
    required this.onApply,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);

    if (appliedCode != null) {
      return Container(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 6, 6),
        decoration: BoxDecoration(
          color: _kGreen.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _kGreen.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: _kGreen, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                appliedCode!,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                  color: _kGreen,
                ),
              ),
            ),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.close_rounded, size: 20),
              color: AppColors.red,
            ),
          ],
        ),
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onApply,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: 0.30)),
        ),
        child: Row(
          children: [
            Icon(Icons.local_offer_rounded, color: accent, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                bkTr(context, 'هل لديك كوبون خصم؟',
                    'Do you have a discount coupon?', 'יש לך קופון הנחה?'),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.arrow_back_ios_new_rounded
                  : Icons.arrow_forward_ios_rounded,
              textDirection: TextDirection.ltr,
              size: 14,
              color: accent,
            ),
          ],
        ),
      ),
    );
  }
}

class BkPatientCard extends StatelessWidget {
  final String name;
  final String contact;
  final String? imageUrl;
  const BkPatientCard({
    super.key,
    required this.name,
    required this.contact,
    this.imageUrl,
  });

  String _resolveImageUrl() {
    final direct = (imageUrl ?? '').trim();
    if (direct.isNotEmpty) return direct;
    try {
      if (Get.isRegistered<GlobalAuthController>()) {
        final data = Get.find<GlobalAuthController>().currentUserData.value;
        final fromDoc =
            (data?['image'] ?? data?['photoUrl'] ?? data?['avatar'] ?? '')
                .toString()
                .trim();
        if (fromDoc.isNotEmpty) return fromDoc;
      }
      final authPhoto = FirebaseAuth.instance.currentUser?.photoURL?.trim() ?? '';
      if (authPhoto.isNotEmpty) return authPhoto;
    } catch (_) {}
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first;
    final resolvedImage = _resolveImageUrl();

    final fallbackAvatar = Text(
      initial.toUpperCase(),
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w900,
        color: Colors.white,
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [accent, accent.withValues(alpha: 0.6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: resolvedImage.isNotEmpty
                ? CachedImageWidget(
                    imageUrl: resolvedImage,
                    width: 50,
                    height: 50,
                    fit: BoxFit.cover,
                    errorWidget: fallbackAvatar,
                  )
                : fallbackAvatar,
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
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      contact.contains('@')
                          ? Icons.mail_outline_rounded
                          : Icons.phone_rounded,
                      size: 14,
                      color: AppColors.textSecondaryOf(context),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        contact,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────── success ────────────────────────────────────

class BkSuccessView extends StatelessWidget {
  final bool pending;
  final String title;
  final String message;
  final List<MapEntry<String, String>> rows;
  final String bookingId;
  final String homeLabel;

  const BkSuccessView({
    super.key,
    this.pending = false,
    required this.title,
    required this.message,
    required this.rows,
    required this.bookingId,
    required this.homeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accent = pending ? AppColors.amber : AppColors.primaryAccentOf(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppColors.borderOf(context)),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.12),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.4, end: 1),
                          duration: const Duration(milliseconds: 650),
                          curve: Curves.easeOutBack,
                          builder: (_, v, child) =>
                              Transform.scale(scale: v, child: child),
                          child: Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(alpha: 0.12),
                            ),
                            child: Icon(
                              pending
                                  ? Icons.access_time_filled_rounded
                                  : Icons.check_circle_rounded,
                              size: 54,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 22),
                        const BkDashed(),
                        const SizedBox(height: 12),
                        for (final r in rows)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.key,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondaryOf(context),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    r.value,
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimaryOf(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 16),
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: bookingId));
                            CommonSnackbar.showSuccess(
                              title: bkTr(context, 'تم النسخ', 'Copied',
                                  'הועתק'),
                              message: bkTr(
                                  context,
                                  'تم نسخ رقم الحجز',
                                  'Booking ID copied to clipboard',
                                  'מספר ההזמנה הועתק'),
                            );
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                  color: accent.withValues(alpha: 0.35)),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  l10n.bookingId,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondaryOf(context),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        bookingId,
                                        textDirection: TextDirection.ltr,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 22,
                                          letterSpacing: 1,
                                          fontWeight: FontWeight.w900,
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(Icons.copy_rounded,
                                        size: 18, color: accent),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: CommonButton(
                      onPressed: () => Get.offAllNamed('/main-navigation'),
                      icon: Icons.home_rounded,
                      iconSize: 18,
                      text: homeLabel,
                      type: CommonButtonType.primary,
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      elevation: 0,
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
