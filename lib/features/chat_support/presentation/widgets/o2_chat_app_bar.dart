import 'package:flutter/material.dart';
import 'package:o2_clinic/common/widgets/common_avatar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/theme/app_tokens.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';

/// Unified, theme-aware, RTL-safe AppBar for all O2 Clinic chat screens.
class O2ChatAppBar extends StatelessWidget implements PreferredSizeWidget {
  const O2ChatAppBar({
    super.key,
    required this.title,
    required this.subtitle,
    this.imageUrl,
    this.assetPath,
    this.onTapHeader,
    this.onBack,
    this.showOnlineIndicator = false,
    this.isOnline = false,
    this.fallbackIcon = Icons.person_rounded,
    this.actions,
  });

  final String title;
  final String subtitle;
  final String? imageUrl;
  final String? assetPath;
  final VoidCallback? onTapHeader;
  final VoidCallback? onBack;
  final bool showOnlineIndicator;
  final bool isOnline;
  final IconData fallbackIcon;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final hasNetworkImage = imageUrl != null && imageUrl!.trim().isNotEmpty;

    Widget avatarWidget;
    if (hasNetworkImage) {
      avatarWidget = CommonAvatar(
        size: 38,
        imageUrl: imageUrl!.trim(),
        backgroundColor: accent.withValues(alpha: 0.12),
        fallbackWidget: Icon(fallbackIcon, size: 20, color: accent),
      );
    } else if (assetPath != null && assetPath!.isNotEmpty) {
      avatarWidget = CircleAvatar(
        radius: 19,
        backgroundColor: accent.withValues(alpha: 0.12),
        backgroundImage: AssetImage(assetPath!),
      );
    } else {
      avatarWidget = CommonAvatar(
        size: 38,
        backgroundColor: accent.withValues(alpha: 0.12),
        fallbackWidget: Icon(fallbackIcon, size: 20, color: accent),
      );
    }

    final headerContent = Row(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            avatarWidget,
            if (showOnlineIndicator)
              PositionedDirectional(
                end: -1,
                bottom: -1,
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: isOnline ? AppColors.success : AppColors.grey400,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.surfaceOf(context),
                      width: 2,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                      height: 1.15,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondaryOf(context),
                    ),
              ),
            ],
          ),
        ),
      ],
    );

    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 61,
      backgroundColor: AppColors.surfaceOf(context),
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      titleSpacing: AppSpacing.md,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(
          height: 1,
          thickness: 1,
          color: AppColors.borderOf(context),
        ),
      ),
      title: Row(
        children: [
          O2BackButton(onTap: onBack ?? () => Navigator.of(context).maybePop()),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: onTapHeader != null
                ? GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTapHeader,
                    child: headerContent,
                  )
                : headerContent,
          ),
          if (actions != null && actions!.isNotEmpty) ...actions!,
        ],
      ),
    );
  }
}
