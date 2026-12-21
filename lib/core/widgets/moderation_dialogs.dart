import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:o2_clinic/common/widgets/common_button.dart';
import 'package:o2_clinic/common/widgets/common_snackbar.dart';
import 'package:o2_clinic/core/theme/app_colors.dart';

import '../services/moderation/moderation_service.dart';

class ModerationDialogs {
  ModerationDialogs._();

  static String _reasonLabel(BuildContext context, ReportReason r) {
    final lang = Localizations.localeOf(context).languageCode;
    if (lang == 'ar') {
      return switch (r) {
        ReportReason.spam => 'محتوى مزعج أو متكرر (Spam)',
        ReportReason.harassment => 'مضايقة أو تهديد',
        ReportReason.offensive => 'محتوى مسيء أو غير لائق',
        ReportReason.inappropriateMedical => 'تواصل طبي غير لائق',
        ReportReason.fakeContent => 'محتوى مزيف أو مضلل',
        ReportReason.other => 'سبب آخر',
      };
    }
    if (lang == 'he') {
      return switch (r) {
        ReportReason.spam => 'ספאם או תוכן חוזר',
        ReportReason.harassment => 'הטרדה או איומים',
        ReportReason.offensive => 'תוכן פוגעני או בלתי הולם',
        ReportReason.inappropriateMedical => 'תקשורת רפואית בלתי הולמת',
        ReportReason.fakeContent => 'תוכן מזויף או מטעה',
        ReportReason.other => 'אחר',
      };
    }
    return switch (r) {
      ReportReason.spam => 'Spam or repetitive content',
      ReportReason.harassment => 'Harassment or abuse',
      ReportReason.offensive => 'Offensive or inappropriate content',
      ReportReason.inappropriateMedical => 'Inappropriate medical communication',
      ReportReason.fakeContent => 'Fake or misleading content',
      ReportReason.other => 'Other',
    };
  }

  static Future<void> showReportSheet(
    BuildContext context, {
    required String reportedUserUid,
    required String targetContentId,
    required String targetType,
    required String targetCollectionPath,
    required String contentPreview,
  }) async {
    final lang = Localizations.localeOf(context).languageCode;
    ReportReason selected = ReportReason.offensive;
    final notesCtrl = TextEditingController();
    bool submitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.borderOf(ctx),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        lang == 'ar'
                            ? 'الإبلاغ عن محتوى'
                            : (lang == 'he' ? 'דיווח על תוכן' : 'Report Content'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lang == 'ar'
                            ? 'اختر سبب البلاغ ليتم مراجعته من فريق الإشراف.'
                            : (lang == 'he'
                                  ? 'בחר את סיבת הדיווח לבדיקת הצוות.'
                                  : 'Select a reason for our moderation team to review.'),
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondaryOf(ctx),
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final r in ReportReason.values)
                        RadioListTile<ReportReason>(
                          value: r,
                          groupValue: selected,
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          activeColor: AppColors.primaryAccentOf(ctx),
                          title: Text(
                            _reasonLabel(ctx, r),
                            style: const TextStyle(fontSize: 13.5),
                          ),
                          onChanged: (v) {
                            if (v != null) setState(() => selected = v);
                          },
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: lang == 'ar'
                              ? 'تفاصيل إضافية (اختياري)...'
                              : (lang == 'he'
                                    ? 'פרטים נוספים (אופציונלי)...'
                                    : 'Additional details (optional)...'),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: CommonButton(
                          text: lang == 'ar'
                              ? 'إرسال البلاغ'
                              : (lang == 'he' ? 'שלח דיווח' : 'Submit Report'),
                          isLoading: submitting,
                          type: CommonButtonType.primary,
                          backgroundColor: AppColors.red,
                          foregroundColor: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          onPressed: () async {
                            setState(() => submitting = true);
                            try {
                              final created = await ModerationService.instance
                                  .submitReport(
                                    reportedUserUid: reportedUserUid,
                                    targetContentId: targetContentId,
                                    targetType: targetType,
                                    targetCollectionPath: targetCollectionPath,
                                    contentPreview: contentPreview,
                                    reason: selected,
                                    description: notesCtrl.text,
                                  );
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              CommonSnackbar.showSuccess(
                                title: lang == 'ar' ? 'تم استلام البلاغ' : 'Report Sent',
                                message: created
                                    ? (lang == 'ar'
                                          ? 'شكراً لك، سيقوم فريقنا بمراجعة البلاغ.'
                                          : 'Thank you. Our team will review this report.')
                                    : (lang == 'ar'
                                          ? 'تم إرسال بلاغ مسبق لهذا المحتوى.'
                                          : 'You have already reported this item.'),
                              );
                            } catch (_) {
                              setState(() => submitting = false);
                              CommonSnackbar.showError(
                                title: lang == 'ar' ? 'خطأ' : 'Error',
                                message: lang == 'ar'
                                    ? 'تعذر إرسال البلاغ حالياً.'
                                    : 'Could not submit report right now.',
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    notesCtrl.dispose();
  }

  static Future<bool> confirmBlockUser(
    BuildContext context, {
    required String blockedUid,
    required String blockedName,
    String blockedRole = 'user',
  }) async {
    final lang = Localizations.localeOf(context).languageCode;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          lang == 'ar'
              ? 'حظر $blockedName؟'
              : (lang == 'he' ? 'לחסום את $blockedName?' : 'Block $blockedName?'),
        ),
        content: Text(
          lang == 'ar'
              ? 'سيتم إخفاء رسائل وتقييمات هذا المستخدم ومنع المراسلة الجديدة، مع الحفاظ على سجلات مواعيدك وإمكانية التواصل مع إدارة المركز.'
              : (lang == 'he'
                    ? 'הודעות וביקורות ממשתמש זה יוסתרו והודעות חדשות ייחסמו, תוך שמירה על רישומי התורים ותמיכת המרכז.'
                    : 'Messages and reviews from this user will be hidden and new messages prevented. Your appointment records and clinic support remain intact.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(lang == 'ar' ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(lang == 'ar' ? 'حظر' : 'Block'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ModerationService.instance.blockUser(
        blockedUid: blockedUid,
        blockedName: blockedName,
        blockedRole: blockedRole,
      );
      CommonSnackbar.showSuccess(
        title: lang == 'ar' ? 'تم الحظر' : 'Blocked',
        message: lang == 'ar'
            ? 'تم حظر المستخدم بنجاح.'
            : 'User has been blocked.',
      );
      return true;
    }
    return false;
  }

  static Future<void> showBlockedUsersSheet(BuildContext context) async {
    ModerationService.instance.ensureInitialized();
    final lang = Localizations.localeOf(context).languageCode;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lang == 'ar'
                      ? 'المستخدمون المحظورون'
                      : (lang == 'he' ? 'משתמשים חסומים' : 'Blocked Users'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Obx(() {
                  final list = ModerationService.instance.blockedUsers;
                  if (list.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          lang == 'ar'
                              ? 'لا يوجد مستخدمون محظورون.'
                              : (lang == 'he'
                                    ? 'אין משתמשים חסומים.'
                                    : 'No blocked users.'),
                          style: TextStyle(
                            color: AppColors.textSecondaryOf(ctx),
                          ),
                        ),
                      ),
                    );
                  }
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final entry = list[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(entry.blockedName),
                          trailing: TextButton(
                            onPressed: () => ModerationService.instance
                                .unblockUser(entry.blockedUid),
                            child: Text(
                              lang == 'ar' ? 'إلغاء الحظر' : 'Unblock',
                            ),
                          ),
                        );
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}
