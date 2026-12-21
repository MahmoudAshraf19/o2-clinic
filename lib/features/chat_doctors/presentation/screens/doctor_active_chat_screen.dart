import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/l10n/app_localizations.dart';

import '../../../../core/services/moderation/moderation_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/moderation_dialogs.dart';
import '../../../chat_support/presentation/widgets/o2_chat_app_bar.dart';
import '../../../chat_support/presentation/widgets/support_chat_widgets.dart';
import '../../../chat_doctors/data/models/doctor_chat_model.dart';
import '../../../chat_doctors/presentation/controllers/doctor_chat_controller.dart';
import '../../../chat_doctors/data/services/doctor_chat_service.dart';
import '../../../profile/data/models/dashboard_profile_model.dart';
import '../../../doctor_dashboard/presentation/screens/patient_profile_screen.dart';
import '../../../auth/data/services/user_firestore_service.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';
import 'package:o2_clinic/common/widgets/common_empty_state.dart';

class DoctorActiveChatScreen extends StatelessWidget {
  final DoctorChatRoom room;

  const DoctorActiveChatScreen({super.key, required this.room});

  @override
  Widget build(BuildContext context) {
    // Unique tag so if multiple chats open, controllers don't conflict
    final controller = Get.put(
      DoctorChatController(DoctorChatService(), room),
      tag: room.id,
    );

    final accent = AppColors.primaryAccentOf(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2ChatAppBar(
        title: room.customerName,
        subtitle: l10n.patientInfo,
        imageUrl: room.customerProfileImage,
        fallbackIcon: Icons.person_rounded,
        actions: [
          Obx(() {
            final isBlocked =
                ModerationService.instance.isBlocked(room.customerId);
            final lang = Localizations.localeOf(context).languageCode;
            return PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                color: AppColors.textPrimaryOf(context),
              ),
              onSelected: (val) async {
                if (val == 'report') {
                  await ModerationDialogs.showReportSheet(
                    context,
                    reportedUserUid: room.customerId,
                    targetContentId: room.id,
                    targetType: 'chat_user',
                    targetCollectionPath: 'chat_doctors/${room.id}',
                    contentPreview: room.customerName,
                  );
                } else if (val == 'block') {
                  if (isBlocked) {
                    await ModerationService.instance.unblockUser(room.customerId);
                  } else {
                    await ModerationDialogs.confirmBlockUser(
                      context,
                      blockedUid: room.customerId,
                      blockedName: room.customerName,
                      blockedRole: 'patient',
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
                        : (lang == 'ar' ? 'حظر المريض' : 'Block'),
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
            final data = await UserFirestoreService.instance.getUser(
              room.customerId,
            );
            Get.back();
            if (data != null) {
              final patient = DashboardProfileModel.fromMap(
                room.customerId,
                data,
              );
              Get.to(() => PatientProfileScreen(patient: patient));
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
                  return const CommonEmptyState(title: "No messages yet.");
                }

                return ListView.builder(
                  controller: controller.scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                  reverse: true,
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
                                  controller.doctorId,
                                ),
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
                          message: msg.toChatMessage(controller.doctorId),
                          onReportMessage: () => ModerationDialogs.showReportSheet(
                            context,
                            reportedUserUid: msg.senderId,
                            targetContentId: msg.id,
                            targetType: 'chat_message',
                            targetCollectionPath:
                                'chat_doctors/${room.id}/thread/${msg.id}',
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
            ChatComposer(controller: controller),
          ],
        ),
      ),
    );
  }
}
