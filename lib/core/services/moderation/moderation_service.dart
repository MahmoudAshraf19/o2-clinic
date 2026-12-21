import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

enum ReportReason {
  spam,
  harassment,
  offensive,
  inappropriateMedical,
  fakeContent,
  other,
}

class BlockedUserEntry {
  final String docId;
  final String blockedUid;
  final String blockedName;
  final String blockedRole;
  final DateTime? createdAt;

  const BlockedUserEntry({
    required this.docId,
    required this.blockedUid,
    required this.blockedName,
    required this.blockedRole,
    this.createdAt,
  });
}

/// Centralized User-Generated Content (UGC) Moderation Service (Apple Guideline 1.2).
/// Supports reporting reviews/messages/users and blocking/unblocking users.
class ModerationService extends GetxService {
  ModerationService._();
  static final ModerationService instance = ModerationService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final RxSet<String> blockedUserIds = <String>{}.obs;
  final RxList<BlockedUserEntry> blockedUsers = <BlockedUserEntry>[].obs;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _blocksSub;
  String? _boundUid;

  void ensureInitialized() {
    if (_authSub != null) return;
    _bindUser(FirebaseAuth.instance.currentUser);
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_bindUser);
  }

  void _bindUser(User? user) {
    final uid = user?.uid;
    if (uid == _boundUid && _blocksSub != null) return;
    _boundUid = uid;
    _blocksSub?.cancel();
    _blocksSub = null;

    if (uid == null || uid.isEmpty || (user?.isAnonymous ?? true)) {
      blockedUserIds.clear();
      blockedUsers.clear();
      return;
    }

    _blocksSub = _db
        .collection('user_blocks')
        .where('blockerUid', isEqualTo: uid)
        .snapshots()
        .listen(
          (snap) {
            final ids = <String>{};
            final entries = <BlockedUserEntry>[];
            for (final doc in snap.docs) {
              final d = doc.data();
              final blockedUid = (d['blockedUid'] ?? '').toString().trim();
              if (blockedUid.isEmpty) continue;
              ids.add(blockedUid);
              entries.add(
                BlockedUserEntry(
                  docId: doc.id,
                  blockedUid: blockedUid,
                  blockedName: (d['blockedName'] ?? 'User').toString(),
                  blockedRole: (d['blockedRole'] ?? 'user').toString(),
                  createdAt: d['createdAt'] is Timestamp
                      ? (d['createdAt'] as Timestamp).toDate()
                      : null,
                ),
              );
            }
            blockedUserIds.assignAll(ids);
            blockedUsers.assignAll(entries);
          },
          onError: (e) {
            if (kDebugMode) debugPrint('[ModerationService] watch error: $e');
          },
        );
  }

  bool isBlocked(String targetUid) {
    ensureInitialized();
    return targetUid.isNotEmpty && blockedUserIds.contains(targetUid);
  }

  String _reasonCode(ReportReason r) {
    return switch (r) {
      ReportReason.spam => 'spam',
      ReportReason.harassment => 'harassment',
      ReportReason.offensive => 'offensive',
      ReportReason.inappropriateMedical => 'inappropriate_medical',
      ReportReason.fakeContent => 'fake_content',
      ReportReason.other => 'other',
    };
  }

  /// Submits a content/user report (deduplicated per reporter + targetContentId).
  Future<bool> submitReport({
    required String reportedUserUid,
    required String targetContentId,
    required String targetType,
    required String targetCollectionPath,
    required String contentPreview,
    required ReportReason reason,
    String description = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return false;

    final safeTarget = targetContentId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final reportDocId = '${user.uid}_${targetType}_$safeTarget';
    final ref = _db.collection('content_reports').doc(reportDocId);

    final existing = await ref.get();
    if (existing.exists) {
      return false; // Duplicate report prevented
    }

    await ref.set({
      'id': reportDocId,
      'reporterUid': user.uid,
      'reportedUserUid': reportedUserUid,
      'targetContentId': targetContentId,
      'targetType': targetType,
      'targetCollectionPath': targetCollectionPath,
      'contentPreview': contentPreview.trim().length > 300
          ? '${contentPreview.trim().substring(0, 300)}...'
          : contentPreview.trim(),
      'reason': _reasonCode(reason),
      'description': description.trim().length > 500
          ? description.trim().substring(0, 500)
          : description.trim(),
      'status': 'pending',
      'moderationAction': null,
      'reviewedAt': null,
      'reviewedBy': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  Future<void> blockUser({
    required String blockedUid,
    required String blockedName,
    String blockedRole = 'user',
    String reason = 'user_block',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || blockedUid.isEmpty) return;

    final docId = '${user.uid}_$blockedUid';
    await _db.collection('user_blocks').doc(docId).set({
      'blockerUid': user.uid,
      'blockedUid': blockedUid,
      'blockedName': blockedName,
      'blockedRole': blockedRole,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });
    blockedUserIds.add(blockedUid);
  }

  Future<void> unblockUser(String blockedUid) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous || blockedUid.isEmpty) return;

    final docId = '${user.uid}_$blockedUid';
    await _db.collection('user_blocks').doc(docId).delete();
    blockedUserIds.remove(blockedUid);
  }
}
