import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../common/widgets/common_button.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../controllers/onboarding_controller.dart';

class OnboardingData {
  final String titlePart1;
  final String? titlePart2;
  final String description;
  final String imagePath;

  const OnboardingData({
    required this.titlePart1,
    this.titlePart2,
    required this.description,
    required this.imagePath,
  });
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  List<OnboardingData> _getPages(
    BuildContext context,
    OnboardingController controller,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final List<OnboardingData> activePages = [];

    if (controller.isOnboarding1Active.value) {
      activePages.add(
        OnboardingData(
          titlePart1: l10n.onboarding1Title,
          titlePart2: null,
          description: l10n.onboarding1Desc,
          imagePath: 'assets/images/onboarding/onboarding1.png',
        ),
      );
    }

    if (controller.isOnboarding2Active.value) {
      activePages.add(
        OnboardingData(
          titlePart1: l10n.onboarding2TitlePart1,
          titlePart2: l10n.onboarding2TitlePart2,
          description: l10n.onboarding2Desc,
          imagePath: 'assets/images/onboarding/onboarding2.png',
        ),
      );
    }

    if (controller.isOnboarding3Active.value) {
      activePages.add(
        OnboardingData(
          titlePart1: l10n.onboarding3TitlePart1,
          titlePart2: l10n.onboarding3TitlePart2,
          description: l10n.onboarding3Desc,
          imagePath: 'assets/images/onboarding/onboarding3.png',
        ),
      );
    }

    // Fallback: If no slide is enabled, default to Slide 3
    if (activePages.isEmpty) {
      activePages.add(
        OnboardingData(
          titlePart1: l10n.onboarding3TitlePart1,
          titlePart2: l10n.onboarding3TitlePart2,
          description: l10n.onboarding3Desc,
          imagePath: 'assets/images/onboarding/onboarding3.png',
        ),
      );
    }

    return activePages;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _skip(OnboardingController controller) {
    controller.finishOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = Get.find<OnboardingController>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Obx(() {
          final pages = _getPages(context, controller);

          if (_currentIndex >= pages.length) {
            _currentIndex = pages.length - 1;
          }
          if (_currentIndex < 0) {
            _currentIndex = 0;
          }

          final isSingleSlide = pages.length <= 1;
          final isLastPage = _currentIndex >= pages.length - 1;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar (Only show Skip if multiple slides and not on the last page)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                child: SizedBox(
                  height: 40,
                  child: (!isSingleSlide && !isLastPage)
                      ? Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: CommonButton(
                            onPressed: () => _skip(controller),
                            text: l10n.skip,
                            type: CommonButtonType.text,
                            foregroundColor: AppColors.textSecondaryOf(context),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      : null,
                ),
              ),

              // Dynamic Sliding Area (Image + Text)
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: pages.length,
                  physics: isSingleSlide
                      ? const NeverScrollableScrollPhysics()
                      : const BouncingScrollPhysics(),
                  onPageChanged: (index) {
                    setState(() {
                      _currentIndex = index;
                    });
                  },
                  itemBuilder: (context, index) {
                    final data = pages[index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Image
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Center(
                              child: Image.asset(
                                data.imagePath,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                        // Text content
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 24),
                              RichText(
                                textAlign: TextAlign.start,
                                text: TextSpan(
                                  style: TextStyle(
                                    fontFamily: Theme.of(context)
                                        .textTheme
                                        .headlineLarge
                                        ?.fontFamily,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                    letterSpacing: -0.3,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: data.titlePart1,
                                      style: TextStyle(
                                        color: AppColors.textPrimaryOf(context),
                                      ),
                                    ),
                                    if (data.titlePart2 != null)
                                      TextSpan(
                                        text: data.titlePart2,
                                        style: TextStyle(
                                          color: AppColors.primaryAccentOf(context),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                data.description,
                                textAlign: TextAlign.start,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondaryOf(context),
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 32),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // Fixed Bottom Area (Dots + Button)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                child: Column(
                  children: [
                    // Dots (Only if multiple slides exist)
                    if (!isSingleSlide) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(pages.length, (index) {
                          final isActive = index == _currentIndex;
                          return AnimatedContainer(
                            duration: AppDurations.normal,
                            curve: AppDurations.defaultCurve,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: isActive ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? AppColors.primaryAccentOf(context)
                                  : AppColors.borderOf(context),
                              borderRadius: AppRadius.pillAll,
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 28),
                    ],

                    // Next / Get Started Button
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: CommonButton(
                        onPressed: () {
                          if (_currentIndex < pages.length - 1) {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeInOut,
                            );
                          } else {
                            controller.finishOnboarding();
                          }
                        },
                        text: isLastPage
                            ? l10n.getStarted
                            : l10n.next,
                        type: CommonButtonType.primary,
                        backgroundColor: AppColors.brandBlue,
                        foregroundColor: AppColors.white,
                        borderRadius: AppRadius.mdAll,
                        elevation: 0,
                        icon: Directionality.of(context) == TextDirection.rtl
                            ? Icons.arrow_back_rounded
                            : Icons.arrow_forward_rounded,
                        iconColor: AppColors.white,
                        iconPosition: IconPosition.end,
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}
