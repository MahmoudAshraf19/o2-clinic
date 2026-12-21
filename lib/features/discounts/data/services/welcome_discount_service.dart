import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class WelcomeDiscountService {
  WelcomeDiscountService._();
  static final instance = WelcomeDiscountService._();

  static const _channel = MethodChannel('com.o2clinic.platform/device_identity');
  static const _baseUrl = 'https://us-central1-o2-clinic-a5631.cloudfunctions.net';

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Welcome discount device-bound eligibility is only supported on Android & iOS.
  bool get isSupportedMobileDevice {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Stream<Map<String, dynamic>?> streamCampaign() {
    return _db
        .collection('app_constants')
        .doc('welcome_discount')
        .snapshots()
        .map((s) => s.exists ? s.data() : null);
  }

  Stream<Map<String, dynamic>?> streamUserClaim(String uid) {
    return _db
        .collection('welcome_account_claims')
        .doc(uid)
        .snapshots()
        .map((s) => s.exists ? s.data() : null);
  }

  Future<String?> _getPersistentDeviceId() async {
    if (!isSupportedMobileDevice) return null;
    try {
      final id = await _channel.invokeMethod<String>('getPersistentDeviceId');
      if (id != null && id.trim().length >= 6) {
        return id.trim();
      }
    } catch (e) {
      debugPrint('[WelcomeDiscount] Native device ID error: $e');
    }
    return null;
  }

  Future<String?> _getIosDeviceCheckToken() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return null;
    try {
      return await _channel.invokeMethod<String>('getDeviceCheckToken');
    } catch (e) {
      debugPrint('[WelcomeDiscount] iOS DeviceCheck token error: $e');
      return null;
    }
  }

  String _platformName() {
    if (defaultTargetPlatform == TargetPlatform.android) return 'android';
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return defaultTargetPlatform.name;
  }

  Future<Map<String, dynamic>> checkAndClaim({
    bool claimIfEligible = true,
  }) async {
    if (!isSupportedMobileDevice) {
      return {'status': 'unsupported_platform'};
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return {'status': 'unauthenticated'};
    }

    final persistentId = await _getPersistentDeviceId();
    if (persistentId == null) {
      return {'status': 'verification_unavailable'};
    }

    final idToken = await user.getIdToken();
    final deviceCheckToken = await _getIosDeviceCheckToken();

    final resp = await http
        .post(
          Uri.parse('$_baseUrl/checkAndClaimWelcomeDiscount'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
          body: json.encode({
            'deviceSignal': persistentId,
            'platform': _platformName(),
            if (deviceCheckToken != null) 'deviceCheckToken': deviceCheckToken,
            'claimIfEligible': claimIfEligible,
          }),
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return Map<String, dynamic>.from(json.decode(resp.body));
    }
    return {
      'status': 'server_error',
      'code': resp.statusCode,
      'message': resp.body,
    };
  }

  Future<Map<String, dynamic>> redeemForBooking({
    required String bookingId,
    required String serviceType,
    required num bookingPrice,
  }) async {
    if (!isSupportedMobileDevice) {
      return {'status': 'unsupported_platform', 'discountAmount': 0};
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {'status': 'unauthenticated', 'discountAmount': 0};

    final idToken = await user.getIdToken();
    final resp = await http
        .post(
          Uri.parse('$_baseUrl/redeemWelcomeDiscount'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
          body: json.encode({
            'bookingId': bookingId,
            'serviceType': serviceType,
            'bookingPrice': bookingPrice,
          }),
        )
        .timeout(const Duration(seconds: 12));

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return Map<String, dynamic>.from(json.decode(resp.body));
    }
    return {'status': 'server_error', 'discountAmount': 0};
  }
}
