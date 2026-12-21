import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';
import 'package:o2_clinic/common/controllers/app_constants_controller.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';
import 'package:o2_clinic/core/widgets/cached_image_widget.dart';
import 'package:o2_clinic/features/chat_support/data/models/chat_support_model.dart';
import 'package:o2_clinic/features/chat_support/presentation/screens/chat_room_screen.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';
import '../../data/models/medical_device_model.dart';

/// Helpers محسوبة للسعر والخصم (تُستخدم في الشاشة والشيت).
extension MedicalDeviceX on MedicalDeviceModel {
  bool get hasDiscount =>
      atDiscount && discountedPrice.isNotEmpty && discountedPrice != price;

  double? get _p => double.tryParse(price.replaceAll(',', '').trim());
  double? get _d => double.tryParse(discountedPrice.replaceAll(',', '').trim());

  int? get discountPercent {
    final p = _p, d = _d;
    if (!hasDiscount || p == null || d == null || p <= 0 || d >= p) return null;
    return (((p - d) / p) * 100).round();
  }

  String? get savingsText {
    final p = _p, d = _d;
    if (!hasDiscount || p == null || d == null || d >= p) return null;
    final v = p - d;
    return v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);
  }
}

class MedicalDeviceDetailSheet extends StatefulWidget {
  final MedicalDeviceModel device;

  const MedicalDeviceDetailSheet({super.key, required this.device});

  static Future<void> show(BuildContext context, MedicalDeviceModel device) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (_) => MedicalDeviceDetailSheet(device: device),
    );
  }

  @override
  State<MedicalDeviceDetailSheet> createState() =>
      _MedicalDeviceDetailSheetState();
}

class _MedicalDeviceDetailSheetState extends State<MedicalDeviceDetailSheet> {
  bool _isExpanded = false;

  String get _lang => Get.locale?.languageCode ?? 'ar';
  String _t(String ar, String en, String he) =>
      _lang == 'ar' ? ar : (_lang == 'he' ? he : en);

  void _inquire(String currency) {
    final device = widget.device;
    final isAr = _lang == 'ar';
    final isHe = _lang == 'he';
    final defaultMsg = isAr
        ? 'اهلين\nممكن انا اسال عن الجهاز "${device.name}"'
        : isHe
        ? 'שלום,\nאפשר בבקשה לשאול על המכשיר "${device.name}"?'
        : 'Hello,\nMay I please inquire about the device "${device.name}"?';

    Navigator.of(context).pop();
    O2Nav.to(
      () => ChatRoomScreen(
        initialText: defaultMsg,
        initialReply: ChatReplyInfo(
          title: device.name,
          description: device.hasDiscount
              ? '${device.discountedPrice} $currency'
              : '${device.price} $currency',
          imageUrl: device.imageUrl,
        ),
      ),
      type: O2TransitionType.sharedAxisVertical,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context)!;
    final device = widget.device;
    final currency = Get.isRegistered<AppConstantsController>()
        ? Get.find<AppConstantsController>().currencySymbol.value
        : 'EGP';

    final description = device.getLocalizedDescription(_lang).trim();
    final hasDiscount = device.hasDiscount;
    final pct = device.discountPercent;
    final savings = device.savingsText;

    final surface = isDark ? AppColors.colorFF1A2625 : AppColors.white;
    final panel = isDark ? AppColors.colorFF2A3A39 : AppColors.colorFFF8FAFA;
    final textMain = isDark ? AppColors.white : AppColors.colorFF081F1D;
    final textSub = isDark ? AppColors.white70 : AppColors.colorFF334155;
    final line = isDark ? AppColors.white12 : AppColors.colorFFF2F7F6;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 25,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle + close
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 12, 0),
                  child: SizedBox(
                    height: 48,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 44,
                          height: 5,
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.white24 : AppColors.grey300,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            tooltip: l10n.close,
                            icon: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.white12
                                    : AppColors.colorFFF3F8F7,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 20,
                                color: textMain,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Hero image
                        Container(
                          width: double.infinity,
                          height: 250,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(26),
                            gradient: RadialGradient(
                              colors: [
                                AppColors.primary.withValues(
                                  alpha: isDark ? 0.18 : 0.10,
                                ),
                                panel,
                              ],
                              radius: 0.9,
                            ),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: CachedImageWidget(
                                  imageUrl: device.imageUrl,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => Center(
                                    child: Icon(
                                      Icons.medical_services_outlined,
                                      size: 64,
                                      color: AppColors.primary.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              PositionedDirectional(
                                top: 14,
                                start: 14,
                                child: Wrap(
                                  spacing: 8,
                                  children: [
                                    _Pill(
                                      color: device.isAvailable
                                          ? AppColors.green
                                          : AppColors.grey600,
                                      icon: device.isAvailable
                                          ? Icons.check_circle_rounded
                                          : Icons.cancel_rounded,
                                      label: device.isAvailable
                                          ? l10n.availableNow
                                          : l10n.currentlyUnavailable,
                                    ),
                                    if (pct != null)
                                      _Pill(
                                        color: AppColors.error,
                                        icon: Icons.local_offer_rounded,
                                        label: '-$pct%',
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 22),

                        Text(
                          device.name,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: textMain,
                            height: 1.2,
                            letterSpacing: -0.3,
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Price card
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(
                              alpha: isDark ? 0.14 : 0.07,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.sell_rounded,
                                  color: AppColors.white,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _t('السعر', 'Price', 'מחיר'),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: textSub,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: 10,
                                      children: [
                                        Text(
                                          '${hasDiscount ? device.discountedPrice : device.price} $currency',
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.w900,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        if (hasDiscount)
                                          Text(
                                            '${device.price} $currency',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              decoration:
                                                  TextDecoration.lineThrough,
                                              color: isDark
                                                  ? AppColors.white38
                                                  : AppColors.grey500,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (savings != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.error.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${_t('وفّر', 'Save', 'חסכו')} $savings',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.error,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Container(
                                width: 4,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                _t('الوصف', 'Description', 'תיאור'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: textMain,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              width: double.infinity,
                              child: Text(
                                description,
                                maxLines: _isExpanded ? null : 4,
                                overflow: _isExpanded
                                    ? TextOverflow.visible
                                    : TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.75,
                                  color: textSub,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          if (description.length > 110)
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () =>
                                  setState(() => _isExpanded = !_isExpanded),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _isExpanded ? l10n.readLess : l10n.readMore,
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    AnimatedRotation(
                                      turns: _isExpanded ? 0.5 : 0,
                                      duration: const Duration(milliseconds: 250),
                                      child: const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 20,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Bottom action bar
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    border: Border(top: BorderSide(color: line)),
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _t('السعر', 'Price', 'מחיר'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: textSub,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${hasDiscount ? device.discountedPrice : device.price} $currency',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _inquire(currency),
                            child: Ink(
                              height: 54,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppColors.brandBlue,
                                    AppColors.primaryDark,
                                  ],
                                  begin: AlignmentDirectional.centerStart,
                                  end: AlignmentDirectional.centerEnd,
                                ),
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.30,
                                    ),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    color: AppColors.white,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      l10n.inquireAndPurchase,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;

  const _Pill({required this.color, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}