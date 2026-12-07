import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// A unified, theme-aware Loading Indicator widget used across the application.
class CommonLoadingIndicator extends StatelessWidget {
  final double size;
  final Color? color;
  final double strokeWidth;
  final double? value;

  const CommonLoadingIndicator({
    super.key,
    this.size = 36.0,
    this.color,
    this.strokeWidth = 3.2,
    this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(
          value: value,
          strokeCap: StrokeCap.round,
          color: color ?? AppColors.primaryAccentOf(context),
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}
