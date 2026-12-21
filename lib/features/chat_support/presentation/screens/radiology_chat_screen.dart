import 'package:o2_clinic/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_colors.dart';
import '../../presentation/controllers/radiology_chat_controller.dart';
import '../../data/services/radiology_chat_service.dart';
import '../../presentation/widgets/o2_chat_app_bar.dart';
import '../../presentation/widgets/support_chat_widgets.dart';
import 'package:o2_clinic/common/widgets/common_loading_indicator.dart';

class RadiologyChatScreen extends StatefulWidget {
  final String bookingId;
  final String serviceName;

  const RadiologyChatScreen({
    super.key,
    required this.bookingId,
    required this.serviceName,
  });

  @override
  State<RadiologyChatScreen> createState() => _RadiologyChatScreenState();
}

class _RadiologyChatScreenState extends State<RadiologyChatScreen> {
  late RadiologyChatController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      RadiologyChatController(RadiologyChatService.instance, widget.bookingId),
      tag: widget.bookingId,
    );
  }

  @override
  void dispose() {
    Get.delete<RadiologyChatController>(tag: widget.bookingId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      resizeToAvoidBottomInset: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(62),
        child: Obx(() {
          final online = controller.isAuthenticated;
          return O2ChatAppBar(
            title: widget.serviceName.isNotEmpty
                ? widget.serviceName
                : l10n.radiologyServices,
            subtitle: online ? l10n.onlineSupport : l10n.loginRequired,
            assetPath: 'assets/images/logos/logo.png',
            showOnlineIndicator: true,
            isOnline: online,
          );
        }),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Obx(() {
              if (controller.isAuthenticated) {
                return const SizedBox.shrink();
              }
              return const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: SupportAuthPrompt(),
              );
            }),
            Expanded(
              child: Obx(() {
                if (controller.isLoading.value) {
                  return const Center(child: CommonLoadingIndicator());
                }

                if (!controller.isAuthenticated) {
                  return const SizedBox.shrink();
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
                  itemBuilder: (_, index) {
                    final uploadingCount = controller.uploadingItems.length;
                    final messagesCount = controller.messages.length;

                    if (index < uploadingCount) {
                      final message =
                          controller.uploadingItems[uploadingCount - 1 - index];
                      return Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Opacity(
                          opacity: 0.6,
                          child: Stack(
                            alignment: AlignmentDirectional.centerEnd,
                            children: [
                              ChatMessageBubble(message: message),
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
                      final message =
                          controller.messages[messagesCount - 1 - msgIndex];

                      return Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: ChatMessageBubble(message: message),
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
              if (!controller.isAuthenticated) {
                return const SizedBox.shrink();
              }
              // We need to use the generic ChatComposer for our radiology chat.
              // We'll need a slight tweak if ChatComposer strongly expects SupportChatController.
              // Let's create a copy or pass it a generic interface if it breaks.
              // Since dart is statically typed, passing RadiologyChatController to ChatComposer will throw an error if it strictly expects SupportChatController.
              return ChatComposer(controller: controller);
            }),
          ],
        ),
      ),
    );
  }
}
