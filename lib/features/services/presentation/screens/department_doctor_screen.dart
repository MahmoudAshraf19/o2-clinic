import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/dept_login_guard.dart';
import 'package:o2_clinic/common/widgets/dept_widgets.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/features/booking/utils/booking_helper.dart';
import 'package:o2_clinic/features/doctors/data/services/doctors_cache_service.dart';
import 'package:o2_clinic/features/doctors/presentation/screens/all_doctor_profile_page.dart';
import 'package:o2_clinic/features/services/data/models/fs_specialized_service_model.dart';
import 'package:o2_clinic/features/services/data/services/fs_specialized_cache.dart';

class DepartmentDoctorScreen extends StatefulWidget {
  final SpecializedServiceModel department;

  const DepartmentDoctorScreen({super.key, required this.department});

  @override
  State<DepartmentDoctorScreen> createState() => _DepartmentDoctorScreenState();
}

class _DepartmentDoctorScreenState extends State<DepartmentDoctorScreen> {
  String? _expandedId;

  List<SpecializedServiceModel> _departments = [];
  List<DoctorModel> _doctors = [];

  bool _loading = true;
  bool _error = false;

  final TextEditingController _search = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final Map<String, GlobalKey> _keys = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ===========================================================================
  // Data
  // ===========================================================================

  Future<void> _load() async {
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

      final departments = (results[0] as List<SpecializedServiceModel>)
          .where((d) => d.isEnabled)
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));

      final doctors = List<DoctorModel>.from(results[1] as List<DoctorModel>)
        ..sort((a, b) {
          final av = a.isTopRateEnable ? 1 : 0;
          final bv = b.isTopRateEnable ? 1 : 0;
          return bv.compareTo(av);
        });

      final hasSelected = departments.any((d) => d.id == widget.department.id);

      setState(() {
        _departments = departments;
        _doctors = doctors;
        _expandedId = hasSelected
            ? widget.department.id
            : (departments.isNotEmpty ? departments.first.id : null);
        _loading = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        final id = _expandedId;
        if (id != null) _scrollTo(id);
      });
    } catch (e) {
      debugPrint("💥 DepartmentDoctorScreen ERROR: $e");
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  String _norm(String v) => v.trim().toLowerCase();

  List<DoctorModel> _doctorsOf(SpecializedServiceModel d) {
    final byId = _norm(d.id);
    final byName = _norm(d.nameEn);
    return _doctors.where((doc) {
      final s = _norm(doc.specialty);
      return s == byName || (byId.isNotEmpty && s == byId);
    }).toList();
  }

  List<SpecializedServiceModel> get _filtered {
    if (_query.isEmpty) return _departments;
    final q = _norm(_query);
    return _departments
        .where(
          (d) =>
              _norm(d.nameEn).contains(q) ||
              _norm(d.nameAr).contains(q) ||
              _norm(d.nameHe).contains(q),
        )
        .toList();
  }

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, () => GlobalKey());

  void _scrollTo(String id) {
    final ctx = _keys[id]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      alignment: 0.04,
    );
  }

  void _toggle(String id) {
    final willOpen = _expandedId != id;
    setState(() => _expandedId = willOpen ? id : null);
    if (willOpen) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _scrollTo(id);
      });
    }
  }

  // ===========================================================================
  // UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            DeptHeader(
              title: deptT(lang, 'تخصصاتنا', 'Our Specialties', 'ההתמחויות שלנו'),
              subtitle: deptT(
                lang,
                'اختر القسم لاستكشاف خدماتنا الطبية وأطبائنا.',
                'Select a department to explore our medical services.',
                'בחרו מחלקה כדי לגלות את השירותים הרפואיים שלנו.',
              ),
              icon: Icons.medical_services_rounded,
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _loading
                    ? const Center(
                        key: ValueKey('loading'),
                        child: CommonLoadingIndicator(),
                      )
                    : _error
                        ? _buildError(lang)
                        : _buildBody(lang),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(String lang) {
    return Column(
      key: const ValueKey('error'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        DeptStateMessage(
          icon: Icons.wifi_off_rounded,
          title: deptT(
            lang,
            'حدث خطأ ما',
            'Something went wrong',
            'משהו השתבש',
          ),
          message: deptT(
            lang,
            'تحقق من الاتصال وحاول مرة أخرى.',
            'Check your connection and try again.',
            'בדקו את החיבור ונסו שוב.',
          ),
        ),
        FilledButton.icon(
          onPressed: () {
            SpecializedCache.clear();
            _load();
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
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

  Widget _buildBody(String lang) {
    final items = _filtered;

    return GestureDetector(
      key: const ValueKey('content'),
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Column(
        children: [
          DeptSearchField(
            controller: _search,
            hint: deptT(
              lang,
              'ابحث عن تخصص',
              'Search specialty',
              'חיפוש התמחות',
            ),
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
                : RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () async {
                      SpecializedCache.clear();
                      await _load();
                    },
                    child: ListView.builder(
                      controller: _scroll,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                      itemCount: items.length,
                      itemBuilder: (context, i) {
                        final dept = items[i];
                        return DeptAnimatedEntry(
                          key: ValueKey('entry_${dept.id}'),
                          delayMs: (i < 6 ? i : 6) * 50,
                          child: KeyedSubtree(
                            key: _keyFor(dept.id),
                            child: _buildCard(dept, lang),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(SpecializedServiceModel dept, String lang) {
    final doctors = _doctorsOf(dept);
    final description = dept.getLocalizedDescription(lang);
    final deptName = dept.getLocalizedName(lang);

    return DeptExpandCard(
      imageUrl: dept.image,
      title: deptName,
      subtitle: dept.getLocalizedSubtitle(lang),
      badge: deptDoctorsLabel(lang, doctors.length),
      expanded: _expandedId == dept.id,
      onTap: () => _toggle(dept.id),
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
              text: deptT(
                lang,
                'لا يوجد أطباء متاحون في هذا التخصص حالياً.',
                'No doctors available in this specialty right now.',
                'אין רופאים זמינים בהתמחות זו כרגע.',
              ),
            )
          else
            ...doctors.map((d) => _buildDoctor(d, deptName, lang)),
        ],
      ),
    );
  }

  Widget _buildDoctor(DoctorModel d, String deptName, String lang) {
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

    return DeptDoctorTile(
      name: name,
      title: title,
      specialty: deptName,
      imageUrl: d.image,
      isTopRated: d.isTopRateEnable,
      topRatedLabel: deptT(lang, 'الأعلى تقييماً', 'Top Rated', 'מדורג גבוה'),
      profileLabel: deptT(lang, 'الملف الشخصي', 'Profile', 'פרופיל'),
      bookLabel: deptT(lang, 'احجز', 'Book', 'הזמן'),
      onProfile: () => O2Nav.to(
        () => DoctorProfilePage(doctor: d),
        type: O2TransitionType.fadeScale,
      ),
      onBook: () => ensureLoggedInThen(
        context,
        () => BookingHelper.onBookNowClicked(context, d),
      ),
    );
  }
}