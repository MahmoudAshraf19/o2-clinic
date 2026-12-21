import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import 'dashboard_tour_targets.dart';

/// Interactive spotlight overlay + contextual tooltip for the Home Dashboard tour.
class DashboardTourOverlay extends StatefulWidget {
  const DashboardTourOverlay({
    super.key,
    required this.steps,
    required this.onFinish,
    required this.onSkip,
  });

  final List<DashboardTourStep> steps;
  final VoidCallback onFinish;
  final VoidCallback onSkip;

  @override
  State<DashboardTourOverlay> createState() => _DashboardTourOverlayState();
}

class _DashboardTourOverlayState extends State<DashboardTourOverlay>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  Rect? _currentRect;
  Rect? _previousRect;

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _anim,
    curve: Curves.easeOutCubic,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusStep(0));
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _focusStep(int targetIndex) async {
    if (!mounted) return;
    if (targetIndex < 0 || targetIndex >= widget.steps.length) {
      widget.onFinish();
      return;
    }

    final step = widget.steps[targetIndex];
    final ctx = step.targetKey.currentContext;
    if (ctx != null && ctx.mounted) {
      try {
        await Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: 0.35,
        );
      } catch (_) {
        // Non-scrollable targets (AppBar / BottomNav) ignore ensureVisible.
      }
    }

    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final rect = DashboardTourTargets.targetRect(step.targetKey, step.padding);
    if (rect == null) {
      // Skip gracefully if a target disappeared while the tour was active.
      if (targetIndex + 1 < widget.steps.length) {
        await _focusStep(targetIndex + 1);
      } else {
        widget.onFinish();
      }
      return;
    }

    setState(() {
      _previousRect = _currentRect ?? rect;
      _currentRect = rect;
      _index = targetIndex;
    });
    _anim.forward(from: 0);
  }

  void _next() {
    if (_index + 1 >= widget.steps.length) {
      widget.onFinish();
    } else {
      _focusStep(_index + 1);
    }
  }

  void _prev() {
    if (_index > 0) {
      _focusStep(_index - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_index];
    final media = MediaQuery.of(context);
    final screen = media.size;
    final safe = media.padding;
    final isDark = AppColors.isDark(context);
    final accent = AppColors.primaryAccentOf(context);
    final l10n = AppLocalizations.of(context)!;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_index > 0) {
          _prev();
        } else {
          widget.onSkip();
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // Absorb all taps outside tooltip buttons to prevent accidental clicks
            // on underlying dashboard items or accidental dismissal.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: AnimatedBuilder(
                  animation: _curve,
                  builder: (_, __) {
                    final rect = Rect.lerp(
                      _previousRect,
                      _currentRect,
                      _curve.value,
                    );
                    if (rect == null) return const SizedBox.shrink();
                    final radius = step.isCircle
                        ? math.max(rect.width, rect.height) / 2
                        : step.borderRadius;
                    return CustomPaint(
                      painter: _SpotlightPainter(
                        targetRect: rect,
                        borderRadius: radius,
                        overlayColor: Colors.black.withValues(
                          alpha: isDark ? 0.74 : 0.62,
                        ),
                        glowColor: accent,
                      ),
                    );
                  },
                ),
              ),
            ),

            if (_currentRect != null)
              _buildPositionedTooltip(
                context: context,
                step: step,
                target: _currentRect!,
                screen: screen,
                safe: safe,
                isDark: isDark,
                accent: accent,
                l10n: l10n,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPositionedTooltip({
    required BuildContext context,
    required DashboardTourStep step,
    required Rect target,
    required Size screen,
    required EdgeInsets safe,
    required bool isDark,
    required Color accent,
    required AppLocalizations l10n,
  }) {
    const double margin = 16;
    const double gap = 14;
    final double maxCardWidth = math.min(360, screen.width - margin * 2);

    final spaceAbove = target.top - safe.top - margin;
    final spaceBelow = screen.height - safe.bottom - target.bottom - margin;
    final placeBelow = spaceBelow >= 180 || spaceBelow >= spaceAbove;

    final double? top = placeBelow ? target.bottom + gap : null;
    final double? bottom =
        placeBelow ? null : (screen.height - target.top) + gap;

    // Align horizontally near the target center, clamped inside safe viewport.
    final desiredLeft = target.center.dx - maxCardWidth / 2;
    final clampedLeft = desiredLeft
        .clamp(
          margin,
          math.max(margin, screen.width - maxCardWidth - margin),
        )
        .toDouble();

    final isLast = _index == widget.steps.length - 1;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      left: clampedLeft,
      top: top,
      bottom: bottom,
      width: maxCardWidth,
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(
              color: isDark
                  ? AppColors.darkBorder
                  : AppColors.brandBlue.withValues(alpha: 0.14),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.18),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${_index + 1} / ${widget.steps.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onSkip,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      foregroundColor: AppColors.textSecondaryOf(context),
                    ),
                    child: Text(
                      l10n.tourSkip,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                step.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                step.description,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  if (_index > 0)
                    OutlinedButton.icon(
                      onPressed: _prev,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 42),
                        side: BorderSide(color: AppColors.borderOf(context)),
                        foregroundColor: AppColors.textPrimaryOf(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                      ),
                      // matchTextDirection: true flips '<' in LTR to '>' in RTL automatically
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        size: 18,
                      ),
                      label: Text(l10n.tourPrevious),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(96, 42),
                      backgroundColor: AppColors.brandBlue,
                      foregroundColor: AppColors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isLast ? l10n.tourFinish : l10n.tourNext,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (!isLast) ...[
                          const SizedBox(width: 4),
                          // matchTextDirection: true flips '>' in LTR to '<' in RTL automatically
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({
    required this.targetRect,
    required this.borderRadius,
    required this.overlayColor,
    required this.glowColor,
  });

  final Rect targetRect;
  final double borderRadius;
  final Color overlayColor;
  final Color glowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final rrect = RRect.fromRectAndRadius(
      targetRect,
      Radius.circular(borderRadius),
    );
    final hole = Path()..addRRect(rrect);
    final overlayPath = Path.combine(PathOperation.difference, full, hole);

    canvas.drawPath(overlayPath, Paint()..color = overlayColor);

    // Subtle outer glow + crisp spotlight border
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = glowColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = glowColor.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.overlayColor != overlayColor ||
        oldDelegate.glowColor != glowColor;
  }
}
