import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';

class CachedImageWidget extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final BoxFit fit;
  final Alignment alignment;
  final BorderRadius? borderRadius;
  final Widget? errorWidget;
  final Widget Function(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
  )?
  errorBuilder;
  final Widget Function(
    BuildContext context,
    Widget child,
    ImageChunkEvent? loadingProgress,
  )?
  loadingBuilder;

  const CachedImageWidget({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.memCacheWidth,
    this.memCacheHeight,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.errorWidget,
    this.errorBuilder,
    this.loadingBuilder,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return errorBuilder != null
          ? errorBuilder!(context, Exception("Empty URL"), null)
          : _buildErrorWidget();
    }

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final int? memW = memCacheWidth ??
        ((width != null && width!.isFinite && width! > 0)
            ? (width! * dpr).round().clamp(64, 1440)
            : 800);
    final int? memH = memCacheHeight ??
        ((height != null && height!.isFinite && height! > 0)
            ? (height! * dpr).round().clamp(64, 1440)
            : null);

    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        width: width,
        height: height,
        memCacheWidth: memW,
        memCacheHeight: memH,
        maxWidthDiskCache: 1000,
        maxHeightDiskCache: 1000,
        fadeInDuration: const Duration(milliseconds: 120),
        fadeOutDuration: const Duration(milliseconds: 80),
        fit: fit,
        alignment: alignment,
        placeholder: (context, url) {
          if (loadingBuilder != null) {
            return loadingBuilder!(context, const SizedBox.shrink(), null);
          }
          return _buildShimmer(context);
        },
        errorWidget: (context, url, error) {
          if (errorBuilder != null) {
            return errorBuilder!(context, error, null);
          }
          return _buildErrorWidget();
        },
      ),
    );
  }

  Widget _buildShimmer(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Shimmer.fromColors(
      baseColor: isDark ? AppColors.darkSurface : AppColors.grey300,
      highlightColor: isDark
          ? AppColors.elevatedSurfaceOf(context)
          : AppColors.grey100,
      child: Container(
        width: width,
        height: height,
        color: AppColors.surfaceOf(context),
      ),
    );
  }

  Widget _buildErrorWidget() {
    return errorWidget ??
        Container(
          width: width,
          height: height,
          color: AppColors.grey200,
          child: const Icon(Icons.broken_image, color: AppColors.grey),
        );
  }
}
