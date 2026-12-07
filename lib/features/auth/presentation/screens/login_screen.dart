import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../../../common/widgets/common_text_field.dart';
import '../../../../common/widgets/common_button.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../controllers/login_controller.dart';

class LoginScreen extends GetView<LoginController> {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    // Logic for showing Apple button
    final showApple =
        kIsWeb || Theme.of(context).platform != TargetPlatform.android;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo
                  Center(
                    child: Image.asset(
                      'assets/images/logos/O₂_Clinic_Logo_without_background.png',
                      width: 140,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Welcome Back
                  Text(
                    l10n.welcomeBack,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Sign in to continue
                  Text(
                    l10n.loginToContinueYourMedical,
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Email Field Label
                  Text(
                    l10n.emailOrPhone,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _inputField(
                    controller: controller.email,
                    hint: l10n.emailHint,
                    iconPath: 'assets/icons/mail.png',
                    isDarkMode: isDarkMode,
                  ),
                  const SizedBox(height: 18),

                  // Password Field Label
                  Text(
                    l10n.password,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Obx(
                    () => _inputField(
                      controller: controller.password,
                      hint: l10n.passwordHint,
                      iconPath: 'assets/icons/padlock.png',
                      isDarkMode: isDarkMode,
                      obscure: controller.obscurePassword.value,
                      suffix: IconButton(
                        splashRadius: 20,
                        onPressed: () => controller.obscurePassword.toggle(),
                        icon: Image.asset(
                          controller.obscurePassword.value
                              ? 'assets/icons/hidden.png'
                              : 'assets/icons/eye.png',
                          width: 22,
                          height: 22,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Log In Button
                  SizedBox(
                    height: 54,
                    child: Obx(
                      () => CommonButton(
                        onPressed: controller.isLoading.value
                            ? null
                            : controller.login,
                        text: l10n.login,
                        type: CommonButtonType.primary,
                        backgroundColor: AppColors.brandBlue,
                        foregroundColor: AppColors.white,
                        elevation: 0,
                        borderRadius: AppRadius.mdAll,
                        isLoading: controller.isLoading.value,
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
                  ),
                  /*
                  const SizedBox(height: 24),

                  // Divider
                  Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: isDarkMode
                              ? AppColors.white24
                              : AppColors.grey300,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          l10n.or,
                          style: GoogleFonts.cairo(
                            color: isDarkMode
                                ? AppColors.white54
                                : AppColors.brandBlue.withValues(alpha: 0.7),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: isDarkMode
                              ? AppColors.white24
                              : AppColors.grey300,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Google Button
                  _socialButton(
                    text: l10n.continueWithGoogle,
                    iconPath: 'assets/icons/google.png',
                    isDarkMode: isDarkMode,
                    onPressed: () {},
                  ),

                  // Apple Button (conditionally)
                  if (showApple) ...[
                    const SizedBox(height: 16),
                    _socialButton(
                      text: l10n.continueWithApple,
                      iconPath: 'assets/icons/apple-logo.png',
                      isDarkMode: isDarkMode,
                      onPressed: () {},
                    ),
                  ],
                  */

                  const SizedBox(height: 32),

                  // Sign Up
                  Row(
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
                        onTap: () {
                          Get.toNamed(AppRoutes.register);
                        },
                        child: Text(
                          l10n.signUp,
                          style: TextStyle(
                            color: AppColors.primaryAccentOf(context),
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Bottom buttons (Doctor / Guest) stacked
                  Obx(() {
                    if (!controller.isDoctorLoginAvailable.value) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _outlinedButton(
                        text: l10n.loginAsDoctor,
                        isDarkMode: isDarkMode,
                        onPressed: () {
                          Get.toNamed(AppRoutes.doctorLogin);
                        },
                      ),
                    );
                  }),
                  _outlinedButton(
                    text: l10n.continueAsGuest,
                    isDarkMode: isDarkMode,
                    onPressed: () async {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('user_role', 'guest');
                      Get.offAllNamed(AppRoutes.mainNavigation);
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    required String iconPath,
    required bool isDarkMode,
    bool obscure = false,
    Widget? suffix,
  }) {
    final iconColor = isDarkMode
        ? AppColors.white54
        : AppColors.brandBlue.withValues(alpha: 0.5);

    return CommonTextField(
      controller: controller,
      obscureText: obscure,
      hint: hint,
      prefixWidget: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Image.asset(iconPath, width: 20, height: 20, color: iconColor),
      ),
      suffixWidget: suffix,
    );
  }

  Widget _socialButton({
    required String text,
    required String iconPath,
    required bool isDarkMode,
    required VoidCallback onPressed,
  }) {
    // Determine if the icon should be colored dynamically (like apple logo in dark mode)
    // or kept original (like google logo). We'll assume google.png is full color,
    // but apple-logo.png needs to be white in dark mode.
    Color? imageColor;
    if (iconPath.contains('apple')) {
      imageColor = isDarkMode ? AppColors.white : AppColors.black;
    }

    return SizedBox(
      height: 56,
      child: CommonButton(
        onPressed: onPressed,
        text: text,
        type: CommonButtonType.outline,
        borderColor: isDarkMode ? AppColors.white38 : AppColors.brandBlue,
        borderWidth: 1.5,
        borderRadius: BorderRadius.circular(28),
        backgroundColor: isDarkMode ? AppColors.transparent : AppColors.white,
        customIconWidget: Image.asset(iconPath, width: 24, height: 24, color: imageColor),
        textStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: isDarkMode ? AppColors.white : AppColors.brandBlue,
        ),
      ),
    );
  }

  Widget _outlinedButton({
    required String text,
    required bool isDarkMode,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 52,
      child: CommonButton(
        onPressed: onPressed,
        text: text,
        type: CommonButtonType.outline,
        borderColor: isDarkMode
            ? AppColors.darkBorder
            : AppColors.brandBlue.withValues(alpha: 0.35),
        borderWidth: 1.2,
        borderRadius: AppRadius.mdAll,
        backgroundColor: isDarkMode ? AppColors.darkSurface : AppColors.pureWhite,
        textStyle: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: isDarkMode ? AppColors.darkTextPrimary : AppColors.brandBlue,
        ),
      ),
    );
  }
}
