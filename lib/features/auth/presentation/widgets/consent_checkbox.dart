import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../profile/presentation/screens/html_content_screen.dart';
import '../../data/services/consent_service.dart';

/// Mandatory unchecked-by-default checkbox requiring explicit acceptance of
/// Privacy Policy and Terms & Conditions before Login / Register / Social / Guest.
class ConsentCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const ConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static void openPrivacyPolicy(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Get.to(
      () => HtmlContentScreen(
        title: l10n?.privacyPolicy ?? 'Privacy Policy',
        collection: 'app_constants',
        docId: 'privacyPolicy',
        fieldName: 'privacyPolicy',
      ),
    );
  }

  static void openTerms(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Get.to(
      () => HtmlContentScreen(
        title: l10n?.termsAndConditions ?? 'Terms & Conditions',
        collection: 'app_constants',
        docId: 'termsAndConditions',
        fieldName: 'termsAndConditions',
      ),
    );
  }

  static String requiredErrorMessage(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar') {
      return 'يجب الموافقة على سياسة الخصوصية والشروط والأحكام للمتابعة.';
    }
    if (lang == 'he') {
      return 'עליך להסכים למדיניות הפרטיות ולתנאי השימוש כדי להמשיך.';
    }
    return 'Please agree to the Privacy Policy and Terms & Conditions to continue.';
  }

  static void showRequiredError(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    CommonSnackbar.showError(
      title: lang == 'ar' ? 'تنبيه' : (lang == 'he' ? 'הודעה' : 'Required'),
      message: requiredErrorMessage(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final accent = AppColors.primaryAccentOf(context);
    final textColor = AppColors.textSecondaryOf(context);

    final String prefix;
    final String privacyLabel;
    final String connector;
    final String termsLabel;

    if (lang == 'ar') {
      prefix = 'أوافق على ';
      privacyLabel = 'سياسة الخصوصية';
      connector = ' و';
      termsLabel = 'الشروط والأحكام';
    } else if (lang == 'he') {
      prefix = 'קראתי ואני מסכים/ה ל';
      privacyLabel = 'מדיניות הפרטיות';
      connector = ' ול';
      termsLabel = 'תנאי השימוש';
    } else {
      prefix = 'I have read and agree to the ';
      privacyLabel = 'Privacy Policy';
      connector = ' and ';
      termsLabel = 'Terms & Conditions';
    }

    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: value,
                onChanged: (v) => onChanged(v ?? false),
                activeColor: accent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                side: BorderSide(
                  color: AppColors.borderOf(context),
                  width: 1.5,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: textColor,
                    fontWeight: FontWeight.w500,
                  ),
                  children: [
                    TextSpan(text: prefix),
                    TextSpan(
                      text: privacyLabel,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => openPrivacyPolicy(context),
                    ),
                    TextSpan(text: connector),
                    TextSpan(
                      text: termsLabel,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => openTerms(context),
                    ),
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blocking Consent Gate shown to existing accounts that have not yet accepted
/// the current Privacy Policy & Terms & Conditions versions.
class ConsentGateDialog {
  static Future<bool> ensureAccepted(BuildContext context, User user) async {
    final already = await ConsentService.instance.hasAcceptedCurrentConsent(
      user.uid,
    );
    if (already) return true;
    if (!context.mounted) return false;

    bool accepted = false;
    bool saving = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final lang = Localizations.localeOf(ctx).languageCode;
        return PopScope(
          canPop: false,
          child: StatefulBuilder(
            builder: (ctx, setState) {
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                title: Text(
                  lang == 'ar'
                      ? 'تحديث سياسة الخصوصية والشروط'
                      : (lang == 'he'
                            ? 'עדכון מדיניות הפרטיות והתנאים'
                            : 'Privacy Policy & Terms Update'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lang == 'ar'
                          ? 'للمتابعة في استخدام التطبيق، يرجى مراجعة والموافقة على سياسة الخصوصية والشروط والأحكام.'
                          : (lang == 'he'
                                ? 'כדי להמשיך להשתמש באפליקציה, אנא עיין ואשר את מדיניות הפרטיות ותנאי השימוש.'
                                : 'To continue using O2 Clinic, please review and accept our Privacy Policy and Terms & Conditions.'),
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        color: AppColors.textSecondaryOf(ctx),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ConsentCheckbox(
                      value: accepted,
                      onChanged: (v) => setState(() => accepted = v),
                    ),
                  ],
                ),
                actions: [
                  SizedBox(
                    width: double.infinity,
                    child: CommonButton(
                      text: lang == 'ar'
                          ? 'موافق ومتابعة'
                          : (lang == 'he' ? 'אישור והמשך' : 'Agree & Continue'),
                      isLoading: saving,
                      type: CommonButtonType.primary,
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      onPressed: () async {
                        if (!accepted) {
                          ConsentCheckbox.showRequiredError(ctx);
                          return;
                        }
                        setState(() => saving = true);
                        await ConsentService.instance.recordConsent(
                          uid: user.uid,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );

    return result == true;
  }
}
