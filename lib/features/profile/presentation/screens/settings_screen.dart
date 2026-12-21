import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:o2_clinic/common/widgets/common_dialogs.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/localization/locale_controller.dart';
import 'package:o2_clinic/features/auth/data/services/user_firestore_service.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'change_language_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/motion/app_motion.dart';
import '../../../../core/motion/app_transitions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../core/widgets/moderation_dialogs.dart';
import '../../../../core/widgets/o2_page_header.dart';
import '../../../chat_support/presentation/screens/support_chat_screen.dart';
import '../../../dashboard/presentation/tour/dashboard_tour_controller.dart';
import 'html_content_screen.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _kNotifAppointments = 'notif_appointments_enabled';
  static const _kNotifLab = 'notif_lab_enabled';

  bool appointmentsEnabled = true;
  bool labAnalysisEnabled = false;
  late final Future<DocumentSnapshot> _versionFuture;

  @override
  void initState() {
    super.initState();
    _loadNotificationPrefs();
    _versionFuture = FirebaseFirestore.instance
        .collection('app_constants')
        .doc('version')
        .get();
  }

  Future<void> _loadNotificationPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      appointmentsEnabled = prefs.getBool(_kNotifAppointments) ?? true;
      labAnalysisEnabled = prefs.getBool(_kNotifLab) ?? false;
    });
  }

  Future<void> _updateNotificationPref({
    bool? appointments,
    bool? lab,
  }) async {
    final nextAppointments = appointments ?? appointmentsEnabled;
    final nextLab = lab ?? labAnalysisEnabled;
    setState(() {
      appointmentsEnabled = nextAppointments;
      labAnalysisEnabled = nextLab;
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNotifAppointments, nextAppointments);
    await prefs.setBool(_kNotifLab, nextLab);

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      try {
        await UserFirestoreService.instance.updateUser(
          uid: uid,
          data: {
            'settings.notifications.appointments': nextAppointments,
            'settings.notifications.lab_analysis': nextLab,
            'settings.notifications.allow_push': true,
          },
        );
      } catch (e) {
        debugPrint('Failed to sync notification prefs: $e');
      }
    }
  }

  void _openHtml(String title, String key) {
    O2Nav.to(
      () => HtmlContentScreen(
        title: title,
        collection: 'app_constants',
        docId: key,
        fieldName: key,
      ),
      type: O2TransitionType.fadeScale,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2PageAppBar(
        title: l10n?.settings ?? 'Settings',
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    l10n?.manageYourClinicPreferences ??
                        'Manage your clinic preferences.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Theme.of(context).textTheme.bodyMedium?.color
                          ?.withValues(alpha: 0.68),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                O2StaggeredEntrance(
                  index: 0,
                  child: _AssistanceBanner(
                    onTap: () => O2Nav.to(
                      () => const SupportChatScreen(),
                      type: O2TransitionType.sharedAxisVertical,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Preferences
                O2StaggeredEntrance(
                  index: 1,
                  child: Obx(() {
                    final code =
                        Get.find<LocaleController>().currentLanguageCode;
                    String displayLang = 'English';
                    if (code == 'ar') displayLang = 'العربية';
                    if (code == 'he') displayLang = 'עברית';

                    return _Group(
                      children: [
                        _SettingsRow(
                          icon: Icons.language_rounded,
                          title: l10n?.language ?? 'Language',
                          trailingText: displayLang,
                          onTap: () => O2Nav.to(
                            () => const ChangeLanguageScreen(),
                            type: O2TransitionType.fadeScale,
                          ),
                        ),
                        _SettingsRow(
                          icon: Icons.dark_mode_rounded,
                          title: l10n?.theme ?? 'Theme',
                          trailingText: isDark
                              ? l10n?.darkTheme ?? 'Dark'
                              : l10n?.lightTheme ?? 'Light',
                          onTap: () => CommonDialogs.showBottomSheet(
                            context,
                            backgroundColor: Theme.of(context).cardColor,
                            child: const _ThemeSelectionBottomSheet(),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
                const SizedBox(height: 24),

                // Notifications
                _SectionLabel(l10n?.notifications ?? 'Notifications'),
                _Group(
                  children: [
                    _SettingsRow(
                      icon: Icons.event_available_rounded,
                      title: l10n?.appointments ?? 'Appointments',
                      subtitle: l10n?.alertsForBookings ?? 'Alerts for bookings',
                      trailing: _Toggle(
                        value: appointmentsEnabled,
                        onChanged: (v) =>
                            _updateNotificationPref(appointments: v),
                      ),
                      onTap: () => _updateNotificationPref(
                        appointments: !appointmentsEnabled,
                      ),
                    ),
                    _SettingsRow(
                      icon: Icons.science_rounded,
                      title: l10n?.labAnalysis ?? 'Lab Analysis',
                      subtitle:
                          l10n?.resultNotifications ?? 'Result notifications',
                      trailing: _Toggle(
                        value: labAnalysisEnabled,
                        onChanged: (v) => _updateNotificationPref(lab: v),
                      ),
                      onTap: () =>
                          _updateNotificationPref(lab: !labAnalysisEnabled),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Legal
                _Group(
                  children: [
                    _SettingsRow(
                      icon: Icons.privacy_tip_rounded,
                      title: l10n?.privacyPolicy ?? 'Privacy Policy',
                      onTap: () => _openHtml(
                        l10n?.privacyPolicy ?? 'Privacy Policy',
                        'privacyPolicy',
                      ),
                    ),
                    _SettingsRow(
                      icon: Icons.gavel_rounded,
                      title: l10n?.termsAndConditions ?? 'Terms and Conditions',
                      onTap: () => _openHtml(
                        l10n?.termsAndConditions ?? 'Terms and Conditions',
                        'termsAndConditions',
                      ),
                    ),
                    _SettingsRow(
                      icon: Icons.block_rounded,
                      title: Localizations.localeOf(context).languageCode == 'ar'
                          ? 'المستخدمون المحظورون'
                          : (Localizations.localeOf(context).languageCode == 'he'
                                ? 'משתמשים חסומים'
                                : 'Blocked Users'),
                      onTap: () =>
                          ModerationDialogs.showBlockedUsersSheet(context),
                    ),
                    _SettingsRow(
                      icon: Icons.explore_outlined,
                      title: l10n?.tourReplay ?? 'Replay App Tour',
                      onTap: () {
                        Get.back();
                        DashboardTourController.instance.replayTour();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 28),

                Center(
                  child: FutureBuilder<DocumentSnapshot>(
                    future: _versionFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const SizedBox(
                          height: 20,
                          width: 20,
                          child: CommonLoadingIndicator(strokeWidth: 2),
                        );
                      }
                      String version = '1.0';
                      if (snapshot.hasData && snapshot.data!.exists) {
                        final data =
                            snapshot.data!.data() as Map<String, dynamic>?;
                        if (data != null && data['app_version'] != null) {
                          version = data['app_version'].toString();
                        }
                      }
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Version $version',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).textTheme.bodyMedium?.color
                                ?.withValues(alpha: 0.7),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: AppColors.primaryAccentOf(context),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i != children.length - 1) {
        items.add(
          Divider(
            height: 1,
            indent: 70,
            endIndent: 16,
            color: AppColors.borderOf(context),
          ),
        );
      }
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(children: items),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? trailing;
  final VoidCallback onTap;

  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailingText,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final muted = Theme.of(context).textTheme.bodyMedium?.color?.withValues(
      alpha: 0.62,
    );

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 20, color: accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText!,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: muted,
                ),
              ),
              const SizedBox(width: 4),
            ],
            if (trailing != null)
              trailing!
            else
              Icon(
                isRtl
                    ? Icons.chevron_left_rounded
                    : Icons.chevron_right_rounded,
                textDirection: TextDirection.ltr,
                size: 22,
                color: AppColors.muted,
              ),
          ],
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Toggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Switch.adaptive(
      value: value,
      onChanged: onChanged,
      activeTrackColor: AppColors.primary,
    );
  }
}

class _AssistanceBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _AssistanceBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [AppColors.primary, AppColors.primaryDark],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.25),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n?.needAssistance ?? 'Need assistance?',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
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
                        Flexible(
                          child: Text(
                            l10n?.text247DigitalConcierge ??
                                '24/7 Digital Concierge',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.chat_bubble_rounded,
                  size: 24,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeSelectionBottomSheet extends StatelessWidget {
  const _ThemeSelectionBottomSheet();

  Widget _option(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool selected,
    required String mode,
    required ThemeMode themeMode,
  }) {
    final accent = AppColors.primaryAccentOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          if (Get.isRegistered<ThemeController>()) {
            await Get.find<ThemeController>().setThemeMode(themeMode);
          } else {
            Get.changeThemeMode(themeMode);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('theme_mode', mode);
          }
          if (context.mounted) Navigator.pop(context);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.10) : null,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? accent : AppColors.borderOf(context),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: selected ? accent : AppColors.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, color: accent),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeMode = Get.isRegistered<ThemeController>()
        ? Get.find<ThemeController>().themeMode
        : (Theme.of(context).brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light);
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderOf(context),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              l10n?.theme ?? 'Theme',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: 16),
            _option(
              context,
              icon: Icons.light_mode_rounded,
              label: l10n?.lightTheme ?? 'Light',
              selected: activeMode == ThemeMode.light,
              mode: 'light',
              themeMode: ThemeMode.light,
            ),
            _option(
              context,
              icon: Icons.dark_mode_rounded,
              label: l10n?.darkTheme ?? 'Dark',
              selected: activeMode == ThemeMode.dark,
              mode: 'dark',
              themeMode: ThemeMode.dark,
            ),
            _option(
              context,
              icon: Icons.brightness_auto_rounded,
              label: lang == 'ar'
                  ? 'تلقائي حسب النظام'
                  : (lang == 'he' ? 'ברירת מחדל של המערכת' : 'System Default'),
              selected: activeMode == ThemeMode.system,
              mode: 'system',
              themeMode: ThemeMode.system,
            ),
          ],
        ),
      ),
    );
  }
}