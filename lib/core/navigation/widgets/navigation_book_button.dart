import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';

class NavigationBookButton extends StatelessWidget {
  const NavigationBookButton({
    super.key,
    required this.isActive,
    required this.onTap,
  });

  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: isActive ? 1.06 : 1.0,
        duration: AppDurations.fast,
        curve: AppDurations.defaultCurve,
        child: AnimatedContainer(
          duration: AppDurations.normal,
          curve: AppDurations.defaultCurve,
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: isActive
                  ? const [AppColors.vibrantCyan, AppColors.brandBlue]
                  : const [AppColors.brandBlue, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: isDark ? AppColors.darkSurface : AppColors.pureWhite,
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: (isActive ? AppColors.vibrantCyan : AppColors.brandBlue)
                    .withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(
            Icons.add_rounded,
            color: AppColors.pureWhite,
            size: 28,
          ),
        ),
      ),
    );
  }
}
