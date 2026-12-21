import 'dart:math';

/// High-level classification of all errors across O2 Clinic.
enum AppErrorType {
  network,
  timeout,
  authentication,
  authorization,
  validation,
  firebase,
  storage,
  permission,
  media,
  business,
  rateLimit,
  server,
  cancelled,
  unknown,
}

/// Severity levels for structured observability and log filtering.
enum AppErrorSeverity {
  debug,
  info,
  warning,
  error,
  fatal,
}

/// Unified, immutable error model used across repositories, controllers,
/// and UI layers. Never exposes raw exception strings or PII to users.
class AppError implements Exception {
  AppError({
    required this.type,
    required this.code,
    required this.messageKey,
    required this.isRetryable,
    this.severity = AppErrorSeverity.error,
    String? correlationId,
    this.feature,
    this.operation,
    this.originalError,
  }) : correlationId = correlationId ?? generateCorrelationId();

  final AppErrorType type;
  final String code;
  final String messageKey;
  final bool isRetryable;
  final AppErrorSeverity severity;
  final String correlationId;
  final String? feature;
  final String? operation;

  /// Kept strictly for internal diagnostics; never rendered in UI or logs.
  final Object? originalError;

  static final Random _rng = Random();
  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Generates a short, support-friendly reference code like `O2-7K2P91`.
  static String generateCorrelationId() {
    final buf = StringBuffer('O2-');
    for (var i = 0; i < 6; i++) {
      buf.write(_alphabet[_rng.nextInt(_alphabet.length)]);
    }
    return buf.toString();
  }

  AppError copyWith({
    AppErrorType? type,
    String? code,
    String? messageKey,
    bool? isRetryable,
    AppErrorSeverity? severity,
    String? correlationId,
    String? feature,
    String? operation,
    Object? originalError,
  }) {
    return AppError(
      type: type ?? this.type,
      code: code ?? this.code,
      messageKey: messageKey ?? this.messageKey,
      isRetryable: isRetryable ?? this.isRetryable,
      severity: severity ?? this.severity,
      correlationId: correlationId ?? this.correlationId,
      feature: feature ?? this.feature,
      operation: operation ?? this.operation,
      originalError: originalError ?? this.originalError,
    );
  }

  @override
  String toString() =>
      'AppError(type: ${type.name}, code: $code, key: $messageKey, ref: $correlationId)';
}
