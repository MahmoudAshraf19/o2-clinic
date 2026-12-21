import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/dept_login_guard.dart';
import 'package:o2_clinic/common/widgets/dept_widgets.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/features/booking/utils/booking_helper.dart';
import 'package:o2_clinic/features/doctors/data/services/doctors_cache_service.dart';
import 'package:o2_clinic/features/doctors/presentation/screens/all_doctor_profile_page.dart';
import 'package:o2_clinic/features/services/data/models/cosmetic_model.dart';
import 'package:o2_clinic/features/services/data/models/department_model.dart';
import 'package:o2_clinic/features/services/data/models/fs_specialized_service_model.dart';
import 'package:o2_clinic/features/services/data/models/radiology_category_model.dart';
import 'package:o2_clinic/features/services/data/services/fs_specialized_cache.dart';
import 'package:o2_clinic/features/services/presentation/controllers/cosmetic_controller.dart';
import 'package:o2_clinic/features/services/presentation/controllers/radiology_controller.dart';
import 'package:o2_clinic/features/services/presentation/controllers/services_controller.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

// Keep this relative import pointing at the same place as before.
import '../screens/ct_scan_screen.dart';

class DepartmentDoctorScreen extends StatefulWidget {
  final DepartmentModel department;
  final String serviceType;

  const DepartmentDoctorScreen({
    super.key,
    required this.department,
    required this.serviceType,
  });

  @override
  State<DepartmentDoctorScreen> createState() => _DepartmentDoctorScreenState();
}

class _DepartmentDoctorScreenState extends State<DepartmentDoctorScreen> {
  String? _expandedId;

  late final ServicesController servicesController;
  late final RadiologyController radiologyController;
  late final CosmeticController cosmeticController;

  List<DoctorModel> _doctors = [];
  List<SpecializedServiceModel> _specialized = [];
  bool _loading = true;
  bool _error = false;

  final TextEditingController _search = TextEditingController();
  String _query = '';

  bool get _isSpecialized =>
      widget.serviceType != 'radiology' && widget.serviceType != 'cosmetic';

  @override
  void initState() {
    super.initState();

    servicesController = Get.put(ServicesController());
    radiologyController = Get.put(RadiologyController());
    cosmeticController = Get.put(CosmeticController());

    if (_isSpecialized) {
      _loadSpecialized();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // ===========================================================================
  // Data
  // ===========================================================================

  Future<void> _loadSpecialized() async {
    setState(() {
      _loading = true;
      _error = false;
    });

    try {
      final results = await Future.wait([
        SpecializedCache.getData(),
        DoctorsCacheService.getDoctors(),
      ]);

      if (!mounted) return;

      final services = (results[0] as List<SpecializedServiceModel>)
          .where((e) => e.isEnabled)
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));

      final doctors = List<DoctorModel>.from(results[1] as List<DoctorModel>)
        ..sort((a, b) {
          final av = a.isTopRateEnable ? 1 : 0;
          final bv = b.isTopRateEnable ? 1 : 0;
          return bv.compareTo(av);
        });

      setState(() {
        _specialized = services;
        _doctors = doctors;
        _loading = false;
      });
    } catch (e) {
      debugPrint("💥 LOAD SPECIALIZED ERROR: $e");
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  String _norm(String v) => v.trim().toLowerCase();

  List<DoctorModel> _doctorsOf(SpecializedServiceModel s) {
    final byId = _norm(s.id);
    final byName = _norm(s.nameEn);
    return _doctors.where((doc) {
      final k = _norm(doc.specialty);
      return k == byName || (byId.isNotEmpty && k == byId);
    }).toList();
  }

  List<SpecializedServiceModel> get _filteredSpecialized {
    if (_query.isEmpty) return _specialized;
    final q = _norm(_query);
    return _specialized
        .where(
          (s) =>
              _norm(s.nameEn).contains(q) ||
              _norm(s.nameAr).contains(q) ||
              _norm(s.nameHe).contains(q),
        )
        .toList();
  }

  void _toggle(String id) =>
      setState(() => _expandedId = _expandedId == id ? null : id);

  // ===========================================================================
  // UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;

    late final String title;
    late final String subtitle;
    late final IconData icon;

    switch (widget.serviceType) {
      case 'radiology':
        title = l10n.radiologyServices;
        subtitle = l10n.chooseImagingService;
        icon = Icons.biotech_rounded;
        break;
      case 'cosmetic':
        title = l10n.cosmeticTreatments;
        subtitle = l10n.exploreCosmeticTreatments;
        icon = Icons.spa_rounded;
        break;
      default:
        title = l10n.specializedClinics;
        subtitle = l10n.chooseSpecialtyToSeeDoctors;
        icon = Icons.medical_services_rounded;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            DeptHeader(title: title, subtitle: subtitle, icon: icon),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: KeyedSubtree(
                  key: ValueKey('${widget.serviceType}_${_loading}_$_error'),
                  child: _buildContent(lang),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(String lang) {
    switch (widget.serviceType) {
      case 'radiology':
        return _buildRadiology(lang);
      case 'cosmetic':
        return _buildCosmetic(lang);
      default:
        return _buildSpecialized(lang);
    }
  }

  Widget _animatedList({
    required int count,
    required Widget Function(int index) itemBuilder,
    Future<void> Function()? onRefresh,
  }) {
    final list = ListView.builder(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
      itemCount: count,
      itemBuilder: (context, i) => DeptAnimatedEntry(
        delayMs: (i < 6 ? i : 6) * 50,
        child: itemBuilder(i),
      ),
    );

    if (onRefresh == null) return list;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: list,
    );
  }

  // ----------------------------- Specialized ---------------------------------

  Widget _buildSpecialized(String lang) {
    if (_loading) return const Center(child: CommonLoadingIndicator());

    if (_error) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          DeptStateMessage(
            icon: Icons.wifi_off_rounded,
            title: deptT(lang, 'حدث خطأ ما', 'Something went wrong', 'משהו השתבש'),
          ),
          FilledButton.icon(
            onPressed: () {
              SpecializedCache.clear();
              _loadSpecialized();
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(deptT(lang, 'إعادة المحاولة', 'Retry', 'נסו שוב')),
          ),
        ],
      );
    }

    if (_specialized.isEmpty) {
      return DeptStateMessage(
        icon: Icons.medical_services_outlined,
        title: deptT(
          lang,
          'لا توجد عيادات متاحة',
          'No specialized services found',
          'לא נמצאו שירותים מתמחים',
        ),
      );
    }

    final items = _filteredSpecialized;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Column(
        children: [
          DeptSearchField(
            controller: _search,
            hint: deptT(lang, 'ابحث عن تخصص', 'Search specialty', 'חיפוש התמחות'),
            onChanged: (v) => setState(() => _query = v.trim()),
            onClear: () {
              _search.clear();
              setState(() => _query = '');
            },
          ),
          Expanded(
            child: items.isEmpty
                ? DeptStateMessage(
                    icon: Icons.search_off_rounded,
                    title: deptT(
                      lang,
                      'لا توجد نتائج مطابقة',
                      'No matching specialties',
                      'לא נמצאו התמחויות',
                    ),
                  )
                : _animatedList(
                    count: items.length,
                    onRefresh: () async {
                      SpecializedCache.clear();
                      await _loadSpecialized();
                    },
                    itemBuilder: (i) => _specializedCard(items[i], lang),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _specializedCard(SpecializedServiceModel s, String lang) {
    final doctors = _doctorsOf(s);
    final description = s.getLocalizedDescription(lang);
    final name = s.getLocalizedName(lang);

    return DeptExpandCard(
      imageUrl: s.image,
      title: name,
      subtitle: s.getLocalizedSubtitle(lang),
      badge: deptDoctorsLabel(lang, doctors.length),
      expanded: _expandedId == s.id,
      onTap: () => _toggle(s.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (description.trim().isNotEmpty) ...[
            DeptNoteBox(icon: Icons.info_outline_rounded, text: description),
            const SizedBox(height: 14),
          ],
          if (doctors.isEmpty)
            DeptNoteBox(
              icon: Icons.person_off_rounded,
              text: AppLocalizations.of(context)!.noDoctorsAvailableForThis,
            )
          else
            ...doctors.map((d) => _doctorTile(d, name, lang)),
        ],
      ),
    );
  }

  Widget _doctorTile(DoctorModel d, String specialtyName, String lang) {
    final name = deptT(
      lang,
      d.nameAr.isNotEmpty ? d.nameAr : d.nameEn,
      d.nameEn,
      d.nameHe.isNotEmpty ? d.nameHe : d.nameEn,
    );
    final title = deptT(
      lang,
      d.titleAr.isNotEmpty ? d.titleAr : d.titleEn,
      d.titleEn,
      d.titleHe.isNotEmpty ? d.titleHe : d.titleEn,
    );
    final l10n = AppLocalizations.of(context)!;

    return DeptDoctorTile(
      name: name,
      title: title,
      specialty: specialtyName,
      imageUrl: d.image,
      isTopRated: d.isTopRateEnable,
      topRatedLabel: deptT(lang, 'الأعلى تقييماً', 'Top Rated', 'מדורג גבוה'),
      profileLabel: l10n.viewProfile,
      bookLabel: l10n.book.toUpperCase(),
      onProfile: () => Get.to(() => DoctorProfilePage(doctor: d)),
      onBook: () => ensureLoggedInThen(
        context,
        () => BookingHelper.onBookNowClicked(context, d),
      ),
    );
  }

  // ------------------------------- Radiology ---------------------------------

  Widget _buildRadiology(String lang) {
    final services = radiologyController.services;

    if (services.isEmpty) {
      return DeptStateMessage(
        icon: Icons.biotech_outlined,
        title: deptT(
          lang,
          'لا توجد خدمات أشعة متاحة',
          'No radiology services available',
          'אין שירותי הדמיה זמינים',
        ),
      );
    }

    return _animatedList(
      count: services.length,
      itemBuilder: (i) => _radiologyCard(services[i], lang),
    );
  }

  Widget _radiologyCard(RadiologyCategoryModel service, String lang) {
    final days = service.availabilityDay.length;
    final desc = service.getDesc(lang);

    return DeptExpandCard(
      imageUrl: service.image,
      title: service.getName(lang),
      subtitle: '',
      badge: deptT(
        lang,
        'متاح $days أيام أسبوعياً',
        'Available $days days a week',
        'זמין $days ימים בשבוע',
      ),
      badgeIcon: Icons.event_available_rounded,
      fallbackIcon: Icons.biotech_rounded,
      expanded: _expandedId == service.id,
      onTap: () => _toggle(service.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (desc.trim().isNotEmpty) ...[
            DeptNoteBox(icon: Icons.info_outline_rounded, text: desc),
            const SizedBox(height: 14),
          ],
          if (days > 0) ...[
            Text(
              deptT(lang, 'أيام التوفر', 'Available days', 'ימי זמינות'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: service.availabilityDay.keys
                  .map<Widget>(
                    (d) => _DayChip(label: deptTranslateDay(d.toString(), lang)),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
          ],
          if (service.id == "ct_scan")
            SizedBox(
              width: double.infinity,
              child: CommonButton(
                onPressed: () => Get.to(() => CTScanScreen()),
                text: deptT(lang, 'احجز أشعة مقطعية', 'Book CT Scan', 'הזמנת CT'),
                type: CommonButtonType.primary,
              ),
            ),
        ],
      ),
    );
  }

  // -------------------------------- Cosmetic ---------------------------------

  Widget _buildCosmetic(String lang) {
    final items = cosmeticController.cosmetics;

    if (items.isEmpty) {
      return DeptStateMessage(
        icon: Icons.spa_outlined,
        title: deptT(
          lang,
          'لا توجد علاجات تجميلية متاحة',
          'No cosmetic treatments available',
          'אין טיפולים קוסמטיים זמינים',
        ),
      );
    }

    return _animatedList(
      count: items.length,
      itemBuilder: (i) => _cosmeticCard(items[i], lang),
    );
  }

  Widget _cosmeticCard(CosmeticModel cosmetic, String lang) {
    final n = cosmetic.items.length;

    return DeptExpandCard(
      imageUrl: cosmetic.image,
      title: cosmetic.title,
      subtitle: '',
      badge: deptT(lang, '$n علاج متاح', '$n treatments available', '$n טיפולים זמינים'),
      badgeIcon: Icons.spa_rounded,
      fallbackIcon: Icons.spa_rounded,
      expanded: false,
    );
  }
}

class _DayChip extends StatelessWidget {
  final String label;
  const _DayChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.primary,
        ),
      ),
    );
  }
}