import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// A modern, theme-aware container card with subtle border, soft shadow,
/// and optional interactive tap feedback.
class O2Card extends StatefulWidget {
  const O2Card({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius,
    this.color,
    this.borderColor,
    this.gradient,
    this.onTap,
    this.showShadow = true,
    this.showBorder = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final Color? color;
  final Color? borderColor;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final bool showShadow;
  final bool showBorder;

  @override
  State<O2Card> createState() => _O2CardState();
}

class _O2CardState extends State<O2Card> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final radius = widget.borderRadius ?? AppRadius.lgAll;
    final bgColor = widget.color ?? AppColors.surfaceOf(context);
    final border = widget.borderColor ?? AppColors.borderOf(context);

    final content = AnimatedContainer(
      duration: AppDurations.fast,
      curve: AppDurations.defaultCurve,
      padding: widget.padding ?? AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: widget.gradient == null ? bgColor : null,
        gradient: widget.gradient,
        borderRadius: radius,
        border: widget.showBorder
            ? Border.all(color: border, width: 1)
            : null,
        boxShadow: widget.showShadow ? AppShadows.card(context) : null,
      ),
      child: widget.child,
    );

    if (widget.onTap == null) {
      return widget.margin != null
          ? Padding(padding: widget.margin!, child: content)
          : content;
    }

    return Padding(
      padding: widget.margin ?? EdgeInsets.zero,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1.0,
          duration: AppDurations.fast,
          curve: AppDurations.defaultCurve,
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: radius,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
