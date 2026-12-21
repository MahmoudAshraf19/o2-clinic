import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:o2_clinic/core/auth/auth_access_service.dart';
import 'package:o2_clinic/core/auth/auth_gate_sheet.dart';
import 'package:o2_clinic/core/theme/app_theme.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

void main() {
  group('AuthAccessService Read-Only Guest Mode', () {
    test('treats unauthenticated state as Read-Only Guest', () {
      final svc = AuthAccessService.instance;
      expect(svc.isGuest, isTrue);
      expect(svc.isAuthenticated, isFalse);
      expect(svc.canReadPublicContent, isTrue);
      expect(svc.canPerformAuthenticatedAction, isFalse);
      expect(
        () => svc.requireRegisteredUidForAction('create_booking'),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('AuthGateSheet UI & Localization', () {
    testWidgets('displays localized Arabic RTL gate and dismisses on Not Now',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.darkTheme('ar'),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => AuthGateSheet.show(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('سجّل دخولك الأول'), findsOneWidget);
      expect(find.text('تسجيل الدخول'), findsOneWidget);
      expect(find.text('إنشاء حساب'), findsOneWidget);
      expect(find.text('مش دلوقتي'), findsOneWidget);

      await tester.tap(find.text('مش دلوقتي'));
      await tester.pumpAndSettle();
      expect(find.text('سجّل دخولك الأول'), findsNothing);
    });

    testWidgets('displays English LTR gate in Light Theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.lightTheme('en'),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => AuthGateSheet.show(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Login Required'), findsOneWidget);
      expect(find.text('Log In'), findsOneWidget);
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Not Now'), findsOneWidget);
    });
  });
}
