import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_text_field.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/theme/app_tokens.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../controllers/discount_controller.dart';

class DiscountInputWidget {
  static void show(BuildContext context, {String? doctorId}) {
    final discountController = Get.find<DiscountController>();
    final TextEditingController textController = TextEditingController();
    final l10n = AppLocalizations.of(context)!;
    final accent = AppColors.primaryAccentOf(context);

    // Reset errors when opening
    discountController.verificationError.value = '';

    Get.bottomSheet(
      Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surfaceOf(context),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.xl),
            ),
            border: Border(
              top: BorderSide(
                color: AppColors.borderOf(context),
                width: 1,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.enterCouponCode,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimaryOf(context),
                        ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      color: AppColors.textSecondaryOf(context),
                    ),
                    onPressed: () => Get.back(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              CommonTextField(
                controller: textController,
                hint: l10n.couponCodeHint,
              ),
              const SizedBox(height: AppSpacing.sm),
              Obx(() {
                if (discountController.verificationError.value.isNotEmpty) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      discountController.verificationError.value,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                            fontSize: 13,
                          ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              }),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: Obx(() {
                  return CommonButton(
                    onPressed: discountController.isVerifyingCode.value
                        ? null
                        : () async {
                            if (textController.text.trim().isEmpty) return;
                            await discountController.verifyDiscountCode(
                              textController.text.trim(),
                              doctorId: doctorId,
                            );
                            if (discountController.currentValidCode.value !=
                                null) {
                              Get.back();
                            }
                          },
                    text: l10n.apply,
                    type: CommonButtonType.primary,
                    backgroundColor: accent,
                    foregroundColor: AppColors.pureWhite,
                    borderRadius: AppRadius.mdAll,
                    elevation: 0,
                    isLoading: discountController.isVerifyingCode.value,
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                  );
                }),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
      backgroundColor: AppColors.transparent,
    );
  }
}
