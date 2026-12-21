import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../../core/services/notification_service.dart';
import '../../../chat_support/data/models/chat_support_model.dart';
import '../../data/models/doctor_chat_model.dart';

class DoctorChatService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final _uuid = const Uuid();

  String _getChatRoomId(String patientId, String doctorId) {
    // Unique deterministic room ID between a patient and a doctor
    final List<String> ids = [patientId, doctorId];
    ids.sort();
    return '${ids[0]}_${ids[1]}';
  }

  Stream<List<DoctorChatRoom>> watchDoctorChatRooms(String doctorId) {
    return _db
        .collection('chat_doctors')
        .where('doctorId', isEqualTo: doctorId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => DoctorChatRoom.fromDoc(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<List<DoctorChatRoom>> watchPatientChatRooms(String patientId) {
    return _db
        .collection('chat_doctors')
        .where('customerId', isEqualTo: patientId)
        .snapshots()
        .map((snapshot) {
          final rooms = snapshot.docs
              .map((doc) => DoctorChatRoom.fromDoc(doc.id, doc.data()))
              .toList();
          rooms.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          return rooms;
        });
  }

  Stream<List<DoctorChatMessage>> watchMessages(
    String roomId, {
    int limit = 60,
  }) {
    return _db
        .collection('chat_doctors')
        .doc(roomId)
        .collection('thread')
        .orderBy('createdAt', descending: false)
        .limitToLast(limit)
        .snapshots(includeMetadataChanges: true)
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => DoctorChatMessage.fromMap(doc.data()))
              .toList(),
        );
  }

  Future<void> markRoomRead(String roomId, {required bool isDoctor}) async {
    try {
      await _db.collection('chat_doctors').doc(roomId).set({
        if (isDoctor) 'unreadByDoctor': 0 else 'unreadByPatient': 0,
      }, SetOptions(merge: true));
    } catch (e) {
      if (kDebugMode) debugPrint('[DoctorChat] markRoomRead error: $e');
    }
  }

  Future<void> setActiveInChat(
    String roomId, {
    required bool isDoctor,
    required bool active,
  }) async {
    try {
      await _db.collection('chat_doctors').doc(roomId).set({
        if (isDoctor) 'doctorActiveInChat': active else 'patientActiveInChat': active,
        if (isDoctor)
          'doctorActiveUpdatedAt': FieldValue.serverTimestamp()
        else
          'patientActiveUpdatedAt': FieldValue.serverTimestamp(),
        if (active && isDoctor) 'unreadByDoctor': 0,
        if (active && !isDoctor) 'unreadByPatient': 0,
      }, SetOptions(merge: true));
    } catch (e) {
      if (kDebugMode) debugPrint('[DoctorChat] setActiveInChat error: $e');
    }
  }

  String _inferContentType(String ext, ChatMessageKind kind) {
    final lower = ext.toLowerCase();
    if (lower == '.m4a' || lower == '.aac' || kind == ChatMessageKind.voice) {
      return 'audio/mp4';
    }
    if (lower == '.mp3') return 'audio/mpeg';
    if (lower == '.wav') return 'audio/wav';
    if (lower == '.png') return 'image/png';
    if (lower == '.webp') return 'image/webp';
    if (lower == '.jpg' || lower == '.jpeg' || kind == ChatMessageKind.image) {
      return 'image/jpeg';
    }
    if (lower == '.mp4' || lower == '.mov' || kind == ChatMessageKind.video) {
      return 'video/mp4';
    }
    if (lower == '.pdf') return 'application/pdf';
    return 'application/octet-stream';
  }

  Future<void> _ensureRoomExists({
    required String roomId,
    required String patientId,
    required String patientName,
    required String patientProfileImage,
    required String doctorId,
    required String doctorName,
    required String doctorProfileImage,
    required String lastMessage,
    required String lastMessageKind,
    required String lastSenderId,
  }) async {
    final docRef = _db.collection('chat_doctors').doc(roomId);

    await docRef.set({
      'patientId': patientId,
      'customerId': patientId,
      'customerName': patientName,
      'customerProfileImage': patientProfileImage,
      'doctorId': doctorId,
      'doctorName': doctorName,
      'doctorProfileImage': doctorProfileImage,
      'lastMessage': lastMessage,
      'lastMessageKind': lastMessageKind,
      'lastSenderId': lastSenderId,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    final docSnap = await docRef.get();
    final data = docSnap.data();
    if (data != null && !data.containsKey('createdAt')) {
      await docRef.update({'createdAt': FieldValue.serverTimestamp()});
    }
  }

  Future<void> sendTextMessage({
    required String patientId,
    required String patientName,
    required String patientProfileImage,
    required String doctorId,
    required String doctorName,
    required String doctorProfileImage,
    required String senderId,
    required String receiverId,
    required String text,
    required String senderNameForNotification,
    required String screenForNotification,
  }) async {
    final roomId = _getChatRoomId(patientId, doctorId);
    final msgId = _uuid.v4();

    final msg = DoctorChatMessage(
      id: msgId,
      message: text,
      kind: ChatMessageKind.text,
      receiverId: receiverId,
      senderId: senderId,
      createdAt: DateTime.now(),
    );

    final msgMap = msg.toMap()
      ..['createdAt'] = FieldValue.serverTimestamp()
      ..['senderRole'] = senderId == patientId ? 'patient' : 'doctor';

    // Single atomic WriteBatch (room metadata + message): eliminates redundant get()+update()
    final batch = _db.batch();
    final roomRef = _db.collection('chat_doctors').doc(roomId);
    batch.set(roomRef, {
      'patientId': patientId,
      'customerId': patientId,
      'customerName': patientName,
      'customerProfileImage': patientProfileImage,
      'doctorId': doctorId,
      'doctorName': doctorName,
      'doctorProfileImage': doctorProfileImage,
      'lastMessage': text,
      'lastMessageKind': 'text',
      'lastSenderId': senderId,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    batch.set(roomRef.collection('thread').doc(msgId), msgMap);
    await batch.commit();
    // Notification (grouped 1 per chat + suppressed if recipient is in chat)
    // is created authoritatively by Cloud Function `onDoctorChatMessageCreated`.
  }

  Future<void> sendAttachmentMessage({
    required String patientId,
    required String patientName,
    required String patientProfileImage,
    required String doctorId,
    required String doctorName,
    required String doctorProfileImage,
    required String senderId,
    required String receiverId,
    required String localPath,
    required ChatMessageKind kind,
    String? fileName,
    String? caption,
    int? durationMs,
    Uint8List? bytes,
    required String senderNameForNotification,
    required String screenForNotification,
  }) async {
    final roomId = _getChatRoomId(patientId, doctorId);
    final msgId = _uuid.v4();
    final ext = p.extension(localPath).isNotEmpty
        ? p.extension(localPath)
        : (kind == ChatMessageKind.voice
            ? '.m4a'
            : kind == ChatMessageKind.image
                ? '.jpg'
                : kind == ChatMessageKind.video
                    ? '.mp4'
                    : '.bin');
    final rawBase = p.basename(fileName ?? 'media$ext');
    final safeBase = rawBase.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    // Unique storage filename prevents overwriting previous voice notes (e.g. voice_note.m4a)
    final uniqueName =
        '${DateTime.now().millisecondsSinceEpoch}_${msgId.substring(0, 8)}_$safeBase';
    final storageRef = _storage
        .ref()
        .child('chat_doctors')
        .child(roomId)
        .child(uniqueName);
    final metadata = SettableMetadata(
      contentType: _inferContentType(ext, kind),
    );

    UploadTask uploadTask;
    if (kIsWeb && bytes != null) {
      uploadTask = storageRef.putData(bytes, metadata);
    } else {
      uploadTask = storageRef.putFile(File(localPath), metadata);
    }

    final snapshot = await uploadTask;
    final downloadUrl = await snapshot.ref.getDownloadURL();

    final attachment = ChatAttachment(
      url: downloadUrl,
      fileName: fileName,
      durationMs: durationMs,
    );

    final msg = DoctorChatMessage(
      id: msgId,
      message: caption ?? '',
      kind: kind,
      receiverId: receiverId,
      senderId: senderId,
      createdAt: DateTime.now(),
      attachment: attachment,
    );

    final msgMap = msg.toMap()
      ..['createdAt'] = FieldValue.serverTimestamp()
      ..['senderRole'] = senderId == patientId ? 'patient' : 'doctor';

    // Single atomic WriteBatch (room metadata + attachment message): 0 extra reads
    final batch = _db.batch();
    final roomRef = _db.collection('chat_doctors').doc(roomId);
    batch.set(roomRef, {
      'patientId': patientId,
      'customerId': patientId,
      'customerName': patientName,
      'customerProfileImage': patientProfileImage,
      'doctorId': doctorId,
      'doctorName': doctorName,
      'doctorProfileImage': doctorProfileImage,
      'lastMessage': caption ?? '__ATTACHMENT_MESSAGE__',
      'lastMessageKind': kind.name,
      'lastSenderId': senderId,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    batch.set(roomRef.collection('thread').doc(msgId), msgMap);
    await batch.commit();
    // Notification (grouped 1 per chat + suppressed if recipient is in chat)
    // is created authoritatively by Cloud Function `onDoctorChatMessageCreated`.
  }
}
