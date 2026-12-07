import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// Theme-aware shimmer skeleton box for smooth loading states.
class O2ShimmerBox extends StatelessWidget {
  const O2ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius,
  });

  final double? width;
  final double height;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final baseColor = isDark ? AppColors.darkSurface : const Color(0xFFE6ECF2);
    final highlightColor =
        isDark ? AppColors.darkSurfaceElevated : const Color(0xFFF5F8FC);

    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: borderRadius ?? AppRadius.mdAll,
        ),
      ),
    );
  }
}

/// Reusable skeleton card for lists (doctors, services, bookings).
class O2CardSkeleton extends StatelessWidget {
  const O2CardSkeleton({super.key, this.height = 112});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: AppRadius.lgAll,
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: const Row(
        children: [
          O2ShimmerBox(
            width: 72,
            height: 72,
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                O2ShimmerBox(width: 160, height: 14),
                SizedBox(height: 10),
                O2ShimmerBox(width: 110, height: 12),
                SizedBox(height: 10),
                O2ShimmerBox(width: 80, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
