import 'package:get/get.dart';
import '../../../common/widgets/common_snackbar.dart';
import 'offline_manager.dart';

/// Guards online-only critical mutations (bookings, cancellations, reschedules,
/// radiology confirmations, doctor status updates, account deletion) so they
/// never falsely report success while offline and preserve entered form state.
class OfflineActionGuard {
  OfflineActionGuard._();

  /// Returns `true` if the device appears able to reach the backend.
  /// When offline, shows a clear localized message and returns `false`.
  static Future<bool> ensureOnline({String? customReason}) async {
    if (!Get.isRegistered<OfflineManager>()) return true;
    final manager = OfflineManager.instance;
    if (manager.isOnline) return true;

    // One fast verification in case connectivity just returned
    final recovered = await manager.checkConnectivity(triggerRecovery: true);
    if (recovered) return true;

    final lang = Get.locale?.languageCode ?? 'en';
    final title = lang == 'ar'
        ? 'لا يوجد اتصال بالإنترنت'
        : (lang == 'he' ? 'אין חיבור לאינטרנט' : 'No Internet Connection');
    final message = customReason ??
        (lang == 'ar'
            ? 'هذه العملية تتطلب اتصالاً بالإنترنت لتأكيدها بأمان. يرجى المحاولة عند عودة الاتصال.'
            : (lang == 'he'
                ? 'פעולה זו דורשת חיבור לאינטרנט לאישור מאובטח. נסה שוב כשהחיבור יחזור.'
                : 'This action requires an active internet connection to confirm safely. Please try again once you are back online.'));

    CommonSnackbar.showError(title: title, message: message);
    return false;
  }
}
