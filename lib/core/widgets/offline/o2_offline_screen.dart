import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/offline/offline_manager.dart';
import '../../theme/app_colors.dart';

/// Dedicated, reusable Offline Screen used ONLY when a screen cannot operate
/// meaningfully without internet access AND no suitable cached content exists.
///
/// Features:
/// - Light & Dark theme compliant, RTL & LTR aware, trilingual (AR / EN / HE).
/// - Automatic recovery: invokes [onRetry] automatically when connectivity returns.
/// - Clean, friendly O2 Clinic aesthetic (never looks like a crash screen).
class O2OfflineScreen extends StatefulWidget {
  const O2OfflineScreen({
    super.key,
    required this.onRetry,
    this.title,
    this.description,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.embedded = false,
  });

  final Future<void> Function() onRetry;
  final String? title;
  final String? description;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  /// When true, renders without a Scaffold (for embedding inside slivers/tabs).
  final bool embedded;

  @override
  State<O2OfflineScreen> createState() => _O2OfflineScreenState();
}

class _O2OfflineScreenState extends State<O2OfflineScreen> {
  Worker? _recoveryWorker;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<OfflineManager>()) {
      _recoveryWorker = ever<NetworkState>(
        OfflineManager.instance.state,
        (next) {
          if (next == NetworkState.online && mounted && !_retrying) {
            _handleRetry(skipProbe: true);
          }
        },
      );
    }
  }

  @override
  void dispose() {
    _recoveryWorker?.dispose();
    super.dispose();
  }

  Future<void> _handleRetry({bool skipProbe = false}) async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      if (!skipProbe && Get.isRegistered<OfflineManager>()) {
        final ok = await OfflineManager.instance.checkConnectivity(
          triggerRecovery: false,
        );
        if (!ok) return;
      }
      await widget.onRetry();
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  String _t(BuildContext context, String ar, String en, String he) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar') return ar;
    if (lang == 'he') return he;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final isDark = AppColors.isDark(context);

    final netState = Get.isRegistered<OfflineManager>()
        ? OfflineManager.instance.state.value
        : NetworkState.offline;

    final isServerIssue = netState == NetworkState.serverUnavailable;

    final resolvedTitle = widget.title ??
        (isServerIssue
            ? _t(
                context,
                'الخدمة غير متاحة مؤقتاً',
                'Service Temporarily Unavailable',
                'השירות אינו זמין כרגע',
              )
            : _t(
                context,
                'أنت غير متصل بالإنترنت',
                'You’re Currently Offline',
                'אין חיבור לאינטרנט',
              ));

    final resolvedDesc = widget.description ??
        (isServerIssue
            ? _t(
                context,
                'يبدو أن الخادم يواجه مشكلة مؤقتة. حاول مرة أخرى بعد لحظات.',
                'We couldn’t reach O2 Clinic servers right now. Please try again in a moment.',
                'לא הצלחנו להתחבר לשרתי O2 Clinic כרגע. נסה שוב בעוד רגע.',
              )
            : _t(
                context,
                'تحقق من اتصالك بالإنترنت للمتابعة. سنقوم بتحديث الصفحة تلقائياً فور عودة الاتصال.',
                'Check your connection to continue. This screen will refresh automatically as soon as you’re back online.',
                'בדוק את חיבור האינטרנט שלך כדי להמשיך. המסך יתעדכן אוטומטית כשהחיבור יחזור.',
              ));

    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.22),
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  isServerIssue
                      ? Icons.cloud_off_rounded
                      : Icons.wifi_off_rounded,
                  size: 40,
                  color: accent,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                resolvedTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                resolvedDesc,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondaryOf(context),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _retrying ? null : () => _handleRetry(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brandBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: _retrying
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.refresh_rounded, size: 20),
                  label: Text(
                    _retrying
                        ? _t(context, 'جاري المحاولة...', 'Checking...', 'בודק...')
                        : _t(context, 'إعادة المحاولة', 'Try Again', 'נסה שוב'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (widget.onSecondaryAction != null ||
                  Navigator.of(context).canPop()) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: TextButton(
                    onPressed: widget.onSecondaryAction ??
                        () => Navigator.of(context).maybePop(),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondaryOf(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      widget.secondaryActionLabel ??
                          _t(context, 'العودة', 'Go Back', 'חזרה'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(child: content),
    );
  }
}
