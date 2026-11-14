import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/routes/app_routes.dart';
import '../../data/models/onboarding_slide_model.dart';
import '../../data/services/onboarding_service.dart';

class OnboardingController extends GetxController {
  OnboardingController({required this.service});

  final OnboardingService service;

  final PageController pageController = PageController();
  final RxList<OnboardingSlideModel> slides = <OnboardingSlideModel>[].obs;
  final RxInt currentIndex = 0.obs;
  final RxBool isLoading = true.obs;

  StreamSubscription? _onboardingSettingsSub;
  final RxBool isOnboarding1Active = false.obs;
  final RxBool isOnboarding2Active = false.obs;
  final RxBool isOnboarding3Active = true.obs;
  final RxBool isConfigLoaded = false.obs;

  @override
  void onInit() {
    super.onInit();
    _listenToOnboardingSettings();
    _loadStaticSlides();
  }

  void _listenToOnboardingSettings() {
    try {
      _onboardingSettingsSub = FirebaseFirestore.instance
          .collection('main_buttons_settings')
          .doc('onboarding')
          .snapshots()
          .listen(
        (snapshot) {
          if (snapshot.exists && snapshot.data() != null) {
            final data = snapshot.data()!;
            isOnboarding1Active.value = data['onboarding1'] == true;
            isOnboarding2Active.value = data['onboarding2'] == true;
            isOnboarding3Active.value = data['onboarding3'] == true;
          }
          isConfigLoaded.value = true;
        },
        onError: (e) {
          isConfigLoaded.value = true;
        },
      );
    } catch (_) {
      isConfigLoaded.value = true;
    }
  }

  void _loadStaticSlides() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.context != null) {
        final l10n = AppLocalizations.of(Get.context!)!;
        slides.assignAll([
          OnboardingSlideModel(
            id: '1',
            title: l10n.onboarding1Title,
            description: l10n.onboarding1Desc,
            imageUrl: 'assets/images/onboarding/onboarding1.png',
            order: 1,
            isActive: isOnboarding1Active.value,
          ),
          OnboardingSlideModel(
            id: '2',
            title: 'Second Screen',
            description: 'This is the second screen.',
            imageUrl: 'assets/images/onboarding/onboarding2.png',
            order: 2,
            isActive: isOnboarding2Active.value,
          ),
          OnboardingSlideModel(
            id: '3',
            title: 'Third Screen',
            description: 'This is the third screen.',
            imageUrl: 'assets/images/onboarding/onboarding3.png',
            order: 3,
            isActive: isOnboarding3Active.value,
          ),
        ]);
        isLoading.value = false;
      }
    });
  }

  bool get isLastPage =>
      slides.isNotEmpty && currentIndex.value == slides.length - 1;

  void onPageChanged(int index) {
    currentIndex.value = index;
  }

  void nextPage() {
    if (slides.isEmpty) return;

    if (isLastPage) {
      finishOnboarding();
      return;
    }

    pageController.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  void skip() {
    finishOnboarding();
  }

  void finishOnboarding() {
    Get.offAllNamed(AppRoutes.login);
  }

  @override
  void onClose() {
    _onboardingSettingsSub?.cancel();
    pageController.dispose();
    super.onClose();
  }
}
