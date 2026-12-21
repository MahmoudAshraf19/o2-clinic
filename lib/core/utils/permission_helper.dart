import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

class PermissionHelper {
  PermissionHelper._();

  static const MethodChannel _iosAudioChannel = MethodChannel(
    'com.o2clinic.platform/device_identity',
  );

  /// Restores iOS AVAudioSession to playback mode (speaker / Bluetooth) after
  /// voice recording so subsequent voice notes do not play softly via earpiece.
  static Future<void> restorePlaybackAudioSession() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      await _iosAudioChannel.invokeMethod('restorePlaybackAudioSession');
    } catch (_) {}
  }

  static Future<void> showDeniedDialog({
    required String featureAr,
    required String featureEn,
    required String featureHe,
    required String reasonAr,
    required String reasonEn,
    required String reasonHe,
  }) async {
    final lang = Get.locale?.languageCode ?? 'ar';
    final title = lang == 'ar'
        ? 'صلاحية $featureAr مطلوبة'
        : (lang == 'he' ? 'נדרשת הרשאת $featureHe' : '$featureEn Permission Required');
    final body = lang == 'ar' ? reasonAr : (lang == 'he' ? reasonHe : reasonEn);

    await Get.dialog<void>(
      AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text(lang == 'ar' ? 'إلغاء' : (lang == 'he' ? 'ביטול' : 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () async {
              Get.back();
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
                await launchUrl(Uri.parse('app-settings:'));
              }
            },
            child: Text(
              lang == 'ar'
                  ? 'فتح الإعدادات'
                  : (lang == 'he' ? 'פתח הגדרות' : 'Open Settings'),
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> showMicrophoneDenied() {
    return showDeniedDialog(
      featureAr: 'الميكروفون',
      featureEn: 'Microphone',
      featureHe: 'מיקרופון',
      reasonAr: 'يرجى تفعيل صلاحية الميكروفون من الإعدادات لتسجيل الرسائل الصوتية في المحادثة.',
      reasonEn: 'Please enable Microphone permission in Settings to record voice notes in chat.',
      reasonHe: 'אנא הפעל הרשאת מיקרופון בהגדרות כדי להקליד הודעות קוליות בצ׳אט.',
    );
  }

  static Future<void> showMediaDenied({bool isCamera = false}) {
    return showDeniedDialog(
      featureAr: isCamera ? 'الكاميرا' : 'الصور',
      featureEn: isCamera ? 'Camera' : 'Photo Library',
      featureHe: isCamera ? 'מצלמה' : 'גלריה',
      reasonAr: isCamera
          ? 'يرجى تفعيل صلاحية الكاميرا من الإعدادات لالتقاط الصور.'
          : 'يرجى السماح بالوصول إلى الصور من الإعدادات لإرفاق الصور والفيديو.',
      reasonEn: isCamera
          ? 'Please enable Camera access in Settings to capture photos.'
          : 'Please allow Photo Library access in Settings to attach images or videos.',
      reasonHe: isCamera
          ? 'אנא אפשר גישה למצלמה בהגדרות כדי לצלם תמונות.'
          : 'אנא אפשר גישה לגלריה בהגדרות כדי לצרף תמונות או סרטונים.',
    );
  }
}
