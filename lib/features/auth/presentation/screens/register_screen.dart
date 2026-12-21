import 'dart:io' as io;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/core/widgets/o2_page_header.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../common/widgets/common_avatar.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/country_picker_sheet.dart';
import '../controllers/register_controller.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/consent_checkbox.dart';

class RegisterScreen extends GetView<RegisterController> {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isTablet = MediaQuery.sizeOf(context).width > 600;
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2PageAppBar(
        title: controller.isEditMode
            ? l10n.editYourAccount
            : l10n.createYourAccount,
        subtitle: controller.isEditMode
            ? l10n.updateProfileSafely
            : l10n.joinUsJourney,
        onBack: () => Get.back(),
        actions: controller.isEditMode
            ? [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandBlue.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n.editing,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryAccentOf(context),
                      ),
                    ),
                  ),
                ),
              ]
            : null,
      ),
      body: Stack(
        children: [
          AuthBackdrop(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isTablet ? 500 : double.infinity,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!controller.isEditMode) ...[
                          AuthEntry(child: _progress(context)),
                          const SizedBox(height: 18),
                        ] else
                          const SizedBox(height: 8),

                        Obx(() {
                          final msg = controller.successMessage.value.trim();
                          if (msg.isEmpty) return const SizedBox.shrink();
                          return AuthBanner(text: msg);
                        }),
                        Obx(() {
                          final msg = controller.errorMessage.value.trim();
                          if (msg.isEmpty) return const SizedBox.shrink();
                          return AuthBanner(text: msg, isError: true);
                        }),

                        AuthEntry(
                          delayMs: 60,
                          child: Center(child: _avatar(context, isDark)),
                        ),
                        const SizedBox(height: 28),

                        if (controller.isEditMode) ...[
                          AuthBanner(text: l10n.idUsernameAndEmailAre, isInfo: true),
                        ],

                        // ---------- Personal ----------
                        AuthSectionTitle(
                          authT(
                            context,
                            'البيانات الشخصية',
                            'Personal details',
                            'פרטים אישיים',
                          ),
                        ),
                        const SizedBox(height: 16),
                        AuthTextField(
                          controller: controller.username,
                          label: l10n.idUsername,
                          icon: Icons.badge_outlined,
                          readOnly: true,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: AuthTextField(
                                controller: controller.firstName,
                                label: authT(
                                  context,
                                  'الاسم الأول',
                                  'First Name',
                                  'שם פרטי',
                                ),
                                icon: Icons.person_outline_rounded,
                                textInputAction: TextInputAction.next,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: AuthTextField(
                                controller: controller.lastName,
                                label: authT(
                                  context,
                                  'اسم العائلة',
                                  'Last Name',
                                  'שם משפחה',
                                ),
                                icon: Icons.badge_outlined,
                                textInputAction: TextInputAction.next,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _gender(context, l10n),
                        const SizedBox(height: 28),

                        // ---------- Contact ----------
                        AuthSectionTitle(
                          authT(context, 'التواصل', 'Contact', 'יצירת קשר'),
                        ),
                        const SizedBox(height: 16),
                        Obx(
                          () => AuthTextField(
                            controller: controller.email,
                            label: l10n.email,
                            icon: Icons.mail_outline_rounded,
                            readOnly: controller.isEditMode,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            errorText: controller.emailError.value.isEmpty
                                ? null
                                : controller.emailError.value,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _phone(context, l10n),
                        const SizedBox(height: 28),

                        // ---------- Security ----------
                        if (!controller.isEditMode && !controller.isSocial) ...[
                          AuthSectionTitle(
                            authT(context, 'الأمان', 'Security', 'אבטחה'),
                          ),
                          const SizedBox(height: 16),
                          Obx(
                            () => AuthTextField(
                              controller: controller.password,
                              label: l10n.password,
                              icon: Icons.lock_outline_rounded,
                              obscure: !controller.showPassword.value,
                              textInputAction: TextInputAction.next,
                              suffix: AuthVisibilityToggle(
                                visible: controller.showPassword.value,
                                onTap: () => controller.showPassword.toggle(),
                              ),
                            ),
                          ),
                          AuthPasswordStrength(controller: controller.password),
                          const SizedBox(height: 16),
                          _confirmPassword(context, l10n),
                          const SizedBox(height: 28),
                        ],

                        // ---------- About ----------
                        AuthSectionTitle(
                          authT(context, 'نبذة', 'About', 'אודות'),
                        ),
                        const SizedBox(height: 16),
                        AuthTextField(
                          controller: controller.bio,
                          label: l10n.bio,
                          maxLines: 3,
                          textInputAction: TextInputAction.newline,
                          keyboardType: TextInputType.multiline,
                        ),
                        const SizedBox(height: 20),

                        if (!controller.isEditMode) ...[
                          Obx(
                            () => ConsentCheckbox(
                              value: controller.consentAccepted.value,
                              onChanged: (v) =>
                                  controller.consentAccepted.value = v,
                            ),
                          ),
                          const SizedBox(height: 20),
                        ] else
                          const SizedBox(height: 12),

                        Obx(
                          () => AuthPrimaryButton(
                            label: controller.isEditMode
                                ? l10n.saveChanges
                                : l10n.createAccountBtn,
                            showArrow: !controller.isEditMode,
                            isLoading: controller.isLoading.value,
                            onPressed: () {
                              if (!controller.isEditMode &&
                                  !controller.consentAccepted.value) {
                                ConsentCheckbox.showRequiredError(context);
                                return;
                              }
                              controller.submitForm();
                            },
                          ),
                        ),

                        if (!controller.isEditMode) ...[
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${authT(context, 'لديك حساب بالفعل؟', 'Already have an account?', 'כבר יש לכם חשבון?')} ',
                                style: TextStyle(
                                  color: AppColors.textSecondaryOf(context),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => Get.back(),
                                child: Text(
                                  l10n.login,
                                  style: TextStyle(
                                    color: AppColors.primaryAccentOf(context),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Loading overlay
          Obx(() {
            if (!controller.isLoading.value) return const SizedBox.shrink();
            return Positioned.fill(
              child: AbsorbPointer(
                child: Container(
                  color: AppColors.black.withValues(alpha: 0.35),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const CommonLoadingIndicator(
                        color: AppColors.brandBlue,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ===========================================================================
  // Completion progress
  // ===========================================================================

  Widget _progress(BuildContext context) {
    final needPassword = !controller.isSocial;
    final fields = <TextEditingController>[
      controller.firstName,
      controller.lastName,
      controller.email,
      controller.phone,
      if (needPassword) controller.password,
      if (needPassword) controller.confirmPassword,
    ];

    return AnimatedBuilder(
      animation: Listenable.merge(fields),
      builder: (context, _) {
        final done = fields.where((f) => f.text.trim().isNotEmpty).length;
        final fraction = done / fields.length;
        return Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fraction),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  builder: (context, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 6,
                    backgroundColor: AppColors.borderOf(context),
                    valueColor: const AlwaysStoppedAnimation(AppColors.brandBlue),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '$done/${fields.length}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryAccentOf(context),
              ),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // Avatar
  // ===========================================================================

  Widget _avatar(BuildContext context, bool isDark) {
    return Obx(() {
      final value = controller.imagePath.value.trim();

      return GestureDetector(
        onTap: controller.pickImage,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.brandBlue.withValues(alpha: 0.25),
                  width: 2,
                ),
              ),
              child: CommonAvatar(
                size: 104,
                backgroundColor:
                    isDark ? AppColors.colorFF1A2625 : AppColors.white,
                fallbackWidget: _avatarContent(value, isDark),
              ),
            ),
            PositionedDirectional(
              bottom: 2,
              end: 2,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.brandBlue,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    width: 3,
                  ),
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  size: 15,
                  color: AppColors.white,
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _avatarContent(String value, bool isDark) {
    if (value.isEmpty) return _avatarFallback(isDark);

    if (!kIsWeb &&
        (value.startsWith('/') || RegExp(r'^[a-zA-Z]:\\').hasMatch(value))) {
      return Image.file(
        io.File(value),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _avatarFallback(isDark),
      );
    }

    if (value.startsWith('http') || value.startsWith('blob:')) {
      return CachedImageWidget(
        imageUrl: value,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _avatarFallback(isDark),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const Center(
            child: CommonLoadingIndicator(
              strokeWidth: 2,
              color: AppColors.brandBlue,
            ),
          );
        },
      );
    }

    return _avatarFallback(isDark);
  }

  Widget _avatarFallback(bool isDark) {
    return Container(
      color: isDark ? AppColors.colorFF1A2625 : AppColors.grey100,
      alignment: Alignment.center,
      child: Icon(
        Icons.person_rounded,
        size: 46,
        color: isDark ? AppColors.white24 : AppColors.grey400,
      ),
    );
  }

  // ===========================================================================
  // Fields
  // ===========================================================================

  Widget _gender(BuildContext context, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            l10n.gender,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
        ),
        Obx(
          () => AuthSegmented<String>(
            selected: controller.gender.value,
            onChanged: (v) => controller.gender.value = v,
            options: [
              (value: 'Male', label: l10n.male),
              (value: 'Female', label: l10n.female),
            ],
          ),
        ),
      ],
    );
  }

  Widget _phone(BuildContext context, AppLocalizations l10n) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            l10n.phone,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Obx(
              () => GestureDetector(
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: AppColors.transparent,
                    builder: (_) => CountryPickerSheet(
                      onSelect: (country) {
                        controller.selectedCountry.value = country;
                        controller.countryCode.value = country.dialCode;
                      },
                    ),
                  );
                },
                child: Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.white.withValues(alpha: 0.06)
                        : AppColors.colorFFF8FAFA,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderOf(context)),
                  ),
                  child: Row(
                    children: [
                      Text(
                        controller.selectedCountry.value.flag,
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(width: 8),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          controller.selectedCountry.value.dialCode,
                          style: TextStyle(
                            color: AppColors.textPrimaryOf(context),
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AuthTextField(
                controller: controller.phone,
                hint: l10n.phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _confirmPassword(BuildContext context, AppLocalizations l10n) {
    return Obx(() {
      final match = controller.passwordMatch.value;
      final started = controller.hasStartedTypingConfirm.value;
      final showMessage = started &&
          controller.password.text.isNotEmpty &&
          controller.confirmPassword.text.isNotEmpty;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthTextField(
            controller: controller.confirmPassword,
            label: l10n.confirmPassword,
            icon: Icons.lock_outline_rounded,
            obscure: !controller.showConfirm.value,
            textInputAction: TextInputAction.next,
            suffix: AuthVisibilityToggle(
              visible: controller.showConfirm.value,
              onTap: () => controller.showConfirm.toggle(),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: showMessage
                ? Padding(
                    padding: const EdgeInsetsDirectional.only(top: 8, start: 4),
                    child: Row(
                      children: [
                        Icon(
                          match
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          size: 16,
                          color: match ? AppColors.green : AppColors.red,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          match ? l10n.passwordsMatch : l10n.passwordsNotMatch,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: match ? AppColors.green : AppColors.red,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      );
    });
  }
}
