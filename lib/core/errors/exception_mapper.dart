import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

import 'app_error.dart';
import 'error_logger.dart';

/// Centralized mapper converting raw Dart / Flutter / Firebase / Platform
/// exceptions into structured [AppError] instances with stable codes.
class ExceptionMapper {
  ExceptionMapper._();

  static AppError map(
    Object error, {
    StackTrace? stackTrace,
    String? feature,
    String? operation,
    bool logError = true,
  }) {
    final mapped = _convert(
      error,
      feature: feature,
      operation: operation,
    );
    if (logError) {
      ErrorLogger.instance.log(mapped, stackTrace: stackTrace);
    }
    return mapped;
  }

  static AppError _convert(
    Object error, {
    String? feature,
    String? operation,
  }) {
    if (error is AppError) {
      return error.copyWith(
        feature: feature ?? error.feature,
        operation: operation ?? error.operation,
      );
    }

    if (error is TimeoutException) {
      return AppError(
        type: AppErrorType.timeout,
        code: 'REQUEST_TIMEOUT',
        messageKey: 'error_timeout',
        isRetryable: true,
        severity: AppErrorSeverity.warning,
        feature: feature,
        operation: operation,
        originalError: error,
      );
    }

    if (error is SocketException || error is HandshakeException || error is HttpException) {
      return AppError(
        type: AppErrorType.network,
        code: 'NETWORK_UNAVAILABLE',
        messageKey: 'error_no_internet',
        isRetryable: true,
        severity: AppErrorSeverity.warning,
        feature: feature,
        operation: operation,
        originalError: error,
      );
    }

    if (error is FirebaseAuthException) {
      return _mapAuthException(error, feature: feature, operation: operation);
    }

    if (error is FirebaseException) {
      return _mapFirebaseException(error, feature: feature, operation: operation);
    }

    if (error is PlatformException) {
      return _mapPlatformException(error, feature: feature, operation: operation);
    }

    if (error is FileSystemException) {
      return AppError(
        type: AppErrorType.media,
        code: 'FILE_SYSTEM_ERROR',
        messageKey: 'error_file_access',
        isRetryable: false,
        severity: AppErrorSeverity.error,
        feature: feature,
        operation: operation,
        originalError: error,
      );
    }

    if (error is FormatException) {
      return AppError(
        type: AppErrorType.validation,
        code: 'INVALID_FORMAT',
        messageKey: 'error_invalid_data',
        isRetryable: false,
        severity: AppErrorSeverity.warning,
        feature: feature,
        operation: operation,
        originalError: error,
      );
    }

    return AppError(
      type: AppErrorType.unknown,
      code: 'UNKNOWN_ERROR',
      messageKey: 'error_unexpected',
      isRetryable: false,
      severity: AppErrorSeverity.error,
      feature: feature,
      operation: operation,
      originalError: error,
    );
  }

  static AppError _mapAuthException(
    FirebaseAuthException e, {
    String? feature,
    String? operation,
  }) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return AppError(
          type: AppErrorType.authentication,
          code: 'AUTH_INVALID_CREDENTIALS',
          messageKey: 'error_auth_invalid_credentials',
          isRetryable: false,
          severity: AppErrorSeverity.info,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'invalid-email':
        return AppError(
          type: AppErrorType.validation,
          code: 'AUTH_INVALID_EMAIL',
          messageKey: 'error_auth_invalid_email',
          isRetryable: false,
          severity: AppErrorSeverity.info,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'email-already-in-use':
        return AppError(
          type: AppErrorType.validation,
          code: 'AUTH_EMAIL_IN_USE',
          messageKey: 'error_auth_email_in_use',
          isRetryable: false,
          severity: AppErrorSeverity.info,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'weak-password':
        return AppError(
          type: AppErrorType.validation,
          code: 'AUTH_WEAK_PASSWORD',
          messageKey: 'error_auth_weak_password',
          isRetryable: false,
          severity: AppErrorSeverity.info,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'user-disabled':
        return AppError(
          type: AppErrorType.authorization,
          code: 'AUTH_USER_DISABLED',
          messageKey: 'error_auth_user_disabled',
          isRetryable: false,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'too-many-requests':
        return AppError(
          type: AppErrorType.rateLimit,
          code: 'AUTH_TOO_MANY_REQUESTS',
          messageKey: 'error_rate_limit',
          isRetryable: false,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'network-request-failed':
        return AppError(
          type: AppErrorType.network,
          code: 'AUTH_NETWORK_FAILED',
          messageKey: 'error_no_internet',
          isRetryable: true,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'requires-recent-login':
      case 'user-token-expired':
        return AppError(
          type: AppErrorType.authentication,
          code: 'AUTH_RECENT_LOGIN_REQUIRED',
          messageKey: 'error_session_expired',
          isRetryable: false,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'operation-not-allowed':
        return AppError(
          type: AppErrorType.authorization,
          code: 'AUTH_OPERATION_DISABLED',
          messageKey: 'error_operation_not_allowed',
          isRetryable: false,
          severity: AppErrorSeverity.error,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      default:
        return AppError(
          type: AppErrorType.authentication,
          code: 'AUTH_${e.code.toUpperCase().replaceAll('-', '_')}',
          messageKey: 'error_auth_generic',
          isRetryable: false,
          severity: AppErrorSeverity.error,
          feature: feature,
          operation: operation,
          originalError: e,
        );
    }
  }

  static AppError _mapFirebaseException(
    FirebaseException e, {
    String? feature,
    String? operation,
  }) {
    final code = e.code.toLowerCase();
    if (e.plugin == 'firebase_storage' || code.startsWith('storage/')) {
      if (code.contains('canceled') || code.contains('cancelled')) {
        return AppError(
          type: AppErrorType.cancelled,
          code: 'STORAGE_CANCELLED',
          messageKey: 'error_cancelled',
          isRetryable: false,
          severity: AppErrorSeverity.info,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      }
      if (code.contains('unauthorized') || code.contains('permission')) {
        return AppError(
          type: AppErrorType.authorization,
          code: 'STORAGE_PERMISSION_DENIED',
          messageKey: 'error_permission_denied',
          isRetryable: false,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      }
      return AppError(
        type: AppErrorType.storage,
        code: 'STORAGE_UPLOAD_FAILED',
        messageKey: 'error_upload_failed',
        isRetryable: true,
        severity: AppErrorSeverity.error,
        feature: feature,
        operation: operation,
        originalError: e,
      );
    }

    switch (code) {
      case 'permission-denied':
      case 'unauthenticated':
        return AppError(
          type: AppErrorType.authorization,
          code: 'FIREBASE_PERMISSION_DENIED',
          messageKey: 'error_permission_denied',
          isRetryable: false,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'unavailable':
        return AppError(
          type: AppErrorType.server,
          code: 'FIREBASE_UNAVAILABLE',
          messageKey: 'error_server_unavailable',
          isRetryable: true,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'deadline-exceeded':
        return AppError(
          type: AppErrorType.timeout,
          code: 'FIREBASE_TIMEOUT',
          messageKey: 'error_timeout',
          isRetryable: true,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'already-exists':
      case 'aborted':
      case 'failed-precondition':
        return AppError(
          type: AppErrorType.business,
          code: 'FIREBASE_${code.toUpperCase().replaceAll('-', '_')}',
          messageKey: 'error_booking_conflict',
          isRetryable: false,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'cancelled':
        return AppError(
          type: AppErrorType.cancelled,
          code: 'FIREBASE_CANCELLED',
          messageKey: 'error_cancelled',
          isRetryable: false,
          severity: AppErrorSeverity.info,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'not-found':
        return AppError(
          type: AppErrorType.business,
          code: 'FIREBASE_NOT_FOUND',
          messageKey: 'error_resource_not_found',
          isRetryable: false,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      case 'resource-exhausted':
        return AppError(
          type: AppErrorType.rateLimit,
          code: 'FIREBASE_RATE_LIMIT',
          messageKey: 'error_rate_limit',
          isRetryable: false,
          severity: AppErrorSeverity.warning,
          feature: feature,
          operation: operation,
          originalError: e,
        );
      default:
        return AppError(
          type: AppErrorType.firebase,
          code: 'FIREBASE_${code.toUpperCase().replaceAll('-', '_')}',
          messageKey: 'error_server_unavailable',
          isRetryable: true,
          severity: AppErrorSeverity.error,
          feature: feature,
          operation: operation,
          originalError: e,
        );
    }
  }

  static AppError _mapPlatformException(
    PlatformException e, {
    String? feature,
    String? operation,
  }) {
    final code = e.code.toLowerCase();
    if (code.contains('permission') || code.contains('denied')) {
      return AppError(
        type: AppErrorType.permission,
        code: 'PLATFORM_PERMISSION_DENIED',
        messageKey: 'error_device_permission_denied',
        isRetryable: false,
        severity: AppErrorSeverity.warning,
        feature: feature,
        operation: operation,
        originalError: e,
      );
    }
    if (code.contains('network') || code.contains('socket')) {
      return AppError(
        type: AppErrorType.network,
        code: 'PLATFORM_NETWORK_ERROR',
        messageKey: 'error_no_internet',
        isRetryable: true,
        severity: AppErrorSeverity.warning,
        feature: feature,
        operation: operation,
        originalError: e,
      );
    }
    if (code.contains('cancel')) {
      return AppError(
        type: AppErrorType.cancelled,
        code: 'PLATFORM_CANCELLED',
        messageKey: 'error_cancelled',
        isRetryable: false,
        severity: AppErrorSeverity.info,
        feature: feature,
        operation: operation,
        originalError: e,
      );
    }
    return AppError(
      type: AppErrorType.unknown,
      code: 'PLATFORM_${e.code.toUpperCase()}',
      messageKey: 'error_unexpected',
      isRetryable: false,
      severity: AppErrorSeverity.error,
      feature: feature,
      operation: operation,
      originalError: e,
    );
  }
}
