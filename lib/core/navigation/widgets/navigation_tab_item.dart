import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';

class NavigationTabItem extends StatelessWidget {
  const NavigationTabItem({
    super.key,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.icon,
    this.imagePath,
  }) : assert(icon != null || imagePath != null);

  final IconData? icon;
  final String? imagePath;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppColors.isDark(context);
    final Color activeColor = AppColors.primaryAccentOf(context);
    final Color color = isActive
        ? activeColor
        : (isDark ? AppColors.darkTextSecondary : AppColors.grey500);
    final bool isRtl = Directionality.of(context) == TextDirection.rtl;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.mdAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: isActive ? 1.12 : 1.0,
              duration: AppDurations.fast,
              curve: AppDurations.defaultCurve,
              child: imagePath != null
                  ? Image.asset(
                      imagePath!,
                      width: 23,
                      height: 23,
                      color: color,
                    )
                  : Icon(
                      icon,
                      color: color,
                      size: 23,
                    ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: AppDurations.fast,
              curve: AppDurations.defaultCurve,
              style: TextStyle(
                fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
                fontSize: isActive ? 10.5 : 10,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: isRtl ? 0 : 0.3,
                color: color,
                height: 1.1,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
