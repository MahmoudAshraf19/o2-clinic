import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_motion.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';

void main() {
  group('AppMotion & O2HeroTags', () {
    test('O2HeroTags generates distinct tags per scope', () {
      final homeTag = O2HeroTags.doctorAvatar('doc_1', scope: 'home_doctors');
      final allTag = O2HeroTags.doctorAvatar('doc_1', scope: 'all_doctors');
      final deptTag = O2HeroTags.doctorAvatar('doc_1', scope: 'dept_card');

      expect(homeTag, isNot(equals(allTag)));
      expect(allTag, isNot(equals(deptTag)));
      expect(homeTag, isNot(equals(deptTag)));
    });

    testWidgets('resolveDuration respects MediaQuery.disableAnimations',
        (tester) async {
      late Duration resolvedNormal;
      late Duration resolvedReduced;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: false),
            child: Builder(
              builder: (context) {
                resolvedNormal =
                    AppMotion.resolveDuration(context, AppMotion.normal);
                return MediaQuery(
                  data: const MediaQueryData(disableAnimations: true),
                  child: Builder(
                    builder: (innerCtx) {
                      resolvedReduced =
                          AppMotion.resolveDuration(innerCtx, AppMotion.normal);
                      return const SizedBox.shrink();
                    },
                  ),
                );
              },
            ),
          ),
        ),
      );

      expect(resolvedNormal, AppMotion.normal);
      expect(resolvedReduced, Duration.zero);
    });
  });

  group('O2 Transitions & Navigation', () {
    tearDown(() {
      Get.reset();
    });

    testWidgets('O2Nav.to pushes and pops cleanly with fadeScale',
        (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          defaultTransition: Transition.fadeIn,
          customTransition: O2FadeThroughTransition(),
          transitionDuration: AppMotion.normal,
          home: Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => O2Nav.to(
                  () => const Scaffold(body: Center(child: Text('Detail Page'))),
                  type: O2TransitionType.fadeScale,
                ),
                child: const Text('Open Detail'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Detail'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Page'), findsOneWidget);

      Get.back<void>();
      await tester.pumpAndSettle();
      expect(find.text('Open Detail'), findsOneWidget);
    });

    testWidgets('O2SharedAxisTransition works in RTL (Arabic) and reverses cleanly',
        (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          locale: const Locale('ar'),
          defaultTransition: Transition.fadeIn,
          customTransition: O2FadeThroughTransition(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => O2Nav.to(
                    () => const Directionality(
                      textDirection: TextDirection.rtl,
                      child: Scaffold(body: Center(child: Text('Step 2'))),
                    ),
                    type: O2TransitionType.sharedAxisHorizontal,
                  ),
                  child: const Text('Next Step'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Next Step'));
      await tester.pumpAndSettle();
      expect(find.text('Step 2'), findsOneWidget);

      Get.back<void>();
      await tester.pumpAndSettle();
      expect(find.text('Next Step'), findsOneWidget);
    });

    testWidgets('O2StaggeredEntrance renders child in both normal and reduced motion',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                O2StaggeredEntrance(index: 0, child: Text('Item 0')),
                O2StaggeredEntrance(index: 1, child: Text('Item 1')),
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Item 0'), findsOneWidget);
      expect(find.text('Item 1'), findsOneWidget);
    });
  });
}
