import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../data/models/notification_model.dart';

class NotificationsFirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const int _maxStreamLimit = 50;
  static const int _batchChunkSize = 400;

  Stream<List<NotificationModel>> watchUserNotifications(String userId) {
    return _firestore
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(_maxStreamLimit)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => NotificationModel.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  Future<void> markAsRead(String notificationId) async {
    try {
      await _firestore.collection('notifications').doc(notificationId).update({
        'status.read': true,
        'status.readAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      if (kDebugMode) debugPrint('[Notifications] markAsRead error: $e');
    }
  }

  Future<void> markAllAsRead(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .where('status.read', isEqualTo: false)
          .limit(500)
          .get();

      final docs = snapshot.docs;
      for (int i = 0; i < docs.length; i += _batchChunkSize) {
        final end = (i + _batchChunkSize < docs.length)
            ? i + _batchChunkSize
            : docs.length;
        final batch = _firestore.batch();
        for (int j = i; j < end; j++) {
          batch.update(docs[j].reference, {
            'status.read': true,
            'status.readAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[Notifications] markAllAsRead error: $e');
    }
  }
}
