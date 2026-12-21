import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:o2_clinic/core/localization/locale_controller.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'notification_router.dart';

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  Map<String, dynamic>? pendingInitialNotification;
  bool _initialized = false;

  /// Tracks the chat room the user is currently viewing so incoming
  /// notifications for that exact chat are suppressed in the foreground.
  String? activeChatRoomId;

  // ─── Stable ID generation from bookingId ─────────────────────────────────
  // djb2-inspired hash -> positive 31-bit int.
  // 12h reminder = even, 3h reminder = odd (avoids ID collisions).
  static int _stableId(String bookingId, {bool is12h = true}) {
    int hash = 5381;
    for (final c in bookingId.codeUnits) {
      hash = ((hash << 5) + hash + c) & 0x7FFFFFFF;
    }
    return is12h ? (hash & 0x7FFFFFFE) : (hash | 1) & 0x7FFFFFFF;
  }

  /// ================= INIT =================
  /// Initializes local notifications & FCM listeners without prompting the OS
  /// permission dialog during Splash. Call [requestPermission] after onboarding/login.
  Future<void> init() async {
    if (kIsWeb || _initialized) return;
    _initialized = true;

    tz.initializeTimeZones();
    await _checkInitialMessage();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Let _listenForegroundMessages() handle foreground banners via
      // flutter_local_notifications so active-chat & account isolation filters
      // apply identically on iOS and Android without duplicate banners.
      await _fcm.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: true,
        sound: false,
      );
    }
    await _initLocalNotifications();
    await _listenForegroundMessages();
    _handleBackgroundTap();
  }

  /// ================= PERMISSION =================
  Future<NotificationSettings> requestPermission() async {
    return _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
  }

  Future<NotificationSettings> getPermissionStatus() async {
    return _fcm.getNotificationSettings();
  }

  /// ================= TOKEN =================
  Future<String?> getToken() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Wait briefly for APNs token before requesting FCM token on iOS
      String? apnsToken = await _fcm.getAPNSToken();
      if (apnsToken == null) {
        await Future<void>.delayed(const Duration(seconds: 2));
        apnsToken = await _fcm.getAPNSToken();
      }
      if (apnsToken == null) {
        if (kDebugMode) {
          debugPrint('[NotificationService] APNs token not ready yet on iOS.');
        }
        return null;
      }
    }
    return await _fcm.getToken();
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings(
      '@drawable/ic_notification',
    );
    const iosInit = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    await _local.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        if (details.payload != null && details.payload!.isNotEmpty) {
          try {
            final data = json.decode(details.payload!);
            NotificationRouter.handleNotificationTap(data);
          } catch (e) {
            debugPrint('Failed to parse local notification payload: $e');
            NotificationRouter.handleNotificationTap({});
          }
        } else {
          NotificationRouter.handleNotificationTap({});
        }
      },
    );

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidPlugin = _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      const mainChannel = AndroidNotificationChannel(
        'custom_sound_channel_1',
        'Main Notifications',
        description: 'Notifications with custom sounds',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('notification'),
      );

      const reminderChannel = AndroidNotificationChannel(
        'reminder_channel',
        'Appointment Reminders',
        description: 'Local reminders for upcoming appointments',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('notification'),
        enableVibration: true,
      );

      await androidPlugin?.createNotificationChannel(mainChannel);
      await androidPlugin?.createNotificationChannel(reminderChannel);
    }
  }

  // ─── Show immediate notification ─────────────────────────────────────────
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'custom_sound_channel_1',
      'Main Notifications',
      channelDescription: 'Notifications with custom sounds',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      sound: const RawResourceAndroidNotificationSound('notification'),
      styleInformation: BigTextStyleInformation(body),
      icon: '@drawable/ic_notification',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'notification.caf',
    );

    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    try {
      await _local.show(
        id,
        title,
        body,
        NotificationDetails(android: androidDetails, iOS: iosDetails),
        payload: payload,
      );
    } catch (_) {
      // Fallback to default OS sound if custom sound fails
      await _local.show(
        id,
        title,
        body,
        NotificationDetails(
          android: androidDetails,
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: payload,
      );
    }
  }

  // ─── Reminder notification details ───────────────────────────────────────
  static const _reminderAndroid = AndroidNotificationDetails(
    'reminder_channel',
    'Appointment Reminders',
    channelDescription: 'Local reminders for upcoming appointments',
    importance: Importance.max,
    priority: Priority.high,
    playSound: true,
    sound: RawResourceAndroidNotificationSound('notification'),
    icon: '@drawable/ic_notification',
  );

  static const _reminderIos = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
    sound: 'notification.caf',
  );

  static const _reminderDetails = NotificationDetails(
    android: _reminderAndroid,
    iOS: _reminderIos,
  );

  // ─── Localised reminder strings ───────────────────────────────────────────
  static Map<String, String> _reminderStrings(String langCode) {
    switch (langCode) {
      case 'ar':
        return {
          'title12h':
              '\u062a\u0630\u0643\u064a\u0631 \u0628\u0627\u0644\u0645\u0648\u0639\u062f \ud83d\udcc5',
          'body12h':
              '\u0645\u0648\u0639\u062f\u0643 \u063a\u062f\u0627\u064b. \u0644\u0627 \u062a\u0646\u0633\u064e \u0627\u0644\u062d\u0636\u0648\u0631 \u0641\u064a \u0627\u0644\u0648\u0642\u062a \u0627\u0644\u0645\u062d\u062f\u062f.',
          'title3h':
              '\u0645\u0648\u0639\u062f\u0643 \u0642\u0631\u064a\u0628 \u23f0',
          'body3h':
              '\u0645\u0648\u0639\u062f\u0643 \u062e\u0644\u0627\u0644 3 \u0633\u0627\u0639\u0627\u062a. \u0628\u0631\u062c\u0627\u0621 \u0627\u0644\u0627\u0633\u062a\u0639\u062f\u0627\u062f.',
        };
      case 'he':
        return {
          'title12h':
              '\u05ea\u05d6\u05db\u05d5\u05e8\u05ea \u05ea\u05d5\u05e8 \ud83d\udcc5',
          'body12h':
              '\u05d4\u05ea\u05d5\u05e8 \u05e9\u05dc\u05da \u05de\u05d7\u05e8. \u05d0\u05dc \u05ea\u05e9\u05db\u05d7 \u05dc\u05d4\u05d2\u05d9\u05e2 \u05d1\u05d6\u05de\u05df.',
          'title3h': '\u05ea\u05d5\u05e8 \u05e7\u05e8\u05d5\u05d1 \u23f0',
          'body3h':
              '\u05d4\u05ea\u05d5\u05e8 \u05e9\u05dc\u05da \u05d1\u05e2\u05d5\u05d3 3 \u05e9\u05e2\u05d5\u05ea. \u05d0\u05e0\u05d0 \u05d4\u05ea\u05db\u05d5\u05e0\u05df.',
        };
      default: // 'en'
        return {
          'title12h': 'Appointment Reminder \ud83d\udcc5',
          'body12h':
              "Your appointment is tomorrow. Don't forget to attend on time.",
          'title3h': 'Upcoming Appointment \u23f0',
          'body3h': 'Your appointment is in 3 hours. Please be ready.',
        };
    }
  }

  Future<void> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails details,
    String? payload,
  }) async {
    try {
      await _local.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
    } on PlatformException catch (e) {
      if (e.code == 'exact_alarms_not_permitted') {
        await _local.zonedSchedule(
          id,
          title,
          body,
          scheduledDate,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: payload,
        );
      } else {
        rethrow;
      }
    }
  }

  /// ── Schedule both 12h and 3h reminders for a booking ─────────────────────
  ///
  /// • Works **offline** once scheduled on device.
  /// • Idempotent — same bookingId always produces same device notification IDs.
  /// • If [userId] is provided, also saves to Firestore so the reminder appears
  ///   in the notifications screen and AppBar dropdown for all 3 languages.
  Future<void> scheduleAppointmentReminders({
    required String bookingId,
    required DateTime appointmentDate,
    required String langCode,
    String? userId,
  }) async {
    if (kIsWeb) return;

    final now = DateTime.now();
    final strings = _reminderStrings(langCode);

    // 12-hour reminder
    final time12h = appointmentDate.subtract(const Duration(hours: 12));
    if (time12h.isAfter(now)) {
      try {
        await _zonedScheduleWithFallback(
          id: _stableId(bookingId, is12h: true),
          title: strings['title12h']!,
          body: strings['body12h']!,
          scheduledDate: tz.TZDateTime.from(time12h, tz.local),
          details: _reminderDetails,
          payload: json.encode({
            'bookingId': bookingId,
            'screen': 'booking_details',
          }),
        );
        debugPrint('12h reminder scheduled for $bookingId at $time12h');
      } catch (e) {
        debugPrint('Could not schedule 12h reminder: $e');
      }
    }

    // 3-hour reminder
    final time3h = appointmentDate.subtract(const Duration(hours: 3));
    if (time3h.isAfter(now)) {
      try {
        await _zonedScheduleWithFallback(
          id: _stableId(bookingId, is12h: false),
          title: strings['title3h']!,
          body: strings['body3h']!,
          scheduledDate: tz.TZDateTime.from(time3h, tz.local),
          details: _reminderDetails,
          payload: json.encode({
            'bookingId': bookingId,
            'screen': 'booking_details',
          }),
        );
        debugPrint('3h reminder scheduled for $bookingId at $time3h');
      } catch (e) {
        debugPrint('Could not schedule 3h reminder: $e');
      }
    }

    // Note: We no longer save local reminders to Firestore to prevent duplicates.
    // The Cloud Functions (sendAppointmentReminders) will generate the push
    // notifications 12h/24h before the appointment which will appear in the UI.
  }

  /// ── Schedule 30-minute reminder for Doctor (Online Consultation) ─────────────
  Future<void> scheduleDoctorOnlineReminder({
    required String bookingId,
    required DateTime appointmentDate,
    required String langCode,
  }) async {
    if (kIsWeb) return;

    final now = DateTime.now();
    final time30m = appointmentDate.subtract(const Duration(minutes: 30));

    if (time30m.isAfter(now)) {
      String title;
      String body;
      if (langCode == 'ar') {
        title = 'موعد استشارة أونلاين قريب ⏱️';
        body = 'تذكير: موعد الكشف الأونلاين يبدأ بعد 30 دقيقة.';
      } else if (langCode == 'he') {
        title = 'ייעוץ מקוון מתקרב ⏱️';
        body = 'תזכורת: הייעוץ המקוון שלך מתחיל בעוד 30 דקות.';
      } else {
        title = 'Upcoming Online Consultation ⏱️';
        body = 'Reminder: Your online consultation starts in 30 minutes.';
      }

      try {
        await _zonedScheduleWithFallback(
          id: _stableId(bookingId, is12h: false) +
              1000, // Avoid collision with patient's 3h reminder
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(time30m, tz.local),
          details: _reminderDetails,
          payload: json.encode({
            'bookingId': bookingId,
            'screen': 'booking_details',
          }),
        );
        debugPrint(
          'Doctor 30m online reminder scheduled for $bookingId at $time30m',
        );
      } catch (e) {
        debugPrint('Could not schedule doctor 30m online reminder: $e');
      }
    }
  }

  /// ── Cancel all reminders for a booking (cancelled / completed) ────────────
  Future<void> cancelAppointmentReminders(String bookingId) async {
    if (kIsWeb) return;
    try {
      await _local.cancel(_stableId(bookingId, is12h: true));
      await _local.cancel(_stableId(bookingId, is12h: false));
      debugPrint('Reminders cancelled for booking $bookingId');
    } catch (e) {
      debugPrint('Could not cancel reminders for $bookingId: $e');
    }
  }

  /// ── Legacy single-reminder helper (kept for backward compatibility) ───────
  Future<void> scheduleLocalReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    if (kIsWeb) return;

    final reminderTime = scheduledDate.subtract(const Duration(hours: 3));
    if (reminderTime.isAfter(DateTime.now())) {
      await _zonedScheduleWithFallback(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(reminderTime, tz.local),
        details: _reminderDetails,
        payload: payload,
      );
    }
  }

  /// ================= SAVE TO FIRESTORE =================
  /// Saves the notification to Firestore (also triggers Cloud Function FCM push).
  Future<void> saveNotification({
    required String userId,
    required String type,
    required Map<String, String> title,
    required Map<String, String> body,
    Map<String, dynamic>? data,
    String priority = 'high',
    Map<String, dynamic>? schedule,
  }) async {
    try {
      final docRef = _firestore.collection('notifications').doc();

      final Map<String, dynamic> notificationData = {
        'id': docRef.id,
        'userId': userId,
        'type': type,
        'title': title,
        'body': body,
        'data': data ?? {},
        'sound': 'notification.mp3',
        'priority': priority,
        'status': {'read': false, 'readAt': null},
        'createdAt': FieldValue.serverTimestamp(),
      };

      if (schedule != null) {
        notificationData['schedule'] = schedule;
      }

      await docRef.set(notificationData);
    } catch (e) {
      debugPrint('Error saving notification: $e');
    }
  }

  /// Helper to send booking notification (all 3 languages)
  Future<void> sendBookingNotification({
    required String userId,
    required String bookingId,
    required String screen,
    bool isReminder = false,
  }) async {
    await saveNotification(
      userId: userId,
      type: isReminder ? 'reminder' : 'booking',
      title: {
        'en': isReminder
            ? 'Upcoming Appointment \u23f0'
            : 'Booking Confirmed \u2705',
        'ar': isReminder
            ? '\u0645\u0648\u0639\u062f\u0643 \u0642\u0631\u064a\u0628 \u23f0'
            : '\u062a\u0645 \u062a\u0623\u0643\u064a\u062f \u0627\u0644\u062d\u062c\u0632 \u2705',
        'he': isReminder
            ? '\u05ea\u05d5\u05e8 \u05e7\u05e8\u05d5\u05d1 \u23f0'
            : '\u05d4\u05d6\u05de\u05e0\u05ea\u05da \u05d0\u05d5\u05e9\u05e8\u05d4 \u2705',
      },
      body: {
        'en': isReminder
            ? 'Your appointment is in 3 hours. Please be ready.'
            : 'Your appointment has been successfully booked.',
        'ar': isReminder
            ? '\u0645\u0648\u0639\u062f\u0643 \u062e\u0644\u0627\u0644 3 \u0633\u0627\u0639\u0627\u062a. \u0628\u0631\u062c\u0627\u0621 \u0627\u0644\u0627\u0633\u062a\u0639\u062f\u0627\u062f.'
            : '\u062a\u0645 \u062d\u062c\u0632 \u0645\u0648\u0639\u062f\u0643 \u0628\u0646\u062c\u0627\u062d.',
        'he': isReminder
            ? '\u05d4\u05ea\u05d5\u05e8 \u05e9\u05dc\u05da \u05d1\u05e2\u05d5\u05d3 3 \u05e9\u05e2\u05d5\u05ea. \u05d0\u05e0\u05d0 \u05d4\u05ea\u05db\u05d5\u05e0\u05df.'
            : '\u05d4\u05ea\u05d5\u05e8 \u05e9\u05dc\u05da \u05e0\u05e7\u05d1\u05e2 \u05d1\u05d4\u05e6\u05dc\u05d7\u05d4.',
      },
      data: {'bookingId': bookingId, 'screen': screen},
    );
  }

  /// Helper to send payment notification (all 3 languages)
  Future<void> sendPaymentNotification({
    required String userId,
    required String bookingId,
    required bool success,
  }) async {
    await saveNotification(
      userId: userId,
      type: 'payment',
      title: {
        'en': success
            ? 'Payment Successful \ud83d\udcb3'
            : 'Payment Failed \u274c',
        'ar': success
            ? '\u062a\u0645 \u0627\u0644\u062f\u0641\u0639 \u0628\u0646\u062c\u0627\u062d \ud83d\udcb3'
            : '\u0641\u0634\u0644 \u0627\u0644\u062f\u0641\u0639 \u274c',
        'he': success
            ? '\u05ea\u05e9\u05dc\u05d5\u05dd \u05e0\u05e7\u05dc\u05d8 \ud83d\udcb3'
            : '\u05d4\u05ea\u05e9\u05dc\u05d5\u05dd \u05e0\u05db\u05e9\u05dc \u274c',
      },
      body: {
        'en': success
            ? 'Your payment has been completed successfully.'
            : "We couldn't process your payment. Please try again.",
        'ar': success
            ? '\u062a\u0645\u062a \u0639\u0645\u0644\u064a\u0629 \u0627\u0644\u062f\u0641\u0639 \u0628\u0646\u062c\u0627\u062d.'
            : '\u0644\u0645 \u0646\u062a\u0645\u0643\u0646 \u0645\u0646 \u0645\u0639\u0627\u0644\u062c\u0629 \u0627\u0644\u062f\u0641\u0639. \u062d\u0627\u0648\u0644 \u0645\u0631\u0629 \u0623\u062e\u0631\u0649.',
        'he': success
            ? '\u05d4\u05ea\u05e9\u05dc\u05d5\u05dd \u05d4\u05d5\u05e9\u05dc\u05dd \u05d1\u05d4\u05e6\u05dc\u05d7\u05d4.'
            : '\u05dc\u05d0 \u05d9\u05db\u05dc\u05e0\u05d5 \u05dc\u05e2\u05d1\u05d3 \u05d0\u05ea \u05d4\u05ea\u05e9\u05dc\u05d5\u05dd. \u05e0\u05d0 \u05e0\u05e1\u05d4 \u05e9\u05e0\u05d9\u05ea.',
      },
      data: {
        'bookingId': bookingId,
        'screen': success ? 'receipt' : 'payment_retry',
      },
    );
  }

  /// Helper to send chat message notification (all 3 languages)
  Future<void> sendChatMessageNotification({
    required String userId,
    required String chatRoomId,
    required String messageId,
    String? senderName,
    String? doctorId,
    String screen = 'chat',
  }) async {
    final sender = senderName ?? 'O2 Clinic';
    await saveNotification(
      userId: userId,
      type: 'message',
      title: {
        'en': 'New Message \ud83d\udcac',
        'ar':
            '\u0631\u0633\u0627\u0644\u0629 \u062c\u062f\u064a\u062f\u0629 \ud83d\udcac',
        'he':
            '\u05d4\u05d5\u05d3\u05e2\u05d4 \u05d7\u05d3\u05e9\u05d4 \ud83d\udcac',
      },
      body: {
        'en': 'You have a new message from $sender.',
        'ar':
            '\u0644\u062f\u064a\u0643 \u0631\u0633\u0627\u0644\u0629 \u062c\u062f\u064a\u062f\u0629 \u0645\u0646 $sender.',
        'he':
            '\u05d9\u05e9 \u05dc\u05da \u05d4\u05d5\u05d3\u05e2\u05d4 \u05d7\u05d3\u05e9\u05d4 \u05de\u05d0\u05ea $sender.',
      },
      data: {
        'chatRoomId': chatRoomId,
        'messageId': messageId,
        'screen': screen,
        'doctorId': ?doctorId,
      },
      priority: 'normal',
    );
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      await _firestore.collection('notifications').doc(notificationId).update({
        'status.read': true,
        'status.readAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }

  /// Marks a grouped per-chat notification as read when the user opens that chat.
  Future<void> markChatNotificationRead(String notificationDocId) async {
    if (notificationDocId.isEmpty) return;
    try {
      await _firestore
          .collection('notifications')
          .doc(notificationDocId)
          .update({
            'status.read': true,
            'status.readAt': FieldValue.serverTimestamp(),
          });
    } catch (_) {
      // Document may not exist yet — safe to ignore.
    }
  }

  bool _isNotificationForActiveChat(Map<String, dynamic> data) {
    final active = activeChatRoomId;
    if (active == null || active.isEmpty) return false;

    final incomingRoomId = data['chatRoomId']?.toString().trim() ?? '';
    if (incomingRoomId.isNotEmpty && incomingRoomId == active) {
      return true;
    }

    final screen = data['screen']?.toString().trim() ?? '';
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if ((screen == 'chat' || screen == 'support_chat') &&
        uid.isNotEmpty &&
        active == 'support_$uid') {
      return true;
    }

    return false;
  }

  /// Cancels all local displayed and scheduled appointment notifications
  /// (invoked on logout so Account A's scheduled reminders never fire after logout).
  Future<void> cancelAllLocalNotifications() async {
    if (kIsWeb) return;
    try {
      await _local.cancelAll();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[NotificationService] cancelAllLocalNotifications error: $e');
      }
    }
  }

  /// Ensures an account-specific notification is NEVER displayed or routed
  /// if the user is logged out or logged into a different account.
  bool _isNotificationForCurrentAccount(Map<String, dynamic> data) {
    final targetUid = data['targetUserId']?.toString().trim();
    if (targetUid == null || targetUid.isEmpty || targetUid == 'all') {
      return true;
    }
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.isAnonymous) {
      return false;
    }
    return currentUser.uid == targetUid;
  }

  /// ================= FOREGROUND FCM =================
  Future<void> _listenForegroundMessages() async {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notification = message.notification;
      final data = message.data;

      if (!_isNotificationForCurrentAccount(data)) {
        if (kDebugMode) {
          debugPrint('[NotificationService] Dropped foreground notification for non-active account.');
        }
        return;
      }

      if (_isNotificationForActiveChat(data)) {
        if (kDebugMode) {
          debugPrint('[NotificationService] Suppressed foreground notification for active chat ($activeChatRoomId).');
        }
        return;
      }

      final langCode = Get.isRegistered<LocaleController>()
          ? Get.find<LocaleController>().currentLanguageCode
          : (Get.locale?.languageCode ?? 'en');
      String title = notification?.title ?? '';
      String body = notification?.body ?? '';

      if (data.containsKey('title_$langCode') &&
          data['title_$langCode']!.isNotEmpty) {
        title = data['title_$langCode']!;
      }
      if (data.containsKey('body_$langCode') &&
          data['body_$langCode']!.isNotEmpty) {
        body = data['body_$langCode']!;
      }

      if (title.isNotEmpty || body.isNotEmpty) {
        showNotification(title: title, body: body, payload: json.encode(data));
      }
    });
  }

  void _handleBackgroundTap() {
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      if (!_isNotificationForCurrentAccount(message.data)) return;
      NotificationRouter.handleNotificationTap(message.data);
    });
  }

  Future<void> _checkInitialMessage() async {
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null &&
        _isNotificationForCurrentAccount(initialMessage.data)) {
      pendingInitialNotification = initialMessage.data;
    }
  }
}
