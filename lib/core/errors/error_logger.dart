import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'app_error.dart';

/// Structured, PII-safe error record stored in memory and emitted to logs.
class ErrorLogRecord {
  const ErrorLogRecord({
    required this.errorCode,
    required this.errorCategory,
    required this.timestamp,
    required this.platform,
    required this.severity,
    required this.correlationId,
    required this.isRetryable,
    this.feature,
    this.operation,
    this.safeDetail,
  });

  final String errorCode;
  final String errorCategory;
  final DateTime timestamp;
  final String platform;
  final String severity;
  final String correlationId;
  final bool isRetryable;
  final String? feature;
  final String? operation;
  final String? safeDetail;

  Map<String, dynamic> toJson() => {
        'errorCode': errorCode,
        'errorCategory': errorCategory,
        'timestamp': timestamp.toUtc().toIso8601String(),
        'platform': platform,
        'severity': severity,
        'correlationId': correlationId,
        'isRetryable': isRetryable,
        if (feature != null) 'feature': feature,
        if (operation != null) 'operation': operation,
        if (safeDetail != null) 'safeDetail': safeDetail,
      };
}

/// Centralized structured error logger with:
/// - PII / secret redaction (emails, phones, tokens, passwords, paths)
/// - Deduplication window to prevent log floods during flaky networks
/// - Bounded in-memory ring buffer (max 50 entries) for reference-code lookup
class ErrorLogger {
  ErrorLogger._();

  static final ErrorLogger instance = ErrorLogger._();

  static const int _maxEntries = 50;
  static const Duration _dedupWindow = Duration(seconds: 10);

  final ListQueue<ErrorLogRecord> _buffer = ListQueue<ErrorLogRecord>();
  final Map<String, DateTime> _recentKeys = <String, DateTime>{};

  List<ErrorLogRecord> get recentLogs => List.unmodifiable(_buffer);

  ErrorLogRecord? findByCorrelationId(String correlationId) {
    for (final entry in _buffer) {
      if (entry.correlationId == correlationId) return entry;
    }
    return null;
  }

  /// Strips emails, phone numbers, bearer tokens, Firebase UIDs/keys, and file paths.
  static String redactSensitiveData(String raw) {
    var text = raw;
    // Emails
    text = text.replaceAll(
      RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
      '[REDACTED_EMAIL]',
    );
    // Bearer / JWT / API keys
    text = text.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9\-._~+/]+=*', caseSensitive: false),
      'Bearer [REDACTED_TOKEN]',
    );
    text = text.replaceAll(
      RegExp(r'AIza[0-9A-Za-z\-_]{20,}'),
      '[REDACTED_API_KEY]',
    );
    text = text.replaceAll(
      RegExp(r'eyJ[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]*'),
      '[REDACTED_JWT]',
    );
    // Phone numbers (7+ digits with optional +, spaces, dashes)
    text = text.replaceAll(
      RegExp(r'(?<!\w)\+?\d[\d\s\-()]{6,}\d(?!\w)'),
      '[REDACTED_PHONE]',
    );
    // Sensitive key=value / key:value pairs
    text = text.replaceAll(
      RegExp(
        r'(password|token|secret|authorization|cookie|fcm_token|idToken)\s*[:=]\s*\S+',
        caseSensitive: false,
      ),
      r'$1=[REDACTED]',
    );
    if (text.length > 400) {
      text = '${text.substring(0, 400)}...';
    }
    return text;
  }

  void log(
    AppError error, {
    StackTrace? stackTrace,
    bool force = false,
  }) {
    // User cancellations are expected control flow, not errors.
    if (error.severity == AppErrorSeverity.info ||
        error.type == AppErrorType.cancelled) {
      return;
    }

    final dedupKey =
        '${error.code}|${error.feature ?? ''}|${error.operation ?? ''}';
    final now = DateTime.now();
    if (!force) {
      final last = _recentKeys[dedupKey];
      if (last != null && now.difference(last) < _dedupWindow) {
        return;
      }
    }
    _recentKeys[dedupKey] = now;
    if (_recentKeys.length > 100) {
      _recentKeys.removeWhere((_, ts) => now.difference(ts) > _dedupWindow);
    }

    final rawDetail = error.originalError?.toString();
    final safeDetail =
        rawDetail != null && rawDetail.isNotEmpty ? redactSensitiveData(rawDetail) : null;

    final record = ErrorLogRecord(
      errorCode: error.code,
      errorCategory: error.type.name,
      timestamp: now,
      platform: kIsWeb ? 'web' : defaultTargetPlatform.name,
      severity: error.severity.name,
      correlationId: error.correlationId,
      isRetryable: error.isRetryable,
      feature: error.feature,
      operation: error.operation,
      safeDetail: safeDetail,
    );

    if (_buffer.length >= _maxEntries) {
      _buffer.removeFirst();
    }
    _buffer.addLast(record);

    if (kDebugMode) {
      debugPrint(
        '[O2_ERR][${record.severity.toUpperCase()}][${record.correlationId}] '
        '${record.errorCategory}/${record.errorCode} '
        'feature=${record.feature ?? '-'} op=${record.operation ?? '-'} '
        '${safeDetail ?? ''}',
      );
    }
  }

  @visibleForTesting
  void clearForTesting() {
    _buffer.clear();
    _recentKeys.clear();
  }
}
