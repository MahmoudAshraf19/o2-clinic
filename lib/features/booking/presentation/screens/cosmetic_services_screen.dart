import 'package:flutter/material.dart';
import '../../../../common/widgets/common_button.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/o2_page_header.dart';
import '../../../services/data/models/cosmetic_category_model.dart';
import '../controllers/cosmetic_services_controller.dart';
import 'cosmetic_booking_screen.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class CosmeticServicesScreen extends StatefulWidget {
  final VoidCallback? onBack;

  const CosmeticServicesScreen({super.key, this.onBack});

  @override
  State<CosmeticServicesScreen> createState() => _CosmeticServicesScreenState();
}

class _CosmeticServicesScreenState extends State<CosmeticServicesScreen>
    with AutomaticKeepAliveClientMixin {
  final CosmeticServicesController c = Get.put(
    CosmeticServicesController(),
    permanent: true,
  );

  final TextEditingController _searchCtrl = TextEditingController();
  int expandedIndex = -1;
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  String get _lang => Get.locale?.languageCode ?? 'en';
  bool get _isAr => _lang == 'ar';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopSection(),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  // ===================== HEADER =====================

  Widget _buildTopSection() {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Column(
        children: [
          Row(
            children: [
              O2BackButton(
                onTap: widget.onBack ?? () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isAr ? "العلاجات التجميلية" : "Cosmetic Treatments",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                        color: theme.brightness == Brightness.dark
                            ? AppColors.white
                            : AppColors.primary,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isAr
                          ? "اختر الخدمة التجميلية المناسبة لك"
                          : "Choose your aesthetic service",
                      style: TextStyle(
                        fontSize: 12.5,
                        color: theme.textTheme.bodyMedium?.color?.withValues(
                          alpha: 0.7,
                        ),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Search
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() {
                _query = v.trim();
                expandedIndex = -1;
              }),
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: _isAr ? "ابحث عن خدمة..." : "Search a service...",
                hintStyle: TextStyle(
                  fontSize: 14,
                  color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.primary,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===================== CONTENT =====================

  Widget _buildContent() {
    return Obx(() {
      if (c.loading) {
        return const Center(child: CommonLoadingIndicator());
      }

      if (c.error.isNotEmpty) {
        return _StateMessage(
          icon: Icons.cloud_off_rounded,
          color: AppColors.error,
          title: _isAr ? "حدث خطأ ما" : "Something went wrong",
          message: c.error,
          action: CommonButton(
            onPressed: () => c.load(forceRefresh: true),
            type: CommonButtonType.primary,
            text: _isAr ? "إعادة المحاولة" : "Try again",
          ),
        );
      }

      final all = c.services;
      if (all.isEmpty) {
        return _StateMessage(
          icon: Icons.spa_outlined,
          color: AppColors.primary,
          title: _isAr ? "لم يتم العثور على خدمات" : "No cosmetic services found",
        );
      }

      final q = _query.toLowerCase();
      final services = q.isEmpty
          ? all.toList()
          : all
                .where((s) => s.getName(_lang).toLowerCase().contains(q))
                .toList();

      if (services.isEmpty) {
        return _StateMessage(
          icon: Icons.search_off_rounded,
          color: AppColors.primary,
          title: _isAr ? "لا توجد نتائج مطابقة" : "No matching results",
          message: _isAr
              ? "جرّب كلمة بحث مختلفة"
              : "Try a different search term",
        );
      }

      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => Future.sync(() => c.load(forceRefresh: true)),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              itemCount: services.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                    child: Text(
                      _isAr
                          ? "${services.length} خدمة متاحة"
                          : "${services.length} services available",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).textTheme.bodyMedium?.color
                            ?.withValues(alpha: 0.65),
                      ),
                    ),
                  );
                }
                final i = index - 1;
                return _AnimatedEntry(
                  delayMs: (i * 70).clamp(0, 350),
                  child: _buildCosmeticCard(index: i, service: services[i]),
                );
              },
            ),
          ),
        ),
      );
    });
  }

  Widget _buildCosmeticCard({
    required int index,
    required CosmeticCategoryModel service,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bool isExpanded = expandedIndex == index;
    final desc = service.getDesc(_lang).trim();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isExpanded
            ? Color.alphaBlend(
                AppColors.primary.withValues(alpha: isDark ? 0.10 : 0.035),
                theme.cardColor,
              )
            : theme.cardColor,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: isExpanded ? AppColors.primary : AppColors.borderOf(context),
          width: isExpanded ? 1.6 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isExpanded ? 0.16 : 0.05),
            blurRadius: isExpanded ? 26 : 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(26),
              onTap: () =>
                  setState(() => expandedIndex = isExpanded ? -1 : index),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    _ServiceImage(
                      urlOrAsset: service.image,
                      isHighlighted: isExpanded,
                      fallbackIcon: service.getBadgeIcon(),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 250),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.25,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppColors.white
                                  : (isExpanded
                                        ? AppColors.primary
                                        : AppColors.textPrimary),
                            ),
                            child: Text(service.getName(_lang)),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  service.getBadgeIcon(),
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    _isAr ? "تجميلية" : "Aesthetic",
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isExpanded
                            ? AppColors.primary
                            : AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: AnimatedRotation(
                        turns: isExpanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 250),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: isExpanded ? AppColors.white : AppColors.primary,
                          size: 26,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: isExpanded
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Divider(color: AppColors.borderOf(context), height: 16),
                          const SizedBox(height: 8),
                          if (desc.isNotEmpty)
                            Text(
                              desc,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.7,
                                color: theme.textTheme.bodyMedium?.color
                                    ?.withValues(alpha: 0.88),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: _PrimaryButton(
                              text: _isAr ? 'احجز الآن' : 'Book Now',
                              onPressed: () => Get.to(
                                () => CosmeticBookingScreen(model: service),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

/// أنيميشن دخول (Fade + Slide) للكروت.
class _AnimatedEntry extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const _AnimatedEntry({required this.child, required this.delayMs});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}

class _StateMessage extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? message;
  final Widget? action;

  const _StateMessage({
    required this.icon,
    required this.color,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: color),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: Theme.of(context).textTheme.bodyMedium?.color
                      ?.withValues(alpha: 0.7),
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

class _ServiceImage extends StatelessWidget {
  final String urlOrAsset;
  final bool isHighlighted;
  final IconData fallbackIcon;

  const _ServiceImage({
    required this.urlOrAsset,
    required this.isHighlighted,
    required this.fallbackIcon,
  });

  bool get _isNetwork => urlOrAsset.trim().startsWith("http");

  @override
  Widget build(BuildContext context) {
    const double s = 82;

    if (urlOrAsset.isEmpty) {
      return Container(
        width: s,
        height: s,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.18),
              AppColors.primary.withValues(alpha: 0.06),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Icon(fallbackIcon, color: AppColors.primary, size: 34),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: s,
      height: s,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isHighlighted
              ? AppColors.primary.withValues(alpha: 0.5)
              : AppColors.transparent,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isHighlighted ? 0.25 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: _isNetwork
          ? CachedImageWidget(
              imageUrl: urlOrAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _ImageFallback(icon: fallbackIcon),
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const _ImageFallback(icon: Icons.hourglass_bottom_rounded),
            )
          : Image.asset(
              urlOrAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _ImageFallback(icon: fallbackIcon),
            ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  final IconData icon;

  const _ImageFallback({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.08),
      alignment: Alignment.center,
      child: Icon(
        icon,
        color: AppColors.primary.withValues(alpha: 0.65),
        size: 28,
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;

  const _PrimaryButton({required this.text, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return CommonButton(
      onPressed: onPressed,
      text: text,
      type: CommonButtonType.primary,
      icon: Icons.calendar_month_rounded,
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      padding: const EdgeInsets.symmetric(vertical: 15),
      textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
    );
  }
}