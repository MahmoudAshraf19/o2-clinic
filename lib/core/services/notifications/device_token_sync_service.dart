import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../notification_service.dart';

/// Serialized, race-free FCM device-token ownership manager.
///
/// Guarantees:
/// - Account A logs out -> device token is atomically detached BEFORE signOut,
///   and all local scheduled reminders are cancelled.
/// - Account B logs in -> device token is atomically bound to Account B on the
///   backend, stripping any stale association with Account A even if A logged out offline.
/// - Multi-device safe -> logging out on Device 1 never affects Device 2 of the same user.
/// - Cost-efficient -> skips redundant network calls when (uid, token) is already synced.
class DeviceTokenSyncService {
  DeviceTokenSyncService._();
  static final DeviceTokenSyncService instance = DeviceTokenSyncService._();

  static const String _baseUrl =
      'https://us-central1-o2-clinic-a5631.cloudfunctions.net';
  static const String _prefLastUid = 'o2_fcm_last_uid';
  static const String _prefLastToken = 'o2_fcm_last_token';

  Future<void> _serialQueue = Future<void>.value();
  String? _syncedUid;
  String? _syncedToken;

  String _platformName() {
    if (kIsWeb) return 'web';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    if (defaultTargetPlatform == TargetPlatform.android) return 'android';
    return defaultTargetPlatform.name;
  }

  Future<T> _enqueue<T>(Future<T> Function() task) {
    final completer = Completer<T>();
    _serialQueue = _serialQueue.then((_) async {
      try {
        final result = await task();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Registers the current device's FCM token for [expectedUid] atomically.
  /// Safe against rapid account switches and duplicate calls.
  Future<void> registerForUser(
    String expectedUid, {
    String? explicitToken,
    bool force = false,
  }) {
    if (kIsWeb || expectedUid.isEmpty) return Future<void>.value();
    return _enqueue(() async {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous || user.uid != expectedUid) {
        return;
      }

      final token =
          (explicitToken != null && explicitToken.trim().isNotEmpty)
              ? explicitToken.trim()
              : (await NotificationService.instance.getToken())?.trim();

      if (token == null || token.length < 20) return;

      // Re-verify auth user after async getToken() to prevent race on rapid logout
      final activeUser = FirebaseAuth.instance.currentUser;
      if (activeUser == null || activeUser.uid != expectedUid) return;

      if (!force && _syncedUid == expectedUid && _syncedToken == token) {
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      if (!force &&
          prefs.getString(_prefLastUid) == expectedUid &&
          prefs.getString(_prefLastToken) == token) {
        _syncedUid = expectedUid;
        _syncedToken = token;
        return;
      }

      try {
        final idToken = await activeUser.getIdToken();
        final resp = await http
            .post(
              Uri.parse('$_baseUrl/registerDeviceToken'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $idToken',
              },
              body: json.encode({
                'token': token,
                'platform': _platformName(),
              }),
            )
            .timeout(const Duration(seconds: 12));

        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          _syncedUid = expectedUid;
          _syncedToken = token;
          await prefs.setString(_prefLastUid, expectedUid);
          await prefs.setString(_prefLastToken, token);
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[DeviceTokenSync] registerDeviceToken error: $e');
        }
      }
    });
  }

  /// Detaches this device's FCM token from the currently signed-in account
  /// BEFORE `FirebaseAuth.instance.signOut()` runs, and cancels all local
  /// account-specific scheduled reminders.
  Future<void> unregisterBeforeSignOut() {
    return _enqueue(() async {
      final user = FirebaseAuth.instance.currentUser;
      final prefs = await SharedPreferences.getInstance();

      // Always cancel account-specific scheduled local notifications on logout
      if (!kIsWeb) {
        await NotificationService.instance.cancelAllLocalNotifications();
      }

      if (!kIsWeb && user != null && !user.isAnonymous) {
        String? token = _syncedToken ?? prefs.getString(_prefLastToken);
        if (token == null || token.length < 20) {
          try {
            token = (await NotificationService.instance.getToken())?.trim();
          } catch (_) {}
        }

        if (token != null && token.length >= 20) {
          try {
            final idToken = await user.getIdToken();
            await http
                .post(
                  Uri.parse('$_baseUrl/unregisterDeviceToken'),
                  headers: {
                    'Content-Type': 'application/json',
                    'Authorization': 'Bearer $idToken',
                  },
                  body: json.encode({'token': token}),
                )
                .timeout(const Duration(seconds: 10));
          } catch (e) {
            if (kDebugMode) {
              debugPrint('[DeviceTokenSync] unregisterDeviceToken error: $e');
            }
          }
        }
      }

      _syncedUid = null;
      _syncedToken = null;
      await prefs.remove(_prefLastUid);
      await prefs.remove(_prefLastToken);
    });
  }
}
