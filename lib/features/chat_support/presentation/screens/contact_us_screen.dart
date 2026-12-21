import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/core/motion/app_transitions.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/o2_page_header.dart';
import '../../presentation/controllers/chat_contact_us_controller.dart';
import '../../data/services/chat_support_service.dart';
import '../../presentation/widgets/support_chat_widgets.dart';
import 'chat_room_screen.dart';
import '../../../chat_doctors/presentation/screens/patient_chat_screen.dart';
import 'package:o2_clinic/common/models/fs_doctor_model.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(
      ChatContactUsController(SupportChatService.instance),
      permanent: false,
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: O2PageAppBar(
        title: AppLocalizations.of(context)!.contactUs,
        subtitle: AppLocalizations.of(context)!.needHelpWithInquiriesComplaints,
        showBackButton: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Obx(() {
            if (controller.isLoading.value) {
              return const Center(child: CommonLoadingIndicator());
            }

            final summary = controller.summary.value;

            return ListView.separated(
              itemCount: controller.doctorChatRooms.length + 2,
              separatorBuilder: (context, index) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return const ContactUsIntro();
                }
                if (index == 1) {
                  return SupportChatTile(
                    lastMessage:
                        summary?.displayLastMessage ?? '__TAP_TO_START__',
                    lastMessageTime: formatChatListTime(
                      context,
                      summary?.lastMessageAt,
                    ),
                    unreadCount: summary?.unreadCount ?? 0,
                    onTap: () {
                      O2Nav.to(
                        () => const ChatRoomScreen(),
                        type: O2TransitionType.sharedAxisVertical,
                      );
                    },
                  );
                }

                final room = controller.doctorChatRooms[index - 2];
                return SupportChatTile(
                  title: room.doctorName,
                  avatarUrl: room.doctorProfileImage,
                  showOnlineIndicator: false,
                  lastMessage: room.displayLastMessage,
                  lastMessageTime: formatChatListTime(
                    context,
                    room.lastMessageAt,
                  ),
                  unreadCount: room.unreadByPatient,
                  onTap: () {
                    final dummyDoctor = DoctorModel(
                      id: room.doctorId,
                      nameEn: room.doctorName,
                      nameAr: room.doctorName,
                      nameHe: room.doctorName,
                      image: room.doctorProfileImage,
                      titleEn: 'Doctor',
                      titleAr: 'دكتور',
                      titleHe: 'Doctor',
                      descriptionEn: '',
                      descriptionAr: '',
                      descriptionHe: '',
                      maxBooking: 0,
                      availabilityDay: {},
                      isTopRateEnable: false,
                      theTop: false,
                      specialty: '',
                      yearsExperience: 0,
                      price: 0,
                    );
                    Get.to(() => PatientChatScreen(doctor: dummyDoctor));
                  },
                );
              },
            );
          }),
        ),
      ),
    );
  }
}
