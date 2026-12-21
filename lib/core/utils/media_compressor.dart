import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:video_compress/video_compress.dart';
import 'package:path_provider/path_provider.dart';

enum _DetectedImageType { jpeg, png, gif, webp, heic, unknown }

class MediaCompressor {
  static const int maxImageBytes = 15 * 1024 * 1024; // 15 MB

  static Future<_DetectedImageType> _detectImageType(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return _DetectedImageType.unknown;
      final raf = await file.open(mode: FileMode.read);
      try {
        final header = await raf.read(16);
        if (header.length >= 3 &&
            header[0] == 0xFF &&
            header[1] == 0xD8 &&
            header[2] == 0xFF) {
          return _DetectedImageType.jpeg;
        }
        if (header.length >= 4 &&
            header[0] == 0x89 &&
            header[1] == 0x50 &&
            header[2] == 0x4E &&
            header[3] == 0x47) {
          return _DetectedImageType.png;
        }
        if (header.length >= 3 &&
            header[0] == 0x47 &&
            header[1] == 0x49 &&
            header[2] == 0x46) {
          return _DetectedImageType.gif;
        }
        if (header.length >= 12 &&
            header[0] == 0x52 &&
            header[1] == 0x49 &&
            header[2] == 0x46 &&
            header[3] == 0x46 &&
            header[8] == 0x57 &&
            header[9] == 0x45 &&
            header[10] == 0x42 &&
            header[11] == 0x50) {
          return _DetectedImageType.webp;
        }
        if (header.length >= 12 &&
            header[4] == 0x66 && // f
            header[5] == 0x74 && // t
            header[6] == 0x79 && // y
            header[7] == 0x70) {
          // HEIC / HEIF / AVIF container brands
          final brand = String.fromCharCodes(header.sublist(8, 12)).toLowerCase();
          if (brand == 'heic' ||
              brand == 'heix' ||
              brand == 'hevc' ||
              brand == 'hevx' ||
              brand == 'mif1' ||
              brand == 'msf1') {
            return _DetectedImageType.heic;
          }
        }
      } finally {
        await raf.close();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Image header inspection error: $e');
    }

    final ext = path.split('.').last.toLowerCase();
    return switch (ext) {
      'jpg' || 'jpeg' => _DetectedImageType.jpeg,
      'png' => _DetectedImageType.png,
      'gif' => _DetectedImageType.gif,
      'webp' => _DetectedImageType.webp,
      'heic' || 'heif' => _DetectedImageType.heic,
      _ => _DetectedImageType.unknown,
    };
  }

  /// Compresses an image based on actual file bytes (converting iOS HEIC/HEIF
  /// and unsupported formats cleanly to `.jpg` while preserving medical clarity).
  /// Returns `null` if the file is missing or exceeds [maxImageBytes].
  static Future<String?> compressImage(String path) async {
    if (kIsWeb) return path;

    try {
      final file = File(path);
      if (!await file.exists()) return null;
      final size = await file.length();
      if (size <= 0 || size > maxImageBytes) {
        if (kDebugMode) {
          debugPrint('Image rejected due to invalid size: $size bytes');
        }
        return null;
      }

      final detected = await _detectImageType(path);
      if (detected == _DetectedImageType.gif) return path;

      // Fast-path: if already a compact JPEG/WebP (<= 450 KB), skip re-compression
      // so uploads start immediately in < 5ms.
      const int fastPathMaxBytes = 450 * 1024;
      if ((detected == _DetectedImageType.jpeg ||
              (detected == _DetectedImageType.webp &&
                  defaultTargetPlatform != TargetPlatform.iOS)) &&
          size <= fastPathMaxBytes) {
        return path;
      }

      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;

      // Convert PNG/HEIC/HEIF/JPEG/unknown to fast, compact JPEG (.jpg)
      // (PNG screenshots are lossless and 10-25x larger than JPEG, slowing upload).
      final bool useWebp =
          detected == _DetectedImageType.webp &&
          defaultTargetPlatform != TargetPlatform.iOS;

      final CompressFormat format =
          useWebp ? CompressFormat.webp : CompressFormat.jpeg;
      final String targetExt = useWebp ? 'webp' : 'jpg';

      final targetPath =
          '${tempDir.path}${Platform.pathSeparator}COMP_$ts.$targetExt';

      final result = await FlutterImageCompress.compressAndGetFile(
        path,
        targetPath,
        quality: 75,
        minWidth: 1080,
        minHeight: 1080,
        format: format,
        autoCorrectionAngle: true,
      );

      if (result != null && await File(result.path).exists()) {
        return result.path;
      }

      // If HEIC conversion failed, retry once explicitly as JPEG
      if (detected == _DetectedImageType.heic) {
        final retryPath =
            '${tempDir.path}${Platform.pathSeparator}COMP_RETRY_$ts.jpg';
        final retry = await FlutterImageCompress.compressAndGetFile(
          path,
          retryPath,
          quality: 75,
          minWidth: 1080,
          minHeight: 1080,
          format: CompressFormat.jpeg,
          autoCorrectionAngle: true,
        );
        if (retry != null && await File(retry.path).exists()) {
          return retry.path;
        }
      }

      return path;
    } catch (e) {
      if (kDebugMode) debugPrint('Image compression error: $e');
      return path;
    }
  }

  /// Compresses a video and returns the compressed file path.
  static Future<String?> compressVideo(String path) async {
    if (kIsWeb) return path;

    try {
      final info = await VideoCompress.compressVideo(
        path,
        quality: VideoQuality.MediumQuality,
        deleteOrigin: false,
        includeAudio: true,
      );

      return info?.path ?? path;
    } catch (e) {
      if (kDebugMode) debugPrint('Video compression error: $e');
      return path;
    }
  }

  /// Cancel video compression if needed
  static Future<void> cancelVideoCompression() async {
    if (kIsWeb) return;
    await VideoCompress.cancelCompression();
  }
}
