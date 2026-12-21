import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/booking_service_model.dart';

/// نوع الخدمة (نفس منطق BookingController._getServiceType).
enum BookingKind { specialized, radiology, cosmetic, device, test }

BookingKind bookingKindOf(BookingServiceModel s) {
  final id = s.id.toLowerCase();
  final title = s.titleEn.toLowerCase();
  final category = s.category.toLowerCase();

  if (id == 'medical_device' ||
      title.contains('medical device') ||
      category.contains('device')) {
    return BookingKind.device;
  } else if (title.contains('radiology') || category.contains('diagnostics')) {
    return BookingKind.radiology;
  } else if (title.contains('cosmetic') || category.contains('aesthetics')) {
    return BookingKind.cosmetic;
  } else if (s.id == 'Sleep_study' || s.id == 'pulmonary_function') {
    return BookingKind.test;
  }
  return BookingKind.specialized;
}

extension BookingKindX on BookingKind {
  String label(BuildContext c) {
    switch (this) {
      case BookingKind.specialized:
        return bkTr(c, 'عيادات', 'Clinics', 'מרפאות');
      case BookingKind.radiology:
        return bkTr(c, 'تشخيص', 'Diagnostics', 'אבחון');
      case BookingKind.cosmetic:
        return bkTr(c, 'تجميل', 'Aesthetics', 'אסתטיקה');
      case BookingKind.device:
        return bkTr(c, 'أجهزة', 'Devices', 'מכשירים');
      case BookingKind.test:
        return bkTr(c, 'فحوصات', 'Tests', 'בדיקות');
    }
  }
}

/// كارت خدمة. [featured] = true يعرض النسخة الكبيرة.
class ServiceCard extends StatefulWidget {
  final BookingServiceModel model;
  final VoidCallback? onTap;
  final bool featured;

  const ServiceCard({
    super.key,
    required this.model,
    this.onTap,
    this.featured = false,
  });

  @override
  State<ServiceCard> createState() => _ServiceCardState();
}

class _ServiceCardState extends State<ServiceCard> {
  bool _pressed = false;

  Widget _imageFallback() => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.primary, AppColors.primaryDark],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final model = widget.model;
    final featured = widget.featured;
    final radius = featured ? 28.0 : 22.0;
    final description = model.description.isNotEmpty
        ? model.description
        : l10n.highQualityMedicalService;

    // chevron_right يتعكس تلقائياً في RTL:
    // LTR (يمين) => ">"   |   RTL (شمال) => "<"
    const arrow = Icons.chevron_right_rounded;

    return Semantics(
      button: true,
      label: model.title,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: AppColors.black.withValues(alpha: 0.10),
                  blurRadius: featured ? 24 : 14,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _imageFallback(),
                  if (model.image.trim().isNotEmpty)
                    CachedImageWidget(
                      imageUrl: model.image,
                      memCacheWidth: featured ? 900 : 480,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _imageFallback(),
                    ),

                  // Clean bottom scrim (no blur)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          AppColors.black.withValues(alpha: 0.82),
                          AppColors.black.withValues(alpha: 0.45),
                          AppColors.transparent,
                        ],
                        stops: const [0, 0.45, 0.8],
                      ),
                    ),
                  ),

                  if (featured)
                    PositionedDirectional(
                      top: 14,
                      start: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          bookingKindOf(model).label(context),
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                  PositionedDirectional(
                    start: featured ? 20 : 14,
                    end: featured ? 20 : 14,
                    bottom: featured ? 20 : 14,
                    child: featured
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                model.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  height: 1.2,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.white.withValues(alpha: 0.85),
                                  fontSize: 13,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  18,
                                  9,
                                  10,
                                  9,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      l10n.explore,
                                      style: const TextStyle(
                                        color: AppColors.primaryDark,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      arrow,
                                      color: AppColors.primaryDark,
                                      size: 20,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      model.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.white,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        height: 1.2,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      description,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.white.withValues(
                                          alpha: 0.78,
                                        ),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: AppColors.white.withValues(alpha: 0.18),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  arrow,
                                  color: AppColors.white,
                                  size: 20,
                                ),
                              ),
                            ],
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