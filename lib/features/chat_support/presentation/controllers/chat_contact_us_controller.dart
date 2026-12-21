import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../data/models/chat_support_model.dart';
import '../../data/services/chat_support_service.dart';
import '../../../chat_doctors/data/models/doctor_chat_model.dart';
import '../../../chat_doctors/data/services/doctor_chat_service.dart';

class ChatContactUsController extends GetxController {
  ChatContactUsController(this.service);

  final SupportChatService service;
  final DoctorChatService doctorChatService = DoctorChatService();

  final Rx<SupportConversationSummary?> summary =
      Rx<SupportConversationSummary?>(null);
  final RxList<DoctorChatRoom> doctorChatRooms = <DoctorChatRoom>[].obs;
  final RxBool isLoading = true.obs;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<SupportConversationSummary>? _sub;
  StreamSubscription<List<DoctorChatRoom>>? _doctorSub;
  String? _boundUid;

  @override
  void onInit() {
    super.onInit();
    _bindForUser(FirebaseAuth.instance.currentUser);
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_bindForUser);
  }

  Future<void> _bindForUser(User? user) async {
    final uid = user?.uid;
    if (uid != null && uid == _boundUid) return;
    _boundUid = uid;

    await _sub?.cancel();
    await _doctorSub?.cancel();
    _sub = null;
    _doctorSub = null;

    if (user == null) {
      summary.value = const SupportConversationSummary(
        uid: '',
        title: 'O2 Clinic',
        avatarPath: 'assets/images/logos/logo.png',
        lastMessage: '',
        lastMessageKind: 'text',
        lastMessageAt: null,
        unreadCount: 0,
      );
      doctorChatRooms.clear();
      isLoading.value = false;
      return;
    }

    isLoading.value = true;

    try {
      await service.ensureConversation(user.uid);
    } catch (e) {
      if (kDebugMode) debugPrint('[ContactUs] ensureConversation error: $e');
    }

    _sub = service.watchSummary(user.uid).listen(
      (value) {
        summary.value = value;
        isLoading.value = false;
      },
      onError: (e) {
        if (kDebugMode) debugPrint('[ContactUs] watchSummary error: $e');
        isLoading.value = false;
      },
    );

    _doctorSub = doctorChatService.watchPatientChatRooms(user.uid).listen(
      (rooms) {
        doctorChatRooms.assignAll(rooms);
      },
      onError: (e) {
        if (kDebugMode) debugPrint('[ContactUs] watchPatientChatRooms error: $e');
      },
    );
  }

  @override
  void onClose() {
    _authSub?.cancel();
    _sub?.cancel();
    _doctorSub?.cancel();
    super.onClose();
  }
}
