import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/theme/app_colors.dart';
import '../controllers/welcome_discount_controller.dart';

class WelcomeDiscountToggleCard extends StatelessWidget {
  const WelcomeDiscountToggleCard({
    super.key,
    required this.serviceType,
    required this.bookingPrice,
    required this.isApplied,
    required this.onToggle,
  });

  final String serviceType;
  final num bookingPrice;
  final bool isApplied;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<WelcomeDiscountController>()) {
      return const SizedBox.shrink();
    }
    final ctrl = Get.find<WelcomeDiscountController>();

    return Obx(() {
      if (!ctrl.isEligibleForBooking(serviceType, bookingPrice)) {
        return const SizedBox.shrink();
      }
      final discountAmt = ctrl.previewDiscountAmount(serviceType, bookingPrice);
      if (discountAmt <= 0) return const SizedBox.shrink();

      final lang = Localizations.localeOf(context).languageCode;
      final accent = AppColors.primaryAccentOf(context);
      final title = ctrl.localizedTitle(context);
      final subtitle = lang == 'ar'
          ? 'خصم متاح: ${discountAmt.toStringAsFixed(0)} ₪ (رصيدك: ${ctrl.remainingBalance.toStringAsFixed(0)} ₪)'
          : lang == 'he'
              ? 'הנחה זמינה: ${discountAmt.toStringAsFixed(0)} ₪'
              : 'Available discount: ${discountAmt.toStringAsFixed(0)} ₪ (Balance: ${ctrl.remainingBalance.toStringAsFixed(0)} ₪)';

      return InkWell(
        onTap: () => onToggle(!isApplied),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isApplied
                ? accent.withValues(alpha: 0.10)
                : AppColors.surfaceOf(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isApplied ? accent : AppColors.borderOf(context),
              width: isApplied ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(Icons.card_giftcard_rounded, color: accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: isApplied,
                activeTrackColor: accent,
                onChanged: onToggle,
              ),
            ],
          ),
        ),
      );
    });
  }
}
