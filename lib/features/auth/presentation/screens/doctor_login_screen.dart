import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../controllers/doctor_login_controller.dart';
import '../widgets/auth_widgets.dart';

class DoctorLoginScreen extends GetView<DoctorLoginController> {
  const DoctorLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(children: [O2BackButton(onTap: () => Get.back())]),
      ),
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
                          width: 112,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    AuthEntry(
                      delayMs: 60,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.brandBlue.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              authT(
                                context,
                                'بوابة الأطباء',
                                'Doctors portal',
                                'פורטל רופאים',
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryAccentOf(context),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            l10n.doctorLogin,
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
                            l10n.welcomeBackDoctor,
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
                        label: l10n.email,
                        hint: l10n.email,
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
                    const SizedBox(height: 28),

                    AuthEntry(
                      delayMs: 220,
                      child: Obx(
                        () => AuthPrimaryButton(
                          label: l10n.login,
                          isLoading: controller.isLoading.value,
                          onPressed: controller.login,
                        ),
                      ),
                    ),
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
