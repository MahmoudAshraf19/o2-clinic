// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/core/services/offline/offline_manager.dart';
import 'package:o2_clinic/core/widgets/offline/o2_offline_screen.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/core/motion/app_motion.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/features/doctors/data/services/doctors_cache_service.dart';
import 'package:o2_clinic/features/services/data/models/fs_specialized_service_model.dart';
import 'package:o2_clinic/features/services/data/services/fs_specialized_cache.dart';
import 'package:o2_clinic/common/widgets/dept_login_guard.dart';
import 'package:o2_clinic/features/booking/utils/booking_helper.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../screens/all_doctor_profile_page.dart';
import '../widgets/all_category_chips.dart';
import '../widgets/all_doctor_card.dart';
import '../widgets/all_search_bar.dart';

class AllDoctorsScreen extends StatefulWidget {
  const AllDoctorsScreen({super.key, this.onBack, this.showBackButton = true});

  final VoidCallback? onBack;
  final bool showBackButton;

  @override
  State<AllDoctorsScreen> createState() => _AllDoctorsScreenState();
}

class _AllDoctorsScreenState extends State<AllDoctorsScreen> {
  static const int _pageSize = 10;

  final TextEditingController _searchController = TextEditingController();

  List<DoctorModel> _allDoctors = [];
  List<SpecializedServiceModel> _specialized = [];
  List<DoctorModel> _filteredDoctors = [];
  bool _isLoading = true;
  bool _hasError = false;
  String _selectedCategory = 'All';
  int _displayCount = _pageSize;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ===========================================================================
  // Data
  // ===========================================================================

  Future<void> _loadData() async {
    try {
      if (mounted) {
        setState(() {
          _isLoading = true;
          _hasError = false;
        });
      }

      final results = await Future.wait([
        DoctorsCacheService.getDoctors(),
        SpecializedCache.getData(),
      ]);

      final doctors = results[0] as List<DoctorModel>;
      final specialized = results[1] as List<SpecializedServiceModel>;

      if (!mounted) return;

      setState(() {
        _allDoctors = doctors;
        _specialized = specialized;
        _filteredDoctors = _buildFilteredDoctors();
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('💥 LOAD DOCTORS SCREEN ERROR: $e');
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _refresh() async {
    DoctorsCacheService.clearCache();
    SpecializedCache.clear();
    await _loadData();
  }

  void _onSearchChanged(String value) {
    setState(() {
      _query = value.trim().toLowerCase();
      _displayCount = _pageSize;
      _filteredDoctors = _buildFilteredDoctors();
    });
  }

  void _onCategorySelected(String category) {
    setState(() {
      _selectedCategory = category;
      _displayCount = _pageSize;
      _filteredDoctors = _buildFilteredDoctors();
    });
  }

  SpecializedServiceModel? _matchSpecialized(String rawSpecialty) {
    final target = _normalizeCategory(rawSpecialty);
    if (target.isEmpty) return null;

    for (final item in _specialized) {
      if (_normalizeCategory(item.id) == target ||
          _normalizeCategory(item.nameEn) == target ||
          _normalizeCategory(item.nameAr) == target ||
          _normalizeCategory(item.nameHe) == target) {
        return item;
      }
    }

    // Fuzzy token fallback (handles minor spelling drift like thoracic_sugery_endoscopy)
    final targetTokens = rawSpecialty
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF\u0590-\u05FF]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 3)
        .toSet();
    if (targetTokens.isEmpty) return null;

    SpecializedServiceModel? best;
    int bestScore = 0;
    for (final item in _specialized) {
      final candidateStr = '${item.id} ${item.nameEn} ${item.nameAr} ${item.nameHe}';
      final candidateTokens = candidateStr
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF\u0590-\u05FF]+'), ' ')
          .trim()
          .split(RegExp(r'\s+'))
          .where((t) => t.length >= 3)
          .toSet();
      int score = 0;
      for (final t in targetTokens) {
        if (candidateTokens.contains(t) ||
            candidateTokens.any((c) => c.startsWith(t) || t.startsWith(c))) {
          score++;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = item;
      }
    }
    return bestScore >= 1 ? best : null;
  }

  String _canonicalCategoryKey(DoctorModel doctor) {
    final matched = _matchSpecialized(doctor.specialty);
    if (matched != null && matched.id.isNotEmpty) {
      return _normalizeCategory(matched.id);
    }
    return _normalizeCategory(doctor.specialty);
  }

  String _specialtyOf(DoctorModel doctor) {
    final locale = mounted ? Localizations.localeOf(context).languageCode : 'en';
    final matched = _matchSpecialized(doctor.specialty);
    if (matched != null) {
      return matched.getLocalizedName(locale);
    }
    return _beautifyCategory(doctor.specialty);
  }

  Map<String, String> _buildLocalizedCategories() {
    final locale = Localizations.localeOf(context).languageCode;
    final Map<String, String> result = {'All': 'All'};

    for (final item in _specialized) {
      final key = _normalizeCategory(item.id.isNotEmpty ? item.id : item.nameEn);
      if (key.isEmpty) continue;
      result[key] = item.getLocalizedName(locale);
    }

    for (final doctor in _allDoctors) {
      final key = _canonicalCategoryKey(doctor);
      if (key.isEmpty) continue;
      result.putIfAbsent(key, () => _specialtyOf(doctor));
    }

    return result;
  }

  List<DoctorModel> _buildFilteredDoctors() {
    final query = _query;

    return _allDoctors.where((doctor) {
      final localizedSpec = _specialtyOf(doctor).toLowerCase();
      final matchesSearch = query.isEmpty ||
          doctor.nameEn.toLowerCase().contains(query) ||
          doctor.nameAr.toLowerCase().contains(query) ||
          doctor.nameHe.toLowerCase().contains(query) ||
          doctor.specialty.toLowerCase().contains(query) ||
          localizedSpec.contains(query) ||
          doctor.titleEn.toLowerCase().contains(query) ||
          doctor.titleAr.toLowerCase().contains(query) ||
          doctor.titleHe.toLowerCase().contains(query);

      final matchesCategory = _selectedCategory == 'All' ||
          _canonicalCategoryKey(doctor) == _selectedCategory;

      return matchesSearch && matchesCategory;
    }).toList();
  }

  String _normalizeCategory(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF\u0590-\u05FF]'), '');
  }

  String _beautifyCategory(String value) {
    final raw = value.replaceAll('-', ' ').replaceAll('_', ' ').trim();
    if (raw.isEmpty) return value;

    return raw
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .map((e) => e[0].toUpperCase() + e.substring(1).toLowerCase())
        .join(' ');
  }

  String _t(String ar, String en, String he) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar') return ar;
    if (lang == 'he') return he;
    return en;
  }

  String _countLabel(int n) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar') {
      if (n == 1) return 'طبيب واحد';
      if (n == 2) return 'طبيبان';
      return n <= 10 ? '$n أطباء' : '$n طبيب';
    }
    if (lang == 'he') return n == 1 ? 'רופא אחד' : '$n רופאים';
    return n == 1 ? '1 doctor' : '$n doctors';
  }

  void _openProfile(DoctorModel doctor, String heroTag) {
    O2Nav.to(
      () => DoctorProfilePage(
        doctor: doctor,
        localizedSpecialty: _specialtyOf(doctor),
        heroTag: heroTag,
      ),
      type: O2TransitionType.heroSurface,
    );
  }

  // ===========================================================================
  // UI
  // ===========================================================================

  Widget _buildTopSection() {
    final accent = AppColors.primaryAccentOf(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Row(
        children: [
          if (widget.showBackButton) ...[
            O2BackButton(
              onTap: widget.onBack ?? () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)!.allDoctors,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                    color: AppColors.textPrimaryOf(context),
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context)!.chooseYourSpecialist,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: AppColors.textSecondaryOf(context),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (!_isLoading && !_hasError) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.people_alt_rounded, size: 16, color: accent),
                  const SizedBox(width: 6),
                  Text(
                    '${_allDoctors.length}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopSection(),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _refresh,
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                        child: SearchBarWidget(
                          controller: _searchController,
                          onChanged: _onSearchChanged,
                        ),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _PinnedHeaderDelegate(
                        height: 62,
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child: CategoryChips(
                          categories: _buildLocalizedCategories(),
                          selectedCategory: _selectedCategory,
                          onSelected: _onCategorySelected,
                        ),
                      ),
                    ),
                    ..._buildBodySlivers(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBodySlivers() {
    if (_isLoading) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) => const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: _SkeletonCard(),
              ),
              childCount: 4,
            ),
          ),
        ),
      ];
    }

    final isOffline =
        Get.isRegistered<OfflineManager>() && OfflineManager.instance.isOffline;

    if (_hasError || (_allDoctors.isEmpty && isOffline)) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: O2OfflineScreen(
            embedded: true,
            onRetry: _loadData,
          ),
        ),
      ];
    }

    if (_filteredDoctors.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildMessage(
            image: 'assets/images/no_doctors_found.png',
            icon: Icons.search_off_rounded,
            title: AppLocalizations.of(context)!.noDoctorsFound,
          ),
        ),
      ];
    }

    final hasMore = _displayCount < _filteredDoctors.length;
    final visibleCount = hasMore ? _displayCount : _filteredDoctors.length;

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 16,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _countLabel(_filteredDoctors.length),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              if (index == visibleCount) {
                final remaining = _filteredDoctors.length - _displayCount;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: CommonButton(
                    onPressed: () => setState(() => _displayCount += _pageSize),
                    text:
                        '${_t('عرض المزيد', 'Load More', 'טען עוד')} ($remaining)',
                    type: CommonButtonType.outline,
                    borderRadius: BorderRadius.circular(16),
                  ),
                );
              }

              final doctor = _filteredDoctors[index];
              final heroTag = O2HeroTags.doctorAvatar(
                doctor.id.isNotEmpty ? doctor.id : '${doctor.nameEn}_$index',
                scope: 'all_doctors',
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: DoctorCard(
                  key: ValueKey('doc_${doctor.nameEn}_$index'),
                  doctor: doctor,
                  localizedSpecialty: _specialtyOf(doctor),
                  heroTag: heroTag,
                  onViewProfile: () => _openProfile(doctor, heroTag),
                  onBook: () => ensureLoggedInThen(
                    context,
                    () => BookingHelper.onBookNowClicked(context, doctor),
                  ),
                ),
              );
            },
            childCount: hasMore ? visibleCount + 1 : visibleCount,
          ),
        ),
      ),
    ];
  }

  Widget _buildMessage({
    String? image,
    required IconData icon,
    required String title,
    Widget? action,
  }) {
    final accent = AppColors.primaryAccentOf(context);

    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (image != null)
            Image.asset(
              image,
              width: 220,
              height: 220,
              errorBuilder: (_, _, _) => _iconBubble(icon, accent),
            )
          else
            _iconBubble(icon, accent),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
          if (action != null) ...[const SizedBox(height: 18), action],
        ],
      ),
    );
  }

  Widget _iconBubble(IconData icon, Color accent) {
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: accent.withValues(alpha: 0.10),
      ),
      child: Icon(icon, size: 42, color: accent),
    );
  }
}

// ============================================================================
// Pinned chips header
// ============================================================================

class _PinnedHeaderDelegate extends SliverPersistentHeaderDelegate {
  _PinnedHeaderDelegate({
    required this.height,
    required this.color,
    required this.child,
  });

  final double height;
  final Color color;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: color,
      alignment: Alignment.center,
      decoration: null,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedHeaderDelegate old) => true;
}

// ============================================================================
// Loading skeleton
// ============================================================================

class _SkeletonCard extends StatefulWidget {
  const _SkeletonCard();

  @override
  State<_SkeletonCard> createState() => _SkeletonCardState();
}

class _SkeletonCardState extends State<_SkeletonCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _bar(BuildContext context, {double? w, double h = 12}) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: AppColors.elevatedSurfaceOf(context),
          borderRadius: BorderRadius.circular(8),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 96,
                  height: 118,
                  decoration: BoxDecoration(
                    color: AppColors.elevatedSurfaceOf(context),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _bar(context, h: 16),
                      const SizedBox(height: 10),
                      _bar(context, w: 140),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          _bar(context, w: 70, h: 22),
                          const SizedBox(width: 8),
                          _bar(context, w: 60, h: 22),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _bar(context, w: 46, h: 44),
                const SizedBox(width: 8),
                Expanded(child: _bar(context, h: 44)),
                const SizedBox(width: 8),
                Expanded(child: _bar(context, h: 44)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}