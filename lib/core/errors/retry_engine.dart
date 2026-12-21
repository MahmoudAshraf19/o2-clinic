import 'dart:async';
import 'dart:math';

import 'package:get/get.dart';

import '../services/offline/offline_manager.dart';
import 'app_error.dart';
import 'exception_mapper.dart';

/// Bounded Exponential Backoff + Jitter retry engine.
///
/// Safety rule: Non-idempotent mutations (`isIdempotent: false`, e.g. bookings,
/// chat messages, deletions) NEVER auto-retry so duplicate records cannot occur.
class RetryEngine {
  RetryEngine._();

  static final Random _rng = Random();

  static Future<T> run<T>(
    Future<T> Function() task, {
    int maxAttempts = 3,
    Duration baseDelay = const Duration(milliseconds: 800),
    Duration maxDelay = const Duration(seconds: 8),
    Duration? timeout,
    bool isIdempotent = true,
    bool Function(AppError error)? shouldRetry,
    String? feature,
    String? operation,
  }) async {
    final effectiveAttempts = isIdempotent ? maxAttempts.clamp(1, 5) : 1;

    for (var attempt = 1; attempt <= effectiveAttempts; attempt++) {
      try {
        final future = task();
        if (timeout != null) {
          return await future.timeout(timeout);
        }
        return await future;
      } catch (raw, stackTrace) {
        final mapped = ExceptionMapper.map(
          raw,
          stackTrace: stackTrace,
          feature: feature,
          operation: operation,
        );

        final canRetry = isIdempotent &&
            attempt < effectiveAttempts &&
            (shouldRetry != null ? shouldRetry(mapped) : mapped.isRetryable);

        if (!canRetry) {
          throw mapped;
        }

        // If device is explicitly offline, do not spin retry attempts.
        if (Get.isRegistered<OfflineManager>() &&
            OfflineManager.instance.isOffline) {
          throw mapped;
        }

        final expMs = baseDelay.inMilliseconds * (1 << (attempt - 1));
        final cappedMs = min(expMs, maxDelay.inMilliseconds);
        final jitterMs = _rng.nextInt(max(1, (cappedMs * 0.25).round()));
        await Future<void>.delayed(Duration(milliseconds: cappedMs + jitterMs));
      }
    }

    // Unreachable, satisfies analyzer.
    throw AppError(
      type: AppErrorType.unknown,
      code: 'RETRY_EXHAUSTED',
      messageKey: 'error_unexpected',
      isRetryable: false,
      feature: feature,
      operation: operation,
    );
  }
}
