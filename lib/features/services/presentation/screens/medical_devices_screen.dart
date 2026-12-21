import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/controllers/app_constants_controller.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import '../../data/models/medical_device_model.dart';
import '../controllers/medical_device_controller.dart';
import '../widgets/medical_device_detail_sheet.dart';

enum _DeviceFilter { all, available, offers }

class MedicalDevicesScreen extends StatefulWidget {
  const MedicalDevicesScreen({super.key});

  @override
  State<MedicalDevicesScreen> createState() => _MedicalDevicesScreenState();
}

class _MedicalDevicesScreenState extends State<MedicalDevicesScreen> {
  final MedicalDeviceController controller = Get.put(MedicalDeviceController());
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  _DeviceFilter _filter = _DeviceFilter.all;

  String get _lang => Get.locale?.languageCode ?? 'ar';
  String _t(String ar, String en, String he) =>
      _lang == 'ar' ? ar : (_lang == 'he' ? he : en);

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<MedicalDeviceModel> _apply(List<MedicalDeviceModel> all) {
    final q = _query.toLowerCase();
    return all.where((d) {
      if (_filter == _DeviceFilter.available && !d.isAvailable) return false;
      if (_filter == _DeviceFilter.offers && !d.hasDiscount) return false;
      if (q.isNotEmpty && !d.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;
    final currency = Get.isRegistered<AppConstantsController>()
        ? Get.find<AppConstantsController>().currencySymbol.value
        : 'EGP';

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              children: [
                _buildHeader(context, l10n, isDark),
                Expanded(
                  child: Obx(() {
                    if (controller.isLoading.value && controller.devices.isEmpty) {
                      return const _SkeletonGrid();
                    }

                    if (controller.devices.isEmpty) {
                      final hasError = controller.errorMessage.value.isNotEmpty;
                      return _StateMessage(
                        icon: hasError
                            ? Icons.cloud_off_rounded
                            : Icons.medical_services_outlined,
                        color: hasError ? AppColors.error : AppColors.primary,
                        title: hasError
                            ? _t('حدث خطأ ما', 'Something went wrong', 'משהו השתבש')
                            : l10n.noMedicalDevicesFound,
                        actionLabel: hasError
                            ? _t('إعادة المحاولة', 'Try again', 'נסו שוב')
                            : null,
                        onAction: () =>
                            controller.fetchDevices(forceRefresh: true),
                      );
                    }

                    final all = controller.devices.toList();
                    final list = _apply(all);

                    return Column(
                      children: [
                        _buildFilters(all, isDark, l10n),
                        Expanded(
                          child: RefreshIndicator(
                            color: AppColors.primary,
                            onRefresh: () =>
                                controller.fetchDevices(forceRefresh: true),
                            child: list.isEmpty
                                ? ListView(
                                    physics: const AlwaysScrollableScrollPhysics(
                                      parent: BouncingScrollPhysics(),
                                    ),
                                    children: [
                                      SizedBox(
                                        height: 380,
                                        child: _StateMessage(
                                          icon: Icons.search_off_rounded,
                                          color: AppColors.primary,
                                          title: _t(
                                            'لا توجد نتائج مطابقة',
                                            'No matching results',
                                            'לא נמצאו תוצאות',
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : CustomScrollView(
                                    physics: const AlwaysScrollableScrollPhysics(
                                      parent: BouncingScrollPhysics(),
                                    ),
                                    slivers: [
                                      SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(
                                          18,
                                          6,
                                          18,
                                          28,
                                        ),
                                        sliver: SliverGrid(
                                          gridDelegate:
                                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                                maxCrossAxisExtent: 260,
                                                mainAxisSpacing: 14,
                                                crossAxisSpacing: 14,
                                                childAspectRatio: 0.6,
                                              ),
                                          delegate: SliverChildBuilderDelegate(
                                            (context, i) {
                                              final d = list[i];
                                              return _AnimatedEntry(
                                                delayMs: (i * 60).clamp(0, 300),
                                                child: _DeviceCard(
                                                  device: d,
                                                  lang: _lang,
                                                  currency: currency,
                                                  isDark: isDark,
                                                  l10n: l10n,
                                                  onTap: () =>
                                                      MedicalDeviceDetailSheet.show(
                                                        context,
                                                        d,
                                                      ),
                                                ),
                                              );
                                            },
                                            childCount: list.length,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===================== HEADER + SEARCH =====================

  Widget _buildHeader(BuildContext context, AppLocalizations l10n, bool isDark) {
    final theme = Theme.of(context);
    final border = isDark ? AppColors.white.withValues(alpha: 0.08) : AppColors.border;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
      child: Column(
        children: [
          Row(
            children: [
              if (Navigator.of(context).canPop()) ...[
                O2BackButton(onTap: () => Navigator.of(context).pop()),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.medicalDevices,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                        height: 1.1,
                        color: isDark ? AppColors.white : AppColors.colorFF081F1D,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.medicalDevicesSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: isDark ? AppColors.white70 : AppColors.grey600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: _t(
                  'ابحث عن جهاز...',
                  'Search a device...',
                  'חפשו מכשיר...',
                ),
                hintStyle: TextStyle(
                  fontSize: 14,
                  color: isDark ? AppColors.white38 : AppColors.grey500,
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

  // ===================== FILTER CHIPS =====================

  Widget _buildFilters(
    List<MedicalDeviceModel> all,
    bool isDark,
    AppLocalizations l10n,
  ) {
    final counts = {
      _DeviceFilter.all: all.length,
      _DeviceFilter.available: all.where((d) => d.isAvailable).length,
      _DeviceFilter.offers: all.where((d) => d.hasDiscount).length,
    };
    final labels = {
      _DeviceFilter.all: _t('الكل', 'All', 'הכל'),
      _DeviceFilter.available: l10n.availableNow,
      _DeviceFilter.offers: l10n.specialDiscount,
    };

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
        children: _DeviceFilter.values.map((f) {
          final selected = _filter == f;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 10),
            child: GestureDetector(
              onTap: () => setState(() => _filter = f),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.primary
                      : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected
                        ? AppColors.primary
                        : (isDark
                              ? AppColors.white.withValues(alpha: 0.10)
                              : AppColors.border),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      labels[f]!,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? AppColors.white
                            : (isDark ? AppColors.white70 : AppColors.grey600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.white.withValues(alpha: 0.22)
                            : AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${counts[f]}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: selected ? AppColors.white : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ===================== DEVICE CARD =====================

class _DeviceCard extends StatelessWidget {
  final MedicalDeviceModel device;
  final String lang;
  final String currency;
  final bool isDark;
  final AppLocalizations l10n;
  final VoidCallback onTap;

  const _DeviceCard({
    required this.device,
    required this.lang,
    required this.currency,
    required this.isDark,
    required this.l10n,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final description = device.getLocalizedDescription(lang);
    final hasDiscount = device.hasDiscount;
    final pct = device.discountPercent;
    final textMain = isDark ? AppColors.white : AppColors.colorFF081F1D;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.colorFF1A2625 : AppColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? AppColors.white.withValues(alpha: 0.08)
              : AppColors.border.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.2)
                : AppColors.colorFF0F766E.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image
              AspectRatio(
                aspectRatio: 1.12,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            AppColors.primary.withValues(
                              alpha: isDark ? 0.14 : 0.08,
                            ),
                            isDark
                                ? AppColors.colorFF2A3A39
                                : AppColors.colorFFF8FAFA,
                          ],
                          radius: 0.9,
                        ),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: CachedImageWidget(
                              imageUrl: device.imageUrl,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.medical_services_outlined,
                                size: 36,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (!device.isAvailable)
                            Container(
                              color: (isDark ? Colors.black : Colors.white)
                                  .withValues(alpha: 0.6),
                              alignment: Alignment.center,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.grey600,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  l10n.currentlyUnavailable,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          if (pct != null)
                            PositionedDirectional(
                              top: 8,
                              start: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.error,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '-$pct%',
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                          if (device.isAvailable)
                            PositionedDirectional(
                              top: 10,
                              end: 10,
                              child: Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: AppColors.green,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.white,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Info
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: textMain,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: ClipRect(
                          child: Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.4,
                              color: isDark
                                  ? AppColors.white70
                                  : AppColors.grey600,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (hasDiscount)
                                  Text(
                                    '${device.price} $currency',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      decoration: TextDecoration.lineThrough,
                                      color: isDark
                                          ? AppColors.white38
                                          : AppColors.grey500,
                                    ),
                                  ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    '${hasDiscount ? device.discountedPrice : device.price} $currency',
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Transform.flip(
                              flipX: Directionality.of(context) ==
                                  TextDirection.rtl,
                              child: const Icon(
                                Icons.arrow_outward_rounded,
                                size: 18,
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================== HELPERS =====================

class _AnimatedEntry extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const _AnimatedEntry({required this.child, required this.delayMs});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 400 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 22 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}

class _StateMessage extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _StateMessage({
    required this.icon,
    required this.color,
    required this.title,
    this.actionLabel,
    this.onAction,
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
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Skeleton loading بدل الـ spinner.
class _SkeletonGrid extends StatefulWidget {
  const _SkeletonGrid();

  @override
  State<_SkeletonGrid> createState() => _SkeletonGridState();
}

class _SkeletonGridState extends State<_SkeletonGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? AppColors.colorFF2A3A39 : AppColors.colorFFF3F8F7;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final opacity = 0.45 + 0.55 * _ctrl.value;
        Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(8),
          ),
        );

        return Opacity(
          opacity: opacity,
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 74, 18, 28),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 260,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.6,
            ),
            itemCount: 6,
            itemBuilder: (_, _) => Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      decoration: BoxDecoration(
                        color: base,
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(110, 12),
                        const SizedBox(height: 8),
                        bar(150, 9),
                        const SizedBox(height: 14),
                        bar(70, 14),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}