import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../../common/widgets/common_button.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import '../../../../core/theme/app_colors.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../services/data/models/radiology_category_model.dart';
import '../../../services/data/models/radiologist_model.dart';
import 'radiologist_profile_screen.dart';
import '../../presentation/screens/radiology_booking_screen.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class RadiologyProfileScreen extends StatefulWidget {
  final RadiologyCategoryModel service;

  const RadiologyProfileScreen({super.key, required this.service});

  @override
  State<RadiologyProfileScreen> createState() => _RadiologyProfileScreenState();
}

class _RadiologyProfileScreenState extends State<RadiologyProfileScreen> {
  static const double _expandedHeight = 280;
  static const _weekOrder = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  bool _aboutExpanded = false;
  RadiologistModel? _radiologist;
  bool _isLoadingDoctor = true;

  String get _langCode => Get.locale?.languageCode ?? 'en';
  String get _todayKey => _weekOrder[DateTime.now().weekday - 1];
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  @override
  void initState() {
    super.initState();
    _fetchRadiologist();
  }

  Future<void> _fetchRadiologist() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('Radiologist')
          .doc('Radiologist')
          .get();
      if (!mounted) return;
      if (doc.exists && doc.data() != null) {
        setState(() {
          _radiologist = RadiologistModel.fromMap(doc.id, doc.data()!);
          _isLoadingDoctor = false;
        });
      } else {
        setState(() => _isLoadingDoctor = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingDoctor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildHeroAppBar(context),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildQuickStats(),
                      const SizedBox(height: 18),
                      _buildDoctorCard(),
                      _buildAboutCard(),
                      const SizedBox(height: 16),
                      _buildAvailabilityCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  // ===================== HERO =====================

  Widget _buildHeroAppBar(BuildContext context) {
    final service = widget.service;
    final l10n = AppLocalizations.of(context)!;
    final topPadding = MediaQuery.paddingOf(context).top;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return SliverAppBar(
      pinned: true,
      stretch: true,
      expandedHeight: _expandedHeight,
      backgroundColor: AppColors.primaryDark,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      leadingWidth: 68,
      leading: Padding(
        padding: const EdgeInsetsDirectional.only(start: 18, end: 6),
        child: Center(
          child: _GlassButton(
            icon: isRtl
                ? Icons.arrow_forward_ios_rounded
                : Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 18),
          child: Center(child: _AvailableBadge(label: l10n.available)),
        ),
      ],
      flexibleSpace: LayoutBuilder(
        builder: (context, constraints) {
          final minH = kToolbarHeight + topPadding;
          final t = ((constraints.maxHeight - minH) / (_expandedHeight - minH))
              .clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: 'service_${service.id}',
                child: service.image.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: service.image,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => _heroFallback(),
                        placeholder: (_, _) => _heroFallback(),
                      )
                    : Image.asset(
                        'assets/images/common/placeholder.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _heroFallback(),
                      ),
              ),
              // Gradient overlay (gets stronger when collapsed)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.black.withValues(alpha: 0.35),
                      AppColors.black.withValues(alpha: 0.10),
                      AppColors.primaryDark.withValues(alpha: 0.92),
                    ],
                    stops: const [0, 0.4, 1],
                  ),
                ),
              ),
              Container(
                color: AppColors.primaryDark.withValues(alpha: (1 - t) * 0.95),
              ),
              // Collapsed title
              PositionedDirectional(
                start: 76,
                end: 130,
                top: topPadding,
                height: kToolbarHeight,
                child: Opacity(
                  opacity: (1 - t * 2).clamp(0.0, 1.0),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      service.getName(_langCode),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
              ),
              // Expanded content
              Positioned(
                left: 20,
                right: 20,
                bottom: 22,
                child: Opacity(
                  opacity: ((t - 0.3) / 0.7).clamp(0.0, 1.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.medical_services_rounded,
                              size: 13,
                              color: AppColors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l10n.radiology,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.white,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        service.getName(_langCode),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 28,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                          color: AppColors.white,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.advancedDiagnosticImaging,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: AppColors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _heroFallback() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [AppColors.primary, AppColors.primaryDark],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: const Center(
      child: Icon(Icons.biotech_rounded, size: 72, color: Colors.white24),
    ),
  );

  // ===================== QUICK STATS =====================

  Widget _buildQuickStats() {
    final l10n = AppLocalizations.of(context)!;
    final days = widget.service.availabilityDay.length;

    return Row(
      children: [
        Expanded(
          child: _StatTile(
            icon: Icons.local_hospital_rounded,
            label: l10n.radiologyDepartment,
            value: l10n.radiology,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatTile(
            icon: Icons.event_available_rounded,
            label: l10n.availableDays,
            value: '$days',
          ),
        ),
      ],
    );
  }

  // ===================== DOCTOR =====================

  Widget _buildDoctorCard() {
    if (_isLoadingDoctor) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Container(
          height: 92,
          decoration: _cardDecoration(),
          child: const Center(
            child: CommonLoadingIndicator(color: AppColors.primary),
          ),
        ),
      );
    }

    if (_radiologist == null || !_radiologist!.isActive) {
      return const SizedBox.shrink();
    }

    final doctor = _radiologist!;
    final name = doctor.getName(_langCode);
    final title = doctor.getTitle(_langCode);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => Get.to(() => RadiologistProfileScreen(radiologist: doctor)),
          child: Ink(
            decoration: _cardDecoration(),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                    ),
                  ),
                  child: CircleAvatar(
                    backgroundColor: Theme.of(context).cardColor,
                    backgroundImage: doctor.image.isNotEmpty
                        ? CachedNetworkImageProvider(doctor.image)
                        : const AssetImage(
                                'assets/images/common/Doctor_avatar.jpg',
                              )
                              as ImageProvider,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _langCode == 'ar' ? 'عرض الملف الشخصي' : 'View Profile',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).textTheme.bodyMedium?.color
                              ?.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isRtl
                        ? Icons.arrow_back_ios_new_rounded
                        : Icons.arrow_forward_ios_rounded,
                    textDirection: TextDirection.ltr,
                    size: 14,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===================== ABOUT =====================

  Widget _buildAboutCard() {
    final l10n = AppLocalizations.of(context)!;
    final about = widget.service.getDesc(_langCode).trim();
    final text = about.isEmpty ? l10n.noDescriptionAvailable : about;
    final canExpand = about.length > 120;

    return Container(
      width: double.infinity,
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.info_rounded, l10n.aboutThisService),
          const SizedBox(height: 14),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: Text(
              text,
              maxLines: _aboutExpanded ? null : 3,
              overflow: _aboutExpanded
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
              style: _bodyStyle(),
            ),
          ),
          if (canExpand)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _aboutExpanded = !_aboutExpanded),
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _aboutExpanded ? l10n.showLess : l10n.readMore,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: _aboutExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 250),
                      child: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ===================== AVAILABILITY =====================

  String _translateDay(String day, String langCode) {
    day = day.toLowerCase().trim();
    if (langCode == 'ar') {
      const m = {
        'monday': 'الإثنين',
        'tuesday': 'الثلاثاء',
        'wednesday': 'الأربعاء',
        'thursday': 'الخميس',
        'friday': 'الجمعة',
        'saturday': 'السبت',
        'sunday': 'الأحد',
      };
      return m[day] ?? day;
    } else if (langCode == 'he') {
      const m = {
        'monday': 'שני',
        'tuesday': 'שלישי',
        'wednesday': 'רביעי',
        'thursday': 'חמישי',
        'friday': 'שישי',
        'saturday': 'שבת',
        'sunday': 'ראשון',
      };
      return m[day] ?? day;
    }
    return day.isEmpty ? day : day[0].toUpperCase() + day.substring(1);
  }

  String _formatTimeRange(String range, BuildContext context) {
    try {
      final parts = range.split('-');
      if (parts.length != 2) return range;

      String formatTime(String time24) {
        final tParts = time24.split(':');
        int h = int.parse(tParts[0]);
        int m = int.parse(tParts[1]);
        String amPm = "AM";
        if (h >= 12) {
          amPm = "PM";
          if (h > 12) h -= 12;
        }
        if (h == 0) h = 12;
        final l10n = AppLocalizations.of(context)!;
        final localizedAmPm = amPm == "AM" ? l10n.am : l10n.pm;
        return "${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')} $localizedAmPm";
      }

      return "${formatTime(parts[0].trim())} - ${formatTime(parts[1].trim())}";
    } catch (e) {
      return range;
    }
  }

  Widget _buildAvailabilityCard() {
    final l10n = AppLocalizations.of(context)!;
    final entries = widget.service.availabilityDay.entries.toList()
      ..sort((a, b) {
        int idx(String k) {
          final i = _weekOrder.indexOf(k.toLowerCase().trim());
          return i < 0 ? 99 : i;
        }
        return idx(a.key).compareTo(idx(b.key));
      });

    return Container(
      width: double.infinity,
      decoration: _cardDecoration(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(Icons.schedule_rounded, l10n.availableDays),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            Text(l10n.noAvailabilityProvided, style: _bodyStyle())
          else
            ...entries.map((e) {
              final isToday = e.key.toLowerCase().trim() == _todayKey;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isToday
                      ? AppColors.primary.withValues(alpha: _isDark ? 0.18 : 0.08)
                      : Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isToday
                        ? AppColors.primary
                        : AppColors.borderOf(context),
                    width: isToday ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isToday
                            ? AppColors.primary
                            : AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.calendar_today_rounded,
                        color: isToday ? AppColors.white : AppColors.primary,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _translateDay(e.key, _langCode),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: Theme.of(context).textTheme.bodyLarge?.color,
                            ),
                          ),
                          if (isToday)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                _langCode == 'ar'
                                    ? 'اليوم'
                                    : (_langCode == 'he' ? 'היום' : 'Today'),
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _formatTimeRange(e.value.toString(), context),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _sectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: Theme.of(context).textTheme.bodyLarge?.color,
            ),
          ),
        ),
      ],
    );
  }

  // ===================== BOTTOM BAR =====================

  Widget _buildBottomBar() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: SizedBox(
            height: 54,
            width: double.infinity,
            child: CommonButton(
              onPressed: () {
                O2Nav.to(
                  () => RadiologyBookingScreen(service: widget.service),
                  type: O2TransitionType.sharedAxisHorizontal,
                );
              },
              text: AppLocalizations.of(context)!.bookAppointment,
              type: CommonButtonType.primary,
              icon: Icons.calendar_month_rounded,
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
              borderRadius: BorderRadius.circular(18),
              elevation: 0,
              textStyle: const TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ===================== STYLES =====================

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: AppColors.borderOf(context)),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.06),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  TextStyle _bodyStyle() => TextStyle(
    fontSize: 13.5,
    height: 1.8,
    color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.85),
    fontWeight: FontWeight.w500,
  );
}

class _GlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _GlassButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.white.withValues(alpha: 0.20),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.white.withValues(alpha: 0.30)),
        ),
        child: Icon(
          icon,
          textDirection: TextDirection.ltr,
          size: 18,
          color: AppColors.white,
        ),
      ),
    );
  }
}

class _AvailableBadge extends StatelessWidget {
  final String label;
  const _AvailableBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.white.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF7CFFB2),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).textTheme.bodyMedium?.color
                        ?.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}