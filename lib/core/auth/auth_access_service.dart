import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'auth_gate_sheet.dart';

/// Centralized authorization & Read-Only Guest access guard.
///
/// Always evaluates the live Firebase Authentication state and explicitly
/// treats anonymous Firebase sessions (`user.isAnonymous == true`) as guests.
class AuthAccessService {
  AuthAccessService._();

  static final AuthAccessService instance = AuthAccessService._();

  /// Live non-anonymous authenticated user, or `null` for guests.
  User? get currentRegisteredUser {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.isAnonymous) return null;
      return user;
    } catch (_) {
      return null;
    }
  }

  /// `true` only when signed in with a real, non-anonymous account.
  bool get isAuthenticated => currentRegisteredUser != null;

  /// `true` when signed out or signed in anonymously.
  bool get isGuest => !isAuthenticated;

  /// Guests may always browse public clinic catalog/content.
  bool get canReadPublicContent => true;

  /// Any write, booking, message, upload, or private read requires a real account.
  bool get canPerformAuthenticatedAction => isAuthenticated;

  String? get authenticatedUid => currentRegisteredUser?.uid;

  /// Synchronous guard for service/repository write methods.
  /// Throws a clear `StateError` if invoked while in Guest mode.
  String requireRegisteredUidForAction(String operation) {
    final uid = authenticatedUid;
    if (uid == null || uid.isEmpty) {
      throw StateError('AUTHENTICATION_REQUIRED:$operation');
    }
    return uid;
  }

  /// Universal UI Authentication Gate.
  ///
  /// - Returns `true` immediately if already authenticated.
  /// - For guests, displays [AuthGateSheet] without executing the protected
  ///   action automatically. Returns `false` if dismissed, or `true` if the
  ///   user completes login/registration and returns authenticated.
  Future<bool> requireAuthentication(
    BuildContext context, {
    String? customDescription,
  }) async {
    if (isAuthenticated) return true;
    if (!context.mounted) return false;
    return AuthGateSheet.show(
      context,
      customDescription: customDescription,
    );
  }

  /// Convenience check when no [BuildContext] is available (e.g. from GetX).
  Future<bool> requireAuthenticationFromGet({String? customDescription}) async {
    if (isAuthenticated) return true;
    final ctx = Get.context;
    if (ctx == null || !ctx.mounted) return false;
    return requireAuthentication(ctx, customDescription: customDescription);
  }
}
