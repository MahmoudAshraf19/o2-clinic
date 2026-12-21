import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_preview/device_preview.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:o2_clinic/core/localization/locale_controller.dart';
import 'package:o2_clinic/core/theme/theme_controller.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'common/controllers/app_constants_controller.dart';
import 'common/controllers/global_auth_controller.dart';
import 'core/errors/app_error.dart';
import 'core/errors/error_logger.dart';
import 'core/errors/error_ui.dart';
import 'core/errors/exception_mapper.dart';
import 'core/motion/app_motion.dart';
import 'core/motion/app_transitions.dart';
import 'core/routes/app_pages.dart';
import 'core/services/notification_service.dart';
import 'core/services/offline/offline_manager.dart';
import 'core/theme/app_theme.dart';
import 'features/discounts/presentation/controllers/welcome_discount_controller.dart';
import 'features/notifications/presentation/controllers/notifications_controller.dart';
import 'firebase_options.dart';

Future<void> main() async {
  try {
    final binding = WidgetsFlutterBinding.ensureInitialized();
    FlutterNativeSplash.preserve(widgetsBinding: binding);

    // Global error observability & widget boundary (non-PII)
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      final mapped = ExceptionMapper.map(
        details.exception,
        stackTrace: details.stack,
        feature: 'flutter_framework',
        operation: details.library ?? 'build',
        logError: false,
      ).copyWith(severity: AppErrorSeverity.fatal);
      ErrorLogger.instance.log(mapped, stackTrace: details.stack);
    };
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      final mapped = ExceptionMapper.map(
        error,
        stackTrace: stack,
        feature: 'platform_dispatcher',
        operation: 'uncaught_async',
        logError: false,
      ).copyWith(severity: AppErrorSeverity.fatal);
      ErrorLogger.instance.log(mapped, stackTrace: stack);
      return true;
    };
    ErrorWidget.builder = (FlutterErrorDetails details) {
      final mapped = ExceptionMapper.map(
        details.exception,
        stackTrace: details.stack,
        feature: 'widget_boundary',
        operation: 'build',
        logError: false,
      ).copyWith(severity: AppErrorSeverity.fatal);
      ErrorLogger.instance.log(mapped, stackTrace: details.stack);
      return O2SafeErrorFallback(correlationId: mapped.correlationId);
    };

    // Load only supported locales for fast cold start
    await Future.wait([
      initializeDateFormatting('en'),
      initializeDateFormatting('ar'),
      initializeDateFormatting('he'),
    ]);

    if (kIsWeb) {
      usePathUrlStrategy();
    }

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Enable Firestore local disk persistence so previously loaded bookings,
    // services, chats, and profiles remain available offline across restarts.
    if (!kIsWeb) {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    String? savedLanguageCode = prefs.getString('language_code');
    String? savedThemeString = prefs.getString('theme_mode');

    // Default first-launch language to the device's own locale (ar / en / he), fallback to Arabic
    if (savedLanguageCode == null) {
      final deviceLang = PlatformDispatcher.instance.locale.languageCode;
      savedLanguageCode =
          const {'ar', 'en', 'he'}.contains(deviceLang) ? deviceLang : 'ar';
      await prefs.setString('language_code', savedLanguageCode);
    }

    if (savedThemeString == null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('app_constants')
            .doc('default')
            .get()
            .timeout(const Duration(seconds: 2));
        if (doc.exists) {
          final data = doc.data()!;
          final isLight = data['is_light_theme_default'] ?? true;
          savedThemeString = isLight ? 'light' : 'dark';
          await prefs.setString('theme_mode', savedThemeString);
        }
      } catch (e) {
        if (kDebugMode) debugPrint('Failed to load default constants: $e');
      }
    }

    savedThemeString ??= 'light';

    final ThemeMode initialThemeMode =
        ThemeController.parseThemeMode(savedThemeString);

    Get.put(LocaleController(savedLanguageCode), permanent: true);
    Get.put(ThemeController(initialThemeMode), permanent: true);
    Get.put(OfflineManager(), permanent: true);
    Get.put(AppConstantsController(), permanent: true);
    Get.put(GlobalAuthController(), permanent: true);
    Get.put(WelcomeDiscountController(), permanent: true);
    Get.put(NotificationsController(), permanent: true);

    // Defer notification & OS permission setup until after the first frame
    // so cold start is never blocked by permission dialogs or timezone init.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.init().catchError((Object e) {
        if (kDebugMode) debugPrint('[NotificationService] Deferred init error: $e');
      });
    });

    runApp(
      DevicePreview(
        enabled: kIsWeb && !kReleaseMode,
        builder: (context) => O2ClinicApp(initialThemeMode: initialThemeMode),
      ),
    );
  } catch (e) {
    FlutterNativeSplash.remove();
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Unable to start O2 Clinic. Please restart the app.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class O2ClinicApp extends StatelessWidget {
  final ThemeMode initialThemeMode;

  const O2ClinicApp({super.key, required this.initialThemeMode});

  @override
  Widget build(BuildContext context) {
    final localeController = Get.find<LocaleController>();
    final themeController = Get.isRegistered<ThemeController>()
        ? Get.find<ThemeController>()
        : Get.put(ThemeController(initialThemeMode), permanent: true);

    return Obx(() {
      final lang = localeController.currentLanguageCode;
      // Arabic uses IBMPlexSansArabic; English & Hebrew use Inter with native system Hebrew fallback.
      final String activeFontFamily =
          lang == 'ar' ? 'IBMPlexSansArabic' : 'Inter';
      final List<String> fallbackFonts = lang == 'ar'
          ? const ['IBMPlexSansArabic', 'Inter']
          : (lang == 'he'
              ? const ['Arial', 'Inter']
              : const ['Inter']);

      return GetMaterialApp(
        locale: localeController.locale,
        builder: (context, child) {
          final devicePreviewChild = DevicePreview.appBuilder(context, child);
          return DefaultTextStyle.merge(
            style: TextStyle(fontFamilyFallback: fallbackFonts),
            child: devicePreviewChild,
          );
        },
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        title: 'O2 Clinic',
        theme: AppTheme.light(fontFamily: activeFontFamily),
        darkTheme: AppTheme.dark(fontFamily: activeFontFamily),
        themeMode: themeController.themeMode,
        initialRoute: '/',
        getPages: AppPages.pages,
        defaultTransition: Transition.fadeIn,
        customTransition: O2FadeThroughTransition(),
        transitionDuration: AppMotion.normal,
        smartManagement: SmartManagement.onlyBuilder,
      );
    });
  }
}
