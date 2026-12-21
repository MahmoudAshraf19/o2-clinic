import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/services/consent_service.dart';
import '../controllers/login_controller.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/consent_checkbox.dart';

class LoginScreen extends GetView<LoginController> {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: AuthBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthEntry(
                      child: Center(
                        child: Image.asset(
                          'assets/images/logos/O₂_Clinic_Logo_without_background.png',
                          width: 128,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    AuthEntry(
                      delayMs: 60,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.welcomeBack,
                            style: TextStyle(
                              fontSize: 30,
                              height: 1.15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.loginToContinueYourMedical,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.45,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),

                    AuthEntry(
                      delayMs: 120,
                      child: AuthTextField(
                        controller: controller.email,
                        label: l10n.emailOrPhone,
                        hint: l10n.emailHint,
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.username],
                      ),
                    ),
                    const SizedBox(height: 18),

                    AuthEntry(
                      delayMs: 170,
                      child: Obx(
                        () => AuthTextField(
                          controller: controller.password,
                          label: l10n.password,
                          hint: l10n.passwordHint,
                          icon: Icons.lock_outline_rounded,
                          obscure: controller.obscurePassword.value,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) {
                            if (!controller.isLoading.value) controller.login();
                          },
                          suffix: AuthVisibilityToggle(
                            visible: !controller.obscurePassword.value,
                            onTap: () => controller.obscurePassword.toggle(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),

                    AuthEntry(
                      delayMs: 200,
                      child: Obx(
                        () => ConsentCheckbox(
                          value: controller.consentAccepted.value,
                          onChanged: (v) => controller.consentAccepted.value = v,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    AuthEntry(
                      delayMs: 220,
                      child: Obx(
                        () => AuthPrimaryButton(
                          label: l10n.login,
                          isLoading: controller.isLoading.value,
                          onPressed: () {
                            if (!controller.consentAccepted.value) {
                              ConsentCheckbox.showRequiredError(context);
                              return;
                            }
                            controller.login();
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    AuthEntry(
                      delayMs: 260,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${l10n.dontHaveAnAccount} ',
                            style: TextStyle(
                              color: AppColors.textSecondaryOf(context),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Get.toNamed(AppRoutes.register),
                            child: Text(
                              l10n.signUp,
                              style: TextStyle(
                                color: AppColors.primaryAccentOf(context),
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

                    AuthEntry(delayMs: 300, child: AuthDivider(label: l10n.or)),
                    const SizedBox(height: 20),

                    AuthEntry(
                      delayMs: 340,
                      child: Column(
                        children: [
                          Obx(() {
                            if (!controller.isDoctorLoginAvailable.value) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: SizedBox(
                                width: double.infinity,
                                child: AuthOutlineButton(
                                  label: l10n.loginAsDoctor,
                                  onPressed: () => Get.toNamed(AppRoutes.doctorLogin),
                                ),
                              ),
                            );
                          }),
                          SizedBox(
                            width: double.infinity,
                            child: AuthOutlineButton(
                              label: l10n.continueAsGuest,
                              onPressed: () async {
                                if (!controller.consentAccepted.value) {
                                  ConsentCheckbox.showRequiredError(context);
                                  return;
                                }
                                try {
                                  var user = FirebaseAuth.instance.currentUser;
                                  if (user == null) {
                                    final cred = await FirebaseAuth.instance.signInAnonymously();
                                    user = cred.user;
                                  }
                                  if (user != null) {
                                    await ConsentService.instance.recordConsent(
                                      uid: user.uid,
                                    );
                                  }
                                } catch (_) {}
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setString('user_role', 'guest');
                                Get.offAllNamed(AppRoutes.mainNavigation);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
