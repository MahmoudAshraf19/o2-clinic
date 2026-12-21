import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../common/widgets/common_snackbar.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import 'app_error.dart';
import 'error_localizer.dart';
import 'error_logger.dart';
import 'exception_mapper.dart';

/// Calm, reusable full-screen or embedded error view matching O2 Clinic's UI.
/// Light/Dark & RTL/LTR aware. Shows an optional copyable Error Reference code
/// for unexpected/server issues without leaking technical details.
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.onSecondaryAction,
    this.secondaryActionLabel,
    this.embedded = false,
  });

  final AppError error;
  final VoidCallback? onRetry;
  final VoidCallback? onSecondaryAction;
  final String? secondaryActionLabel;
  final bool embedded;

  IconData _iconFor(AppErrorType type) {
    switch (type) {
      case AppErrorType.network:
        return Icons.wifi_off_rounded;
      case AppErrorType.timeout:
        return Icons.hourglass_empty_rounded;
      case AppErrorType.authentication:
        return Icons.lock_outline_rounded;
      case AppErrorType.authorization:
      case AppErrorType.permission:
        return Icons.shield_outlined;
      case AppErrorType.storage:
      case AppErrorType.media:
        return Icons.cloud_off_rounded;
      case AppErrorType.business:
      case AppErrorType.validation:
        return Icons.info_outline_rounded;
      default:
        return Icons.error_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    final isDark = AppColors.isDark(context);
    final showReference = error.type == AppErrorType.server ||
        error.type == AppErrorType.firebase ||
        error.type == AppErrorType.unknown;

    final content = Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(_iconFor(error.type), size: 34, color: accent),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                ErrorLocalizer.title(error, context: context),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                ErrorLocalizer.message(error, context: context),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              if (showReference) ...[
                const SizedBox(height: AppSpacing.sm),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: error.correlationId));
                    CommonSnackbar.showSuccess(
                      message: ErrorLocalizer.copiedReferenceMessage(
                        context: context,
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.copy_rounded,
                          size: 14,
                          color: AppColors.textSecondaryOf(context),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ErrorLocalizer.referenceLabel(
                            error.correlationId,
                            context: context,
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (onRetry != null) ...[
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onRetry,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.brandBlue,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(ErrorLocalizer.retryLabel(context: context)),
                  ),
                ),
              ],
              if (onSecondaryAction != null && secondaryActionLabel != null) ...[
                const SizedBox(height: AppSpacing.xs),
                TextButton(
                  onPressed: onSecondaryAction,
                  child: Text(secondaryActionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (embedded) return content;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(child: content),
    );
  }
}

/// Compact non-blocking inline error card for secondary sections (e.g. banners)
/// so a partial load failure never blocks the rest of the screen.
class InlineErrorBanner extends StatelessWidget {
  const InlineErrorBanner({
    super.key,
    required this.error,
    this.onRetry,
  });

  final AppError error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.primaryAccentOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 20, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ErrorLocalizer.message(error, context: context),
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onRetry,
              child: Text(ErrorLocalizer.retryLabel(context: context)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Helper for presenting [AppError] consistently via snackbar or dialog,
/// preventing duplicate stacked error dialogs.
class ErrorPresenter {
  ErrorPresenter._();

  static bool _dialogOpen = false;

  static void showSnackbar(Object rawError, {String? feature, String? operation}) {
    final appError = rawError is AppError
        ? rawError
        : ExceptionMapper.map(rawError, feature: feature, operation: operation);
    if (appError.type == AppErrorType.cancelled) return;

    CommonSnackbar.showError(
      title: ErrorLocalizer.title(appError),
      message: ErrorLocalizer.message(appError),
    );
  }

  static Future<void> showErrorDialog(
    BuildContext context,
    Object rawError, {
    VoidCallback? onRetry,
    String? feature,
    String? operation,
  }) async {
    if (_dialogOpen) return;
    final appError = rawError is AppError
        ? rawError
        : ExceptionMapper.map(rawError, feature: feature, operation: operation);
    if (appError.type == AppErrorType.cancelled) return;

    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(ErrorLocalizer.title(appError, context: ctx)),
          content: Text(ErrorLocalizer.message(appError, context: ctx)),
          actions: [
            if (onRetry != null && appError.isRetryable)
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  onRetry();
                },
                child: Text(ErrorLocalizer.retryLabel(context: ctx)),
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                Localizations.localeOf(ctx).languageCode == 'ar'
                    ? 'حسناً'
                    : (Localizations.localeOf(ctx).languageCode == 'he'
                        ? 'אישור'
                        : 'OK'),
              ),
            ),
          ],
        ),
      );
    } finally {
      _dialogOpen = false;
    }
  }
}

/// Safe widget boundary for Flutter [ErrorWidget.builder] and isolated sections.
/// Renders a calm fallback card instead of a raw red/grey crash box.
class O2SafeErrorFallback extends StatelessWidget {
  const O2SafeErrorFallback({super.key, this.correlationId});

  final String? correlationId;

  @override
  Widget build(BuildContext context) {
    final err = AppError(
      type: AppErrorType.unknown,
      code: 'WIDGET_BUILD_ERROR',
      messageKey: 'error_unexpected',
      isRetryable: false,
      severity: AppErrorSeverity.fatal,
      correlationId: correlationId,
    );
    ErrorLogger.instance.log(err);
    return AppErrorView(error: err, embedded: true);
  }
}
