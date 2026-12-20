import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;
import 'package:video_compress/video_compress.dart';

/// Download quality choices shown to the student BEFORE a video is saved.
enum DownloadQuality { original, balanced, dataSaver, smallest }

extension DownloadQualityInfo on DownloadQuality {
  /// Rough fraction of the original file size after compression.
  /// Used ONLY for the "≈ MB" estimate shown in the picker.
  double get sizeFactor {
    switch (this) {
      case DownloadQuality.original:
        return 1.0;
      case DownloadQuality.balanced:
        return 0.55;
      case DownloadQuality.dataSaver:
        return 0.30;
      case DownloadQuality.smallest:
        return 0.18;
    }
  }

  String title(bool am) {
    switch (this) {
      case DownloadQuality.original:
        return am ? 'ኦሪጅናል ጥራት' : 'Original quality';
      case DownloadQuality.balanced:
        return am ? 'መካከለኛ ጥራት' : 'Balanced';
      case DownloadQuality.dataSaver:
        return am ? 'ዳታ ቆጣቢ' : 'Data saver';
      case DownloadQuality.smallest:
        return am ? 'እጅግ ትንሽ MB' : 'Smallest size';
    }
  }

  String subtitle(bool am) {
    switch (this) {
      case DownloadQuality.original:
        return am ? 'ምርጥ ግልጽነት' : 'Sharpest picture';
      case DownloadQuality.balanced:
        return am ? 'ጥሩ ግልጽነት፣ ግማሽ ያህል MB' : 'Good picture, about half the MB';
      case DownloadQuality.dataSaver:
        return am ? 'ለስልክ ማያ በቂ፣ ዳታ ይቆጥባል' : 'Fine on a phone, saves data';
      case DownloadQuality.smallest:
        return am ? 'በጣም ትንሽ MB፣ ዝቅተኛ ግልጽነት' : 'Tiny file, lower clarity';
    }
  }

  IconData get iconData {
    switch (this) {
      case DownloadQuality.original:
        return Icons.hd_rounded;
      case DownloadQuality.balanced:
        return Icons.tune_rounded;
      case DownloadQuality.dataSaver:
        return Icons.data_saver_on_rounded;
      case DownloadQuality.smallest:
        return Icons.compress_rounded;
    }
  }
}

/// On-device video compression (Android MediaCodec via `video_compress`).
class VideoCompressionService {
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Compresses [inputPath]. Returns the path of the compressed file when it
  /// is really smaller than the original, otherwise returns [inputPath]
  /// unchanged (so a failed/ineffective compression never breaks a download).
  static Future<String> compress({
    required String inputPath,
    required DownloadQuality quality,
    void Function(double progress)? onProgress,
  }) async {
    if (quality == DownloadQuality.original || !isSupported) return inputPath;

    final VideoQuality q = quality == DownloadQuality.balanced
        ? VideoQuality.MediumQuality
        : VideoQuality.LowQuality;
    final int? fps = quality == DownloadQuality.smallest ? 15 : null;

    final sub = VideoCompress.compressProgress$.subscribe((p) {
      if (onProgress != null) onProgress((p / 100).clamp(0.0, 1.0));
    });

    try {
      final info = await VideoCompress.compressVideo(
        inputPath,
        quality: q,
        deleteOrigin: false,
        includeAudio: true,
        frameRate: fps,
      );
      final out = info?.path;
      if (out == null || out.isEmpty) return inputPath;

      final newFile = File(out);
      final oldLen = await File(inputPath).length();
      final newLen = await newFile.length();
      if (newLen <= 0 || newLen >= oldLen) {
        // Not smaller -> keep the original.
        if (await newFile.exists() && out != inputPath) {
          await newFile.delete();
        }
        return inputPath;
      }
      return out;
    } catch (e) {
      debugPrint('[VideoCompressionService] compression skipped: $e');
      return inputPath;
    } finally {
      sub.unsubscribe();
      try {
        await VideoCompress.deleteAllCache();
      } catch (_) {}
    }
  }
}
