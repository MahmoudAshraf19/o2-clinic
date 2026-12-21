import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../features/auth/presentation/widgets/consent_checkbox.dart';
import '../../../features/doctors/presentation/screens/all_doctors_screen.dart';
import '../../../features/booking/presentation/screens/booking_screen.dart';
import '../../../features/chat_support/presentation/screens/contact_us_screen.dart';
import '../../../features/dashboard/presentation/screens/dashboard_home_screen.dart';
import '../../../features/dashboard/presentation/screens/dashboard_profile_screen.dart';
import '../../../features/dashboard/presentation/tour/dashboard_tour_controller.dart';
import '../../../features/dashboard/presentation/tour/dashboard_tour_targets.dart';
import '../../widgets/app_bar/o2_app_bar.dart';
import '../../widgets/offline/o2_offline_banner.dart';
import '../controllers/navigation_controller.dart';
import '../widgets/app_bottom_navigation_bar.dart';

class NavigationShell extends StatefulWidget {
  const NavigationShell({super.key});

  @override
  State<NavigationShell> createState() => _NavigationShellState();
}

class _NavigationShellState extends State<NavigationShell> {
  DateTime? _lastBackPressedAt;
  final DashboardTourKeys _tourKeys = DashboardTourKeys();

  @override
  void initState() {
    super.initState();
    DashboardTourTargets.activeKeys = _tourKeys;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _verifyConsentAndNotificationPrompt();
    });
  }

  @override
  void dispose() {
    if (DashboardTourTargets.activeKeys == _tourKeys) {
      DashboardTourTargets.activeKeys = null;
    }
    super.dispose();
  }

  Future<void> _verifyConsentAndNotificationPrompt() async {
    if (!mounted) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await ConsentGateDialog.ensureAccepted(context, user);
    }
    // Request OS notification permission only after the user has entered the main app
    // (never during Splash Screen).
    if (!kIsWeb) {
      try {
        final settings = await NotificationService.instance.getPermissionStatus();
        if (settings.authorizationStatus.name == 'notDetermined') {
          await NotificationService.instance.requestPermission();
        }
      } catch (_) {}
    }
    if (mounted) {
      unawaited(DashboardTourController.instance.maybeStartTour(context));
    }
  }

  String _exitPromptText(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar') return 'اضغط رجوع مرة أخرى للخروج من التطبيق';
    if (lang == 'he') return 'לחץ שוב חזור ליציאה מהאפליקציה';
    return 'Press back again to exit the app';
  }

  void _showExitPrompt(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final isDark = AppColors.isDark(context);

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        elevation: 6,
        backgroundColor:
            isDark ? AppColors.elevatedSurfaceOf(context) : AppColors.brandBlue,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: isDark
              ? BorderSide(color: AppColors.borderOf(context))
              : BorderSide.none,
        ),
        content: Row(
          children: [
            const Icon(
              Icons.exit_to_app_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _exitPromptText(context),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  final List<Widget> _tabs = <Widget>[
    const DashboardHomeScreen(),
    const AllDoctorsScreen(showBackButton: false),
    BookingScreen(),
    const ContactUsScreen(),
    const DashboardProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final NavigationController controller = Get.find<NavigationController>();

    return Obx(() {
      final index = controller.currentIndex.value.clamp(0, _tabs.length - 1);
      final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

      final scaffold = Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: index == 0 ? const O2AppBar() : null,
        body: Column(
          children: [
            const O2OfflineBanner(),
            Expanded(
              child: IndexedStack(
                index: index,
                children: _tabs,
              ),
            ),
          ],
        ),
        bottomNavigationBar: const AppBottomNavigationBar(),
      );

      if (!isAndroid) {
        return DashboardTourScope(keys: _tourKeys, child: scaffold);
      }

      return DashboardTourScope(
        keys: _tourKeys,
        child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (controller.currentIndex.value != 0) {
            controller.changeTab(0);
            return;
          }

          final now = DateTime.now();
          if (_lastBackPressedAt == null ||
              now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
            _lastBackPressedAt = now;
            _showExitPrompt(context);
            return;
          }

          SystemNavigator.pop();
        },
        child: scaffold,
        ),
      );
    });
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    );
  }
}
