import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/common/widgets/common_avatar.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/features/booking/utils/booking_helper.dart';
import 'package:o2_clinic/features/chat_doctors/presentation/screens/patient_chat_screen.dart';
import 'package:o2_clinic/features/services/data/services/fs_specialized_cache.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

class DoctorProfilePage extends StatefulWidget {
  final DoctorModel doctor;
  final String? localizedSpecialty;
  final String? heroTag;

  const DoctorProfilePage({
    super.key,
    required this.doctor,
    this.localizedSpecialty,
    this.heroTag,
  });

  @override
  State<DoctorProfilePage> createState() => _DoctorProfilePageState();
}

class _DoctorProfilePageState extends State<DoctorProfilePage> {
  static const _weekOrder = [
    'saturday',
    'sunday',
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
  ];

  bool _aboutExpanded = false;
  String? _resolvedSpecialty;

  @override
  void initState() {
    super.initState();
    if (widget.localizedSpecialty == null) {
      _fetchSpecialty();
    } else {
      _resolvedSpecialty = widget.localizedSpecialty;
    }
  }

  String? _lastLocale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context).languageCode;
    if (_lastLocale != locale) {
      _lastLocale = locale;
      _fetchSpecialty();
    }
  }

  // ===========================================================================
  // Data helpers
  // ===========================================================================

  Future<void> _fetchSpecialty() async {
    final specializedList = await SpecializedCache.getData();
    if (!mounted) return;

    final locale = Localizations.localeOf(context).languageCode;
    final raw = widget.doctor.specialty;
    final targetId = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

    for (final item in specializedList) {
      final itemId = item.id.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      final itemEn =
          item.nameEn.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (itemId == targetId || itemEn == targetId) {
        if (mounted) {
          setState(() => _resolvedSpecialty = item.getLocalizedName(locale));
        }
        return;
      }
    }

    // Fuzzy token fallback for slight spelling drift (e.g. thoracic_sugery_endoscopy)
    final targetTokens = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 3)
        .toSet();
    for (final item in specializedList) {
      final cTokens = '${item.id} ${item.nameEn}'
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
          .trim()
          .split(RegExp(r'\s+'))
          .where((t) => t.length >= 3)
          .toSet();
      if (targetTokens.any((t) =>
          cTokens.contains(t) ||
          cTokens.any((c) => c.startsWith(t) || t.startsWith(c)))) {
        if (mounted) {
          setState(() => _resolvedSpecialty = item.getLocalizedName(locale));
        }
        return;
      }
    }
  }

  String _t(String ar, String en, String he) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar') return ar;
    if (lang == 'he') return he;
    return en;
  }

  String _localizedDay(String dayKey) {
    final l10n = AppLocalizations.of(context)!;
    switch (dayKey.trim().toLowerCase()) {
      case 'monday':
        return l10n.monday;
      case 'tuesday':
        return l10n.tuesday;
      case 'wednesday':
        return l10n.wednesday;
      case 'thursday':
        return l10n.thursday;
      case 'friday':
        return l10n.friday;
      case 'saturday':
        return l10n.saturday;
      case 'sunday':
        return l10n.sunday;
      default:
        return dayKey;
    }
  }

  String _todayKey() {
    const byWeekday = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];
    return byWeekday[DateTime.now().weekday - 1];
  }

  String _doctorName() {
    final d = widget.doctor;
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar' && d.nameAr.isNotEmpty) return d.nameAr;
    if (lang == 'he' && d.nameHe.isNotEmpty) return d.nameHe;
    return d.nameEn;
  }

  String _doctorTitle() {
    final d = widget.doctor;
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar' && d.titleAr.isNotEmpty) return d.titleAr;
    if (lang == 'he' && d.titleHe.isNotEmpty) return d.titleHe;
    return d.titleEn;
  }

  String _doctorDescription() {
    final d = widget.doctor;
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar' && d.descriptionAr.isNotEmpty) return d.descriptionAr;
    if (lang == 'he' && d.descriptionHe.isNotEmpty) return d.descriptionHe;
    return d.descriptionEn;
  }

  String _formatValue(dynamic v) {
    if (v is Iterable) return v.map((e) => e.toString()).join('  •  ');
    return v.toString();
  }

  List<MapEntry<String, dynamic>> _sortedAvailability() {
    final entries = widget.doctor.availabilityDay.entries.toList();
    entries.sort((a, b) {
      final ai = _weekOrder.indexOf(a.key.trim().toLowerCase());
      final bi = _weekOrder.indexOf(b.key.trim().toLowerCase());
      return (ai == -1 ? 99 : ai).compareTo(bi == -1 ? 99 : bi);
    });
    return entries;
  }

  // ===========================================================================
  // Build
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  _buildHero(),
                  const SizedBox(height: 56),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        _Reveal(delayMs: 80, child: _buildAbout()),
                        const SizedBox(height: 16),
                        _Reveal(delayMs: 160, child: _buildAvailability()),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _buildBottomBar(),
        ],
      ),
    );
  }

  // ===========================================================================
  // Hero
  // ===========================================================================

  Widget _buildHero() {
    final doctor = widget.doctor;
    final title = _doctorTitle();
    final specialty = _resolvedSpecialty ?? doctor.specialty;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.primary,
                AppColors.primary.withValues(alpha: 0.78),
              ],
            ),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(36),
              bottomRight: Radius.circular(36),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                PositionedDirectional(
                  end: -40,
                  top: 20,
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                ),
                PositionedDirectional(
                  start: -30,
                  bottom: 10,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 64),
                  child: Column(
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: O2BackButton(
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      const SizedBox(height: 4),
                      _buildAvatar(),
                      const SizedBox(height: 16),
                      Text(
                        _doctorName(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                          color: Colors.white,
                          height: 1.15,
                        ),
                      ),
                      if (title.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (specialty.trim().isNotEmpty)
                            _heroChip(
                              Icons.medical_services_rounded,
                              specialty,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        PositionedDirectional(
          start: 20,
          end: 20,
          bottom: -40,
          child: _Reveal(delayMs: 0, child: _buildStatsCard()),
        ),
      ],
    );
  }

  Widget _buildAvatar() {
    final doctor = widget.doctor;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: widget.heroTag != null
              ? Hero(
                  tag: widget.heroTag!,
                  child: CommonAvatar(
                    size: 112,
                    imageUrl: doctor.image,
                    assetPath: 'assets/images/common/Doctor_avatar.jpg',
                  ),
                )
              : CommonAvatar(
                  size: 112,
                  imageUrl: doctor.image,
                  assetPath: 'assets/images/common/Doctor_avatar.jpg',
                ),
        ),
        if (doctor.isTopRateEnable)
          PositionedDirectional(
            end: 2,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: const Color(0xFF22C55E),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
              ),
              child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
            ),
          ),
      ],
    );
  }

  Widget _heroChip(IconData icon, String label, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: highlight
            ? const Color(0xFFFFB400).withValues(alpha: 0.95)
            : Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlight ? Colors.transparent : Colors.white.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // Stats
  // ===========================================================================

  Widget _buildStatsCard() {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);
    final doctor = widget.doctor;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _stat(
              icon: Icons.workspace_premium_rounded,
              value: '${doctor.yearsExperience}+',
              label: l10n.yearsExp,
              accent: accent,
            ),
            _divider(),
            _stat(
              icon: Icons.event_available_rounded,
              value: '${doctor.availabilityDay.length}',
              label: l10n.availableDays,
              accent: accent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider() =>
      VerticalDivider(width: 1, thickness: 1, color: AppColors.borderOf(context));

  Widget _stat({
    required IconData icon,
    required String value,
    required String label,
    required Color accent,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: accent),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // Sections
  // ===========================================================================

  Widget _sectionCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(IconData icon, String text) {
    final accent = AppColors.primaryAccentOf(context);
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAbout() {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);
    final about = _doctorDescription().trim();
    final isLong = about.length > 140;

    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.person_outline_rounded, l10n.about),
          const SizedBox(height: 14),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Text(
              about.isEmpty ? l10n.noDescriptionAvailable : about,
              maxLines: _aboutExpanded ? null : 4,
              overflow:
                  _aboutExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: _bodyStyle(),
            ),
          ),
          if (about.isNotEmpty && isLong) ...[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _aboutExpanded = !_aboutExpanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _aboutExpanded ? l10n.showLess : l10n.readMore,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: _aboutExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 250),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAvailability() {
    final l10n = AppLocalizations.of(context)!;
    final entries = _sortedAvailability();
    final today = _todayKey();

    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.calendar_month_rounded, l10n.availableDays),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            Text(l10n.noAvailabilityProvided, style: _bodyStyle())
          else
            ...entries.map(
              (e) => _dayRow(
                day: _localizedDay(e.key),
                time: _formatValue(e.value),
                isToday: e.key.trim().toLowerCase() == today,
              ),
            ),
        ],
      ),
    );
  }

  Widget _dayRow({
    required String day,
    required String time,
    required bool isToday,
  }) {
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isToday
            ? accent.withValues(alpha: 0.10)
            : AppColors.elevatedSurfaceOf(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isToday
              ? accent.withValues(alpha: 0.5)
              : AppColors.borderOf(context),
          width: isToday ? 1.4 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isToday ? accent : accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            alignment: Alignment.center,
            child: Text(
              day.isEmpty ? '' : day.characters.first.toUpperCase(),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: isToday ? Colors.white : accent,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        day,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _t('اليوم', 'Today', 'היום'),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 14,
                      color: AppColors.textSecondaryOf(context),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        time,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // Bottom bar
  // ===========================================================================

  Widget _buildBottomBar() {
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        border: Border(top: BorderSide(color: AppColors.borderOf(context))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () =>
                    Get.to(() => PatientChatScreen(doctor: widget.doctor)),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: accent.withValues(alpha: 0.10),
                    border: Border.all(color: accent.withValues(alpha: 0.4)),
                  ),
                  child: Tooltip(
                    message: l10n.chatMessage,
                    child: Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: accent,
                      size: 24,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: CommonButton(
                    onPressed: () =>
                        BookingHelper.onBookNowClicked(context, widget.doctor),
                    icon: Icons.calendar_today_outlined,
                    iconSize: 18,
                    text: l10n.bookAppointment,
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                    type: CommonButtonType.primary,
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _bodyStyle() => TextStyle(
        fontSize: 14,
        height: 1.65,
        color: AppColors.textSecondaryOf(context),
        fontWeight: FontWeight.w500,
      );
}

/// Fade + slide-up entrance.
class _Reveal extends StatelessWidget {
  final int delayMs;
  final Widget child;

  const _Reveal({required this.delayMs, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 450 + delayMs),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}