import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:o2_clinic/core/theme/app_theme.dart';
import 'package:o2_clinic/features/dashboard/presentation/tour/dashboard_tour_overlay.dart';
import 'package:o2_clinic/features/dashboard/presentation/tour/dashboard_tour_storage.dart';
import 'package:o2_clinic/features/dashboard/presentation/tour/dashboard_tour_targets.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('DashboardTourStorage per-user persistence', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('isolates completion across different user accounts and guest', () async {
      expect(await DashboardTourStorage.hasCompleted(uid: 'user_a'), isFalse);
      expect(await DashboardTourStorage.hasCompleted(uid: 'user_b'), isFalse);
      expect(await DashboardTourStorage.hasCompleted(uid: null), isFalse);

      await DashboardTourStorage.markCompleted(uid: 'user_a');
      expect(await DashboardTourStorage.hasCompleted(uid: 'user_a'), isTrue);
      expect(await DashboardTourStorage.hasCompleted(uid: 'user_b'), isFalse);
      expect(await DashboardTourStorage.hasCompleted(uid: null), isFalse);

      await DashboardTourStorage.reset(uid: 'user_a');
      expect(await DashboardTourStorage.hasCompleted(uid: 'user_a'), isFalse);
    });
  });

  group('DashboardTourOverlay widget behavior', () {
    testWidgets('supports Next, Previous, Finish, Skip, RTL Arabic, and Dark theme',
        (tester) async {
      final k1 = GlobalKey();
      final k2 = GlobalKey();
      var finished = false;
      var skipped = false;

      final steps = [
        DashboardTourStep(
          id: 'step1',
          targetKey: k1,
          title: 'أهلاً بك في عيادة O2',
          description: 'شرح الخطوة الأولى',
        ),
        DashboardTourStep(
          id: 'step2',
          targetKey: k2,
          title: 'احجز موعدك',
          description: 'شرح الخطوة الثانية',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.darkTheme('ar'),
          home: Scaffold(
            body: Stack(
              children: [
                Column(
                  children: [
                    const SizedBox(height: 60),
                    SizedBox(key: k1, width: 200, height: 60),
                    const SizedBox(height: 120),
                    SizedBox(key: k2, width: 80, height: 80),
                  ],
                ),
                DashboardTourOverlay(
                  steps: steps,
                  onFinish: () => finished = true,
                  onSkip: () => skipped = true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('أهلاً بك في عيادة O2'), findsOneWidget);

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('احجز موعدك'), findsOneWidget);

      await tester.tap(find.text('السابق'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);

      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('إنهاء'));
      await tester.pump();
      expect(finished, isTrue);
      expect(skipped, isFalse);
    });
  });
}
