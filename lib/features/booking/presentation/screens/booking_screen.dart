import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/services/offline/offline_manager.dart';
import 'package:o2_clinic/core/widgets/offline/o2_offline_screen.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/features/booking/presentation/widgets/booking_kit.dart';
import 'package:o2_clinic/features/chat_support/presentation/widgets/support_chat_widgets.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../data/models/booking_service_model.dart';
import '../controllers/booking_controller.dart';
import '../widgets/service_card.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, this.onBack, this.showBackButton = false});

  final VoidCallback? onBack;
  final bool showBackButton;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final BookingController controller = Get.put(BookingController());
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  BookingKind? _kind;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  final Set<String> _precachedUrls = {};

  void _precacheServiceImages(
    BuildContext context,
    List<BookingServiceModel> services,
  ) {
    for (final s in services) {
      final url = s.image.trim();
      if (url.isEmpty || !_precachedUrls.add(url)) continue;
      precacheImage(
        CachedNetworkImageProvider(url, maxWidth: 600),
        context,
      ).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2PageAppBar(
        title: AppLocalizations.of(context)!.services,
        showBackButton: widget.showBackButton,
        onBack: widget.onBack,
      ),
      body: SafeArea(child: _buildServicesView(context)),
    );
  }

  Widget _buildServicesView(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Obx(() {
      if (controller.isLoading.value && controller.services.isEmpty) {
        return const _ServicesSkeleton();
      }

      if (controller.services.isEmpty) {
        final isOffline =
            Get.isRegistered<OfflineManager>() &&
            OfflineManager.instance.isOffline;
        if (isOffline) {
          return O2OfflineScreen(
            embedded: true,
            onRetry: () => controller.loadServices(forceRefresh: true),
          );
        }
        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: controller.loadServices,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            children: [
              const SizedBox(height: 120),
              _StateBlock(
                icon: Icons.medical_services_outlined,
                title: l10n.noServicesFound,
                message: bkTr(
                  context,
                  'اسحب للأسفل لإعادة التحميل',
                  'Pull down to refresh',
                  'משוך למטה לרענון',
                ),
              ),
            ],
          ),
        );
      }

      // Pre-warm service images into Flutter's decoded image cache
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _precacheServiceImages(context, controller.services);
      });

      // Keep original indexes so selectService(index) stays correct.
      final all = <({int index, BookingServiceModel model})>[
        for (var i = 0; i < controller.services.length; i++)
          (index: i, model: controller.services[i]),
      ];
      final q = _query.toLowerCase();
      final items = all.where((e) {
        if (_kind != null && bookingKindOf(e.model) != _kind) return false;
        if (q.isNotEmpty && !e.model.title.toLowerCase().contains(q)) {
          return false;
        }
        return true;
      }).toList();
      final showFeatured = q.isEmpty && _kind == null && items.length >= 3;
      final bottomPad = widget.showBackButton
          ? 28.0
          : 118.0 + MediaQuery.paddingOf(context).bottom;
      final gridItems = showFeatured ? items.sublist(1) : items;

      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: controller.loadServices,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(child: _buildIntro(context, all.length)),
                SliverToBoxAdapter(child: _buildSearch(context)),
                SliverToBoxAdapter(child: _buildKindFilters(context, all)),
                if (items.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 60),
                      child: _StateBlock(
                        icon: Icons.search_off_rounded,
                        title: bkTr(
                          context,
                          'لا توجد نتائج مطابقة',
                          'No matching results',
                          'לא נמצאו תוצאות',
                        ),
                      ),
                    ),
                  )
                else ...[
                  if (showFeatured)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                        child: _Entry(
                          key: ValueKey('f_${items.first.model.id}'),
                          child: SizedBox(
                            height: 250,
                            child: ServiceCard(
                              featured: true,
                              model: items.first.model,
                              onTap: () =>
                                  controller.selectService(items.first.index),
                            ),
                          ),
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(18, 0, 18, bottomPad),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 280,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.86,
                          ),
                      delegate: SliverChildBuilderDelegate((context, i) {
                        final e = gridItems[i];
                        return _Entry(
                          key: ValueKey(e.model.id),
                          delayMs: (i * 30).clamp(0, 150),
                          child: ServiceCard(
                            model: e.model,
                            onTap: () => controller.selectService(e.index),
                          ),
                        );
                      }, childCount: gridItems.length),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildIntro(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(22, 10, 18, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.chooseTheMedicalServiceYou,
              style: TextStyle(
                fontSize: 18,
                height: 1.3,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.2,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKindFilters(
    BuildContext context,
    List<({int index, BookingServiceModel model})> all,
  ) {
    final counts = <BookingKind, int>{};
    for (final e in all) {
      final k = bookingKindOf(e.model);
      counts[k] = (counts[k] ?? 0) + 1;
    }
    if (counts.length < 2) return const SizedBox(height: 4);

    final theme = Theme.of(context);
    Widget chip({
      required String label,
      required int count,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.borderOf(context),
              ),
            ),
            child: Text(
              '$label  $count',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AppColors.white
                    : theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.8),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          children: [
            chip(
              label: bkTr(context, 'الكل', 'All', 'הכל'),
              count: all.length,
              selected: _kind == null,
              onTap: () => setState(() => _kind = null),
            ),
            for (final k in BookingKind.values)
              if (counts.containsKey(k))
                chip(
                  label: k.label(context),
                  count: counts[k]!,
                  selected: _kind == k,
                  onTap: () => setState(() => _kind = _kind == k ? null : k),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearch(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _query = v.trim()),
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: bkTr(
              context,
              'ابحث عن خدمة...',
              'Search a service...',
              'חפשו שירות...',
            ),
            hintStyle: TextStyle(
              fontSize: 14,
              color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
            ),
            prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary),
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
    );
  }
}

// ============================================================================

class _StateBlock extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;

  const _StateBlock({required this.icon, required this.title, this.message});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 104,
          height: 104,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primary.withValues(alpha: 0.10),
          ),
          child: Icon(
            icon,
            size: 50,
            color: AppColors.primary.withValues(alpha: 0.75),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimaryOf(context),
          ),
        ),
        if (message != null) ...[
          const SizedBox(height: 6),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
        ],
      ],
    );
  }
}

class _Entry extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const _Entry({super.key, required this.child, this.delayMs = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 180 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}

/// Skeleton يتحرك أثناء التحميل الأول.
class _ServicesSkeleton extends StatefulWidget {
  const _ServicesSkeleton();

  @override
  State<_ServicesSkeleton> createState() => _ServicesSkeletonState();
}

class _ServicesSkeletonState extends State<_ServicesSkeleton>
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
    final base = isDark ? AppColors.white12 : AppColors.primary.withValues(alpha: 0.08);

    Widget block(double h) => Container(
      height: h,
      decoration: BoxDecoration(
        color: base,
        borderRadius: BorderRadius.circular(24),
      ),
    );

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) => Opacity(
        opacity: 0.45 + 0.55 * _ctrl.value,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              child: Column(
                children: [
                  block(52),
                  const SizedBox(height: 16),
                  block(250),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: block(200)),
                      const SizedBox(width: 14),
                      Expanded(child: block(200)),
                    ],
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