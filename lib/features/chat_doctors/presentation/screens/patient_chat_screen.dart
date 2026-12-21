import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/services/moderation/moderation_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/moderation_dialogs.dart';
import '../../../chat_support/presentation/screens/chat_room_screen.dart';
import '../../../chat_support/presentation/widgets/o2_chat_app_bar.dart';
import '../../../chat_support/presentation/widgets/support_chat_widgets.dart'; // Reuse composer and bubbles
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import '../../../doctors/presentation/screens/all_doctor_profile_page.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../presentation/controllers/patient_chat_controller.dart';
import '../../data/services/doctor_chat_service.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class PatientChatScreen extends StatelessWidget {
  final DoctorModel doctor;

  const PatientChatScreen({super.key, required this.doctor});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(
      PatientChatController(DoctorChatService(), doctor),
      tag: doctor.id,
    );

    final lang = Localizations.localeOf(context).languageCode;
    final accent = AppColors.primaryAccentOf(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2ChatAppBar(
        title: doctor.name(lang),
        subtitle: doctor.title(lang),
        imageUrl: doctor.image,
        fallbackIcon: Icons.medical_services_rounded,
        actions: [
          Obx(() {
            final isBlocked = ModerationService.instance.isBlocked(doctor.id);
            return PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                color: AppColors.textPrimaryOf(context),
              ),
              onSelected: (val) async {
                if (val == 'report') {
                  await ModerationDialogs.showReportSheet(
                    context,
                    reportedUserUid: doctor.id,
                    targetContentId: controller.roomId,
                    targetType: 'chat_user',
                    targetCollectionPath: 'chat_doctors/${controller.roomId}',
                    contentPreview: doctor.name(lang),
                  );
                } else if (val == 'block') {
                  if (isBlocked) {
                    await ModerationService.instance.unblockUser(doctor.id);
                  } else {
                    await ModerationDialogs.confirmBlockUser(
                      context,
                      blockedUid: doctor.id,
                      blockedName: doctor.name(lang),
                      blockedRole: 'doctor',
                    );
                  }
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'report',
                  child: Text(lang == 'ar' ? 'إبلاغ' : 'Report'),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: Text(
                    isBlocked
                        ? (lang == 'ar' ? 'إلغاء الحظر' : 'Unblock')
                        : (lang == 'ar' ? 'حظر الطبيب' : 'Block'),
                  ),
                ),
              ],
            );
          }),
        ],
        onTapHeader: () async {
          Get.dialog(
            Center(child: CommonLoadingIndicator(color: accent)),
            barrierDismissible: false,
          );
          try {
            final doc = await FirebaseFirestore.instance
                .collection('Doctors')
                .doc(doctor.id)
                .get();
            Get.back();
            if (doc.exists && doc.data() != null) {
              final fsDoctor = DoctorModel.fromMap(
                id: doc.id,
                map: doc.data() as Map<String, dynamic>,
              );
              Get.to(() => DoctorProfilePage(doctor: fsDoctor));
            }
          } catch (_) {
            Get.back();
          }
        },
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: CommonLoadingIndicator());
                }

                if (controller.messages.isEmpty &&
                    controller.uploadingItems.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _getWelcomeMessage(context, doctor.name(Get.locale?.languageCode ?? 'en')),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondaryOf(context),
                          height: 1.5,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  controller: controller.scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                  reverse:
                      true, // we assume messages are newest first like SupportChat
                  itemCount:
                      controller.messages.length +
                      1 +
                      controller.uploadingItems.length,
                  itemBuilder: (context, index) {
                    final uploadingCount = controller.uploadingItems.length;
                    final messagesCount = controller.messages.length;

                    if (index < uploadingCount) {
                      final draftMsg =
                          controller.uploadingItems[uploadingCount - 1 - index];
                      return Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Opacity(
                          opacity: 0.6,
                          child: Stack(
                            alignment: AlignmentDirectional.centerEnd,
                            children: [
                              ChatMessageBubble(
                                message: draftMsg.toChatMessage(
                                  controller.patientId,
                                ),
                                agentAvatarUrl: doctor.image,
                              ),
                              const PositionedDirectional(
                                end: 20,
                                bottom: 20,
                                child: SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CommonLoadingIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final msgIndex = index - uploadingCount;
                    if (msgIndex < messagesCount) {
                      final msg =
                          controller.messages[messagesCount - 1 - msgIndex];
                      return Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: ChatMessageBubble(
                          message: msg.toChatMessage(controller.patientId),
                          agentAvatarUrl: doctor.image,
                          onReportMessage: () => ModerationDialogs.showReportSheet(
                            context,
                            reportedUserUid: msg.senderId,
                            targetContentId: msg.id,
                            targetType: 'chat_message',
                            targetCollectionPath:
                                'chat_doctors/${controller.roomId}/thread/${msg.id}',
                            contentPreview: msg.message,
                          ),
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 18, top: 18),
                      child: ChatDateDivider(
                        label: AppLocalizations.of(context)!.today,
                      ),
                    );
                  },
                );
              }),
            ),
            Obx(() {
              if (ModerationService.instance.isBlocked(doctor.id)) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  color: AppColors.red.withValues(alpha: 0.08),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        lang == 'ar'
                            ? 'تم حظر المراسلة مع هذا الطبيب. يمكنك التواصل مع دعم المركز لمتابعة مواعيدك.'
                            : 'Messaging with this doctor is blocked. Contact clinic support for appointment assistance.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton(
                            onPressed: () =>
                                ModerationService.instance.unblockUser(doctor.id),
                            child: Text(lang == 'ar' ? 'إلغاء الحظر' : 'Unblock'),
                          ),
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () => Get.to(() => const ChatRoomScreen()),
                            child: Text(
                              lang == 'ar' ? 'دعم المركز' : 'Clinic Support',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }
              return ChatComposer(controller: controller);
            }),
          ],
        ),
      ),
    );
  }

  String _getWelcomeMessage(BuildContext context, String doctorName) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar') {
      return "أهلاً بك، دكتور $doctorName يرحب بك. اترك رسالة وسيقوم بالرد عليك فوراً.";
    } else if (lang == 'he') {
      return "ברוך הבא, ד\"ר $doctorName מקדם אותך בברכה. השאר הודעה והוא יענה לך מיד.";
    } else {
      return "Welcome, Dr. $doctorName welcomes you. Leave a message and they will reply to you immediately.";
    }
  }
}
