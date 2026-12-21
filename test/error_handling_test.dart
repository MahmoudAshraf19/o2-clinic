import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:o2_clinic/core/errors/app_error.dart';
import 'package:o2_clinic/core/errors/error_localizer.dart';
import 'package:o2_clinic/core/errors/error_logger.dart';
import 'package:o2_clinic/core/errors/exception_mapper.dart';
import 'package:o2_clinic/core/errors/retry_engine.dart';

void main() {
  setUp(() {
    ErrorLogger.instance.clearForTesting();
  });

  group('ExceptionMapper', () {
    test('maps SocketException to retryable network error', () {
      final err = ExceptionMapper.map(
        const SocketException('Failed host lookup'),
        feature: 'doctors',
        operation: 'fetch',
      );
      expect(err.type, AppErrorType.network);
      expect(err.code, 'NETWORK_UNAVAILABLE');
      expect(err.isRetryable, isTrue);
      expect(err.correlationId, startsWith('O2-'));
    });

    test('maps TimeoutException to retryable timeout error', () {
      final err = ExceptionMapper.map(TimeoutException('timed out'));
      expect(err.type, AppErrorType.timeout);
      expect(err.code, 'REQUEST_TIMEOUT');
      expect(err.isRetryable, isTrue);
    });

    test('maps FirebaseAuthException invalid-credential to non-retryable auth error', () {
      final err = ExceptionMapper.map(
        FirebaseAuthException(code: 'invalid-credential', message: 'bad'),
      );
      expect(err.type, AppErrorType.authentication);
      expect(err.code, 'AUTH_INVALID_CREDENTIALS');
      expect(err.isRetryable, isFalse);
    });

    test('maps FirebaseException permission-denied and aborted', () {
      final perm = ExceptionMapper.map(
        FirebaseException(
          plugin: 'cloud_firestore',
          message: 'denied',
          code: 'permission-denied',
        ),
      );
      expect(perm.type, AppErrorType.authorization);
      expect(perm.isRetryable, isFalse);

      final conflict = ExceptionMapper.map(
        FirebaseException(
          plugin: 'cloud_firestore',
          message: 'slot full',
          code: 'aborted',
        ),
      );
      expect(conflict.type, AppErrorType.business);
      expect(conflict.messageKey, 'error_booking_conflict');
      expect(conflict.isRetryable, isFalse);
    });

    test('maps PlatformException permission errors', () {
      final err = ExceptionMapper.map(
        PlatformException(code: 'PERMISSION_DENIED', message: 'Location denied'),
      );
      expect(err.type, AppErrorType.permission);
      expect(err.isRetryable, isFalse);
    });
  });

  group('ErrorLogger PII Redaction & Ring Buffer', () {
    test('redacts emails, phones, tokens, and API keys', () {
      const raw =
          'Error for patient@o2clinic.ps phone +970599123456 '
          'Bearer eyJhbGciOiJIUzI1NiJ9.eyJ1aWQiOiIxMjMifQ.sig '
          'key AIzaSyD12345678901234567890';
      final safe = ErrorLogger.redactSensitiveData(raw);
      expect(safe.contains('patient@o2clinic.ps'), isFalse);
      expect(safe.contains('+970599123456'), isFalse);
      expect(safe.contains('eyJhbGci'), isFalse);
      expect(safe.contains('AIzaSyD'), isFalse);
      expect(safe.contains('[REDACTED_EMAIL]'), isTrue);
      expect(safe.contains('[REDACTED_PHONE]'), isTrue);
      expect(safe.contains('[REDACTED_API_KEY]'), isTrue);
    });

    test('deduplicates repeated errors and bounds ring buffer to 50', () {
      final e = AppError(
        type: AppErrorType.network,
        code: 'NET_1',
        messageKey: 'error_no_internet',
        isRetryable: true,
        feature: 'home',
        operation: 'load',
      );
      ErrorLogger.instance.log(e);
      ErrorLogger.instance.log(e);
      expect(ErrorLogger.instance.recentLogs.length, 1);

      for (var i = 0; i < 60; i++) {
        ErrorLogger.instance.log(
          AppError(
            type: AppErrorType.server,
            code: 'ERR_$i',
            messageKey: 'error_server_unavailable',
            isRetryable: true,
          ),
          force: true,
        );
      }
      expect(ErrorLogger.instance.recentLogs.length, 50);
    });
  });

  group('ErrorLocalizer', () {
    test('returns Arabic, English, and Hebrew messages without raw exception text', () {
      final err = AppError(
        type: AppErrorType.network,
        code: 'NETWORK_UNAVAILABLE',
        messageKey: 'error_no_internet',
        isRetryable: true,
        originalError: 'SocketException: OS Error: Connection refused',
      );
      final ar = ErrorLocalizer.message(err, langCode: 'ar');
      final en = ErrorLocalizer.message(err, langCode: 'en');
      final he = ErrorLocalizer.message(err, langCode: 'he');
      expect(ar.contains('إنترنت'), isTrue);
      expect(en.contains('internet'), isTrue);
      expect(he.contains('לאינטרנט'), isTrue);
      expect(en.contains('SocketException'), isFalse);
    });
  });

  group('RetryEngine', () {
    test('retries idempotent operations on transient errors and succeeds', () async {
      var attempts = 0;
      final res = await RetryEngine.run<String>(
        () async {
          attempts++;
          if (attempts < 3) {
            throw const SocketException('temporary drop');
          }
          return 'ok';
        },
        maxAttempts: 3,
        baseDelay: const Duration(milliseconds: 5),
        maxDelay: const Duration(milliseconds: 10),
      );
      expect(res, 'ok');
      expect(attempts, 3);
    });

    test('never retries non-idempotent operations even on transient errors', () async {
      var attempts = 0;
      await expectLater(
        () => RetryEngine.run<void>(
          () async {
            attempts++;
            throw const SocketException('temporary drop');
          },
          maxAttempts: 3,
          isIdempotent: false,
          baseDelay: const Duration(milliseconds: 5),
        ),
        throwsA(isA<AppError>()),
      );
      expect(attempts, 1);
    });

    test('never retries non-retryable permission errors', () async {
      var attempts = 0;
      await expectLater(
        () => RetryEngine.run<void>(
          () async {
            attempts++;
            throw FirebaseException(
              plugin: 'cloud_firestore',
              message: 'forbidden',
              code: 'permission-denied',
            );
          },
          maxAttempts: 3,
          baseDelay: const Duration(milliseconds: 5),
        ),
        throwsA(isA<AppError>()),
      );
      expect(attempts, 1);
    });
  });
}
