import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../common/widgets/common_button.dart';
import 'package:o2_clinic/core/localization/locale_controller.dart';
import 'package:o2_clinic/core/models/language_model.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/features/profile/presentation/controllers/change_language_controller.dart';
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
  late final ChangeLanguageController? _languageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _languageController = Get.isRegistered<LocaleController>()
        ? ChangeLanguageController(
            localeController: Get.find<LocaleController>(),
          )
        : null;
    _languageController?.addListener(_ensureActiveLanguageSelected);
  }

  void _ensureActiveLanguageSelected() {
    final lc = _languageController;
    if (lc == null || lc.isLoading || lc.languageList.isEmpty) return;
    final currentSlug = lc.localeController.currentLanguageCode;
    final isCurrentEnabled = lc.languageList.any((l) => l.slug == currentSlug);
    if (!isCurrentEnabled) {
      final deviceLang =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      final preferred = lc.languageList.firstWhere(
        (l) => l.slug == deviceLang,
        orElse: () => lc.languageList.first,
      );
      lc.selectLanguage(preferred);
    }
  }

  @override
  void dispose() {
    _languageController?.removeListener(_ensureActiveLanguageSelected);
    _languageController?.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _openLanguageSheet(BuildContext context, ChangeLanguageController lc) {
    final accent = AppColors.primaryAccentOf(context);
    final l10n = AppLocalizations.of(context)!;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderOf(sheetCtx),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  l10n.language,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimaryOf(sheetCtx),
                  ),
                ),
                const SizedBox(height: 14),
                for (final lang in lc.languageList) ...[
                  _OnboardingLanguageOption(
                    language: lang,
                    selected:
                        lc.localeController.currentLanguageCode == lang.slug,
                    accent: accent,
                    onTap: () {
                      lc.selectLanguage(lang);
                      Navigator.pop(sheetCtx);
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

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

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top bar: Firestore-enabled Language Selector + Skip button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                child: SizedBox(
                  height: 40,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (_languageController != null)
                        ListenableBuilder(
                          listenable: _languageController,
                          builder: (context, _) {
                            final lc = _languageController;
                            if (lc.isLoading || lc.languageList.length <= 1) {
                              return const SizedBox.shrink();
                            }
                            final currentCode =
                                Localizations.localeOf(context).languageCode;
                            final activeLang = lc.languageList.firstWhere(
                              (l) => l.slug == currentCode,
                              orElse: () => lc.languageList.first,
                            );
                            final accent = AppColors.primaryAccentOf(context);
                            return Material(
                              color: AppColors.surfaceOf(context),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                                side: BorderSide(
                                  color: AppColors.borderOf(context),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _openLanguageSheet(context, lc),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 7,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (activeLang.image.isNotEmpty)
                                        ClipOval(
                                          child: CachedImageWidget(
                                            imageUrl: activeLang.image,
                                            width: 18,
                                            height: 18,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) => Icon(
                                              Icons.language_rounded,
                                              size: 16,
                                              color: accent,
                                            ),
                                          ),
                                        )
                                      else
                                        Icon(
                                          Icons.language_rounded,
                                          size: 16,
                                          color: accent,
                                        ),
                                      const SizedBox(width: 7),
                                      Text(
                                        activeLang.title.isNotEmpty
                                            ? activeLang.title
                                            : activeLang.slug.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              AppColors.textPrimaryOf(context),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 17,
                                        color:
                                            AppColors.textSecondaryOf(context),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                      else
                        const SizedBox.shrink(),
                      if (!isSingleSlide && !isLastPage)
                        CommonButton(
                          onPressed: () => _skip(controller),
                          text: l10n.skip,
                          type: CommonButtonType.text,
                          foregroundColor: AppColors.textSecondaryOf(context),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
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
                        customIconWidget: Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.arrow_back_rounded
                              : Icons.arrow_forward_rounded,
                          textDirection: TextDirection.ltr,
                          size: 18,
                          color: AppColors.white,
                        ),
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
          ),
        ),
      );
    }),
      ),
    );
  }
}

class _OnboardingLanguageOption extends StatelessWidget {
  const _OnboardingLanguageOption({
    required this.language,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final LanguageModel language;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.10)
          : AppColors.surfaceOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? accent : AppColors.borderOf(context),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              if (language.image.isNotEmpty)
                ClipOval(
                  child: CachedImageWidget(
                    imageUrl: language.image,
                    width: 26,
                    height: 26,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Icon(
                      Icons.language_rounded,
                      size: 22,
                      color: selected ? accent : AppColors.textSecondaryOf(context),
                    ),
                  ),
                )
              else
                Icon(
                  Icons.language_rounded,
                  size: 22,
                  color: selected ? accent : AppColors.textSecondaryOf(context),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  language.title.isNotEmpty
                      ? language.title
                      : language.slug.toUpperCase(),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, color: accent, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
