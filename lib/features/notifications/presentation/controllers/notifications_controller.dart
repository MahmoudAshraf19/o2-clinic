import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import '../../data/models/notification_model.dart';
import '../../data/services/notifications_firestore_service.dart';

class NotificationsController extends GetxController {
  final NotificationsFirestoreService _service =
      NotificationsFirestoreService();
  final RxList<NotificationModel> notifications = <NotificationModel>[].obs;
  final RxBool isLoading = true.obs;
  final RxString errorMessage = ''.obs;
  StreamSubscription? _sub;
  String? _activeUid;

  StreamSubscription? _authSub;

  @override
  void onInit() {
    super.onInit();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      _listenToNotifications(user?.uid);
    });
  }

  void retry() {
    _activeUid = null;
    _listenToNotifications(FirebaseAuth.instance.currentUser?.uid);
  }

  void _listenToNotifications(String? uid) {
    if (_activeUid == uid && _sub != null) return;
    _activeUid = uid;
    _sub?.cancel();
    _sub = null;
    errorMessage.value = '';
    if (uid != null && uid.isNotEmpty) {
      isLoading.value = true;
      _sub = _service.watchUserNotifications(uid).listen(
        (data) {
          notifications.value = _deduplicateChatNotifications(data);
          isLoading.value = false;
          errorMessage.value = '';
        },
        onError: (Object err) {
          isLoading.value = false;
          errorMessage.value = 'Unable to load notifications.';
        },
      );
    } else {
      notifications.clear();
      isLoading.value = false;
    }
  }

  /// Ensures at most ONE notification per chat room is shown in the dropdown
  /// and notifications screen (keeping the newest entry per chatRoomId).
  List<NotificationModel> _deduplicateChatNotifications(
    List<NotificationModel> raw,
  ) {
    final seenChatKeys = <String>{};
    final result = <NotificationModel>[];

    for (final item in raw) {
      if (item.type == 'message') {
        final roomId = item.data['chatRoomId']?.toString().trim() ?? '';
        final screen = item.data['screen']?.toString().trim() ?? '';
        final key = roomId.isNotEmpty
            ? 'chat_$roomId'
            : (screen == 'chat' || screen == 'support_chat'
                  ? 'chat_support'
                  : '');
        if (key.isNotEmpty) {
          if (seenChatKeys.contains(key)) continue;
          seenChatKeys.add(key);
        }
      }
      result.add(item);
    }
    return result;
  }

  @override
  void onClose() {
    _authSub?.cancel();
    _sub?.cancel();
    super.onClose();
  }

  int get unreadCount {
    return notifications.where((n) => !n.isRead).length;
  }

  List<NotificationModel> get latestFive {
    return notifications.take(5).toList();
  }

  void markAsRead(String id) {
    _service.markAsRead(id);
  }

  void markAllAsRead() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && uid.isNotEmpty) {
      _service.markAllAsRead(uid);
    }
  }

  // Helper for UI grouping
  List<NotificationModel> get newNotifications =>
      notifications.where((n) => !n.isRead).toList();

  List<NotificationModel> get todayNotifications {
    final now = DateTime.now();
    return notifications.where((n) {
      if (!n.isRead) return false;
      return n.createdAt.year == now.year &&
          n.createdAt.month == now.month &&
          n.createdAt.day == now.day;
    }).toList();
  }

  List<NotificationModel> get yesterdayNotifications {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return notifications.where((n) {
      if (!n.isRead) return false;
      return n.createdAt.year == yesterday.year &&
          n.createdAt.month == yesterday.month &&
          n.createdAt.day == yesterday.day;
    }).toList();
  }

  List<NotificationModel> get earlierNotifications {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final startOfYesterday = DateTime(
      yesterday.year,
      yesterday.month,
      yesterday.day,
    );
    return notifications.where((n) {
      if (!n.isRead) return false;
      return n.createdAt.isBefore(startOfYesterday);
    }).toList();
  }
}
