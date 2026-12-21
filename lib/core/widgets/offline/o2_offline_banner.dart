import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/offline/offline_manager.dart';
import '../../theme/app_colors.dart';

/// Subtle, non-intrusive offline status strip displayed when connectivity is
/// degraded or unavailable, without blocking cached screen content.
class O2OfflineBanner extends StatelessWidget {
  const O2OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<OfflineManager>()) {
      return const SizedBox.shrink();
    }

    final manager = OfflineManager.instance;
    final lang = Localizations.localeOf(context).languageCode;
    final isDark = AppColors.isDark(context);

    return Obx(() {
      final netState = manager.state.value;
      if (netState == NetworkState.online) {
        return const SizedBox.shrink();
      }

      final checking = manager.isChecking.value;

      IconData icon;
      Color bgColor;
      Color fgColor;
      String label;

      switch (netState) {
        case NetworkState.reconnecting:
          icon = Icons.sync_rounded;
          bgColor = isDark
              ? const Color(0xFF1E2D3D)
              : AppColors.brandBlue.withValues(alpha: 0.10);
          fgColor = isDark ? AppColors.vibrantCyan : AppColors.brandBlue;
          label = lang == 'ar'
              ? 'جاري استعادة الاتصال...'
              : (lang == 'he' ? 'מתחבר מחדש...' : 'Reconnecting...');
          break;
        case NetworkState.serverUnavailable:
          icon = Icons.cloud_off_rounded;
          bgColor = isDark
              ? const Color(0xFF332018)
              : const Color(0xFFFFF3E0);
          fgColor = isDark
              ? const Color(0xFFFFB74D)
              : const Color(0xFFE65100);
          label = lang == 'ar'
              ? 'تعذر الوصول للخادم — يتم عرض البيانات المحفوظة'
              : (lang == 'he'
                  ? 'השרת לא זמין — מציג נתונים שמורים'
                  : 'Server unavailable — showing cached data');
          break;
        case NetworkState.limitedConnectivity:
          icon = Icons.signal_cellular_connected_no_internet_0_bar_rounded;
          bgColor = isDark
              ? const Color(0xFF332A14)
              : const Color(0xFFFFF8E1);
          fgColor = isDark
              ? const Color(0xFFFFD54F)
              : const Color(0xFFF57F17);
          label = lang == 'ar'
              ? 'اتصال محدود بالإنترنت'
              : (lang == 'he' ? 'חיבור מוגבל לאינטרנט' : 'Limited connectivity');
          break;
        case NetworkState.offline:
        case NetworkState.online:
          icon = Icons.wifi_off_rounded;
          bgColor = isDark
              ? const Color(0xFF2B1C1E)
              : const Color(0xFFFDECEA);
          fgColor = isDark
              ? const Color(0xFFEF9A9A)
              : const Color(0xFFB71C1C);
          label = lang == 'ar'
              ? 'وضع عدم الاتصال — يتم عرض البيانات المحفوظة'
              : (lang == 'he'
                  ? 'מצב לא מקוון — מציג נתונים שמורים'
                  : 'Offline mode — showing cached content');
          break;
      }

      return AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: Material(
          color: bgColor,
          child: SafeArea(
            top: true,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
              children: [
                Icon(icon, size: 16, color: fgColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: fgColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: checking
                      ? null
                      : () => manager.checkConnectivity(triggerRecovery: true),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    child: checking
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: fgColor,
                            ),
                          )
                        : Text(
                            lang == 'ar'
                                ? 'تحديث'
                                : (lang == 'he' ? 'רענן' : 'Retry'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: fgColor,
                              decoration: TextDecoration.underline,
                              decorationColor: fgColor,
                            ),
                          ),
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
      );
    });
  }
}
