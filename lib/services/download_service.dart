import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/video_model.dart';
import 'hugging_face_service.dart';
import 'offline_manager.dart';
import 'quiz_service.dart';
import 'content_support_service.dart';
import 'video_service.dart';
import 'video_compression_service.dart';

enum DownloadType {
  pdfNote,
  questionPackage,
  videoLesson,
}

enum DownloadStatus {
  idle,
  downloading,
  completed,
  failed,
}

class DownloadTaskState {
  final String taskId;
  final DownloadType type;
  final String title;
  final String subject;
  final int grade;
  final int unit;
  final double progress;
  final DownloadStatus status;
  final String? errorMessage;
  final int bytesReceived;
  final int totalBytes;
  final String speedText;

  DownloadTaskState({
    required this.taskId,
    required this.type,
    required this.title,
    required this.subject,
    required this.grade,
    required this.unit,
    this.progress = 0.0,
    this.status = DownloadStatus.idle,
    this.errorMessage,
    this.bytesReceived = 0,
    this.totalBytes = 0,
    this.speedText = '',
  });

  DownloadTaskState copyWith({
    double? progress,
    DownloadStatus? status,
    String? errorMessage,
    int? bytesReceived,
    int? totalBytes,
    String? speedText,
  }) {
    return DownloadTaskState(
      taskId: taskId,
      type: type,
      title: title,
      subject: subject,
      grade: grade,
      unit: unit,
      progress: progress ?? this.progress,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      bytesReceived: bytesReceived ?? this.bytesReceived,
      totalBytes: totalBytes ?? this.totalBytes,
      speedText: speedText ?? this.speedText,
    );
  }
}

class DownloadService {
  static final DownloadService _instance = DownloadService._internal();
  factory DownloadService() => _instance;
  DownloadService._internal();

  static final Map<String, DownloadTaskState> _activeTasks = {};
  static final Map<String, int> _videoSizeBytesCache = {};
  static final ValueNotifier<Map<String, DownloadTaskState>> tasksNotifier =
      ValueNotifier({});

  static Map<String, DownloadTaskState> get activeTasks =>
      Map.unmodifiable(_activeTasks);

  static void _updateTask(DownloadTaskState state) {
    _activeTasks[state.taskId] = state;
    tasksNotifier.value = Map.from(_activeTasks);
  }

  static void _removeTask(String taskId) {
    _activeTasks.remove(taskId);
    tasksNotifier.value = Map.from(_activeTasks);
  }

  static String formatMegabytes(int? bytes) {
    if (bytes == null || bytes <= 0) return '';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Probes exact file size in bytes via HTTP HEAD (with DIRECT Hugging Face bypass).
  static Future<int?> fetchVideoSizeBytes(VideoModel video) async {
    if (video.fileSize != null && video.fileSize! > 0) {
      _videoSizeBytesCache[video.id] = video.fileSize!;
      return video.fileSize!;
    }
    if (_videoSizeBytesCache.containsKey(video.id)) {
      return _videoSizeBytesCache[video.id];
    }
    final url = video.streamUrl.trim();
    if (!url.startsWith('http') ||
        url.toLowerCase().contains('youtube.com') ||
        url.toLowerCase().contains('youtu.be')) {
      return null;
    }

    final client = HuggingFaceService.createClient(
      connectionTimeout: const Duration(seconds: 8),
    );
    try {
      final req = http.Request('HEAD', Uri.parse(url));
      HuggingFaceService.applyHeaders(req);
      final resp = await client.send(req).timeout(const Duration(seconds: 8));
      final len = int.tryParse(resp.headers['content-length'] ?? '');
      if (len != null && len > 0) {
        _videoSizeBytesCache[video.id] = len;
        return len;
      }
    } catch (_) {} finally {
      client.close();
    }
    return null;
  }

  static String formatSpeed(double bytesPerSecond) {
    if (bytesPerSecond >= 1024 * 1024) {
      return '${(bytesPerSecond / (1024 * 1024)).toStringAsFixed(1)} MB/s';
    }
    return '${(bytesPerSecond / 1024).toStringAsFixed(0)} KB/s';
  }

  /// Quick connection test: reads up to 512 KB of this video and returns the
  /// speed in bytes per second, or null when it cannot be measured.
  static Future<double?> measureSpeed(VideoModel video) async {
    final url = video.streamUrl.trim();
    if (!url.startsWith('http') ||
        url.contains('youtube.com') ||
        url.contains('youtu.be')) {
      return null;
    }
    const sample = 512 * 1024;
    final client = HuggingFaceService.createClient(
      connectionTimeout: const Duration(seconds: 8),
    );
    try {
      final req = http.Request('GET', Uri.parse(url));
      HuggingFaceService.applyHeaders(req);
      req.headers['Range'] = 'bytes=0-${sample - 1}';
      final resp = await client.send(req).timeout(const Duration(seconds: 8));
      if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
      final watch = Stopwatch()..start();
      int received = 0;
      await for (final chunk
          in resp.stream.timeout(const Duration(seconds: 6))) {
        received += chunk.length;
        if (received >= sample || watch.elapsedMilliseconds > 3000) break;
      }
      if (received < 32 * 1024) return null;
      return received / (watch.elapsedMilliseconds.clamp(1, 60000) / 1000.0);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  static Future<bool> isPdfDownloaded(String unitId) async {
    return await OfflineManager.hasOfflinePdf(unitId);
  }

  static Future<bool> isQuestionPackageDownloaded(String unitId) async {
    final pkg = await OfflineManager.getQuestionPackage(unitId);
    if (pkg != null && pkg.totalQuestions > 0) return true;
    return await OfflineManager.hasOfflineQuestions(unitId);
  }

  static Future<bool> isVideoDownloaded(String videoId) async {
    return await OfflineManager.isOfflineVideoDownloaded(videoId);
  }

  /// Download Video Lesson + 16:9 Cover Image with real-time task state tracking
  static Future<VideoModel> downloadVideo({
    required VideoModel video,
    DownloadQuality quality = DownloadQuality.original,
    Function(double progress, int receivedBytes, int totalBytes)? onProgress,
    Function(double progress)? onCompressProgress,
  }) async {
    final taskId = 'vid_${video.id}';

    final existing = await OfflineManager.getOfflineVideoById(video.id);
    if (existing != null &&
        existing.localFilePath != null &&
        existing.localFilePath!.isNotEmpty &&
        !kIsWeb) {
      final file = File(existing.localFilePath!);
      if (await file.exists()) {
        if (onProgress != null) {
          final sz = existing.fileSize ?? 1024 * 1024 * 3;
          onProgress(1.0, sz, sz);
        }
        return existing;
      }
    }

    _updateTask(DownloadTaskState(
      taskId: taskId,
      type: DownloadType.videoLesson,
      title: video.title,
      subject: video.subject,
      grade: video.grade,
      unit: video.unitNumber,
      progress: 0.05,
      status: DownloadStatus.downloading,
    ));

    int lastTime = DateTime.now().millisecondsSinceEpoch;
    int lastReceived = 0;
    String currentSpeed = '';

    try {
      final savedVideo = await VideoService.downloadVideo(
        video: video,
        onProgress: (progress, received, total) {
          final now = DateTime.now().millisecondsSinceEpoch;
          final timeDelta = (now - lastTime) / 1000.0;
          if (timeDelta >= 0.25 && received > lastReceived) {
            final bytesDelta = received - lastReceived;
            final bps = bytesDelta / timeDelta;
            if (bps >= 1024 * 1024) {
              currentSpeed = '${(bps / (1024 * 1024)).toStringAsFixed(1)} MB/s';
            } else if (bps >= 1024) {
              currentSpeed = '${(bps / 1024).toStringAsFixed(0)} KB/s';
            } else {
              currentSpeed = '${bps.toStringAsFixed(0)} B/s';
            }
            lastTime = now;
            lastReceived = received;
          }

          if (_activeTasks.containsKey(taskId)) {
            _updateTask(_activeTasks[taskId]!.copyWith(
              progress: progress.clamp(0.05, 0.99),
              bytesReceived: received,
              totalBytes: total,
              speedText: currentSpeed,
            ));
          }
          if (onProgress != null) {
            onProgress(progress, received, total);
          }
        },
      );

      VideoModel finalVideo = savedVideo;

      // Optional on-device compression chosen by the student (smaller MB).
      final String? savedPath = savedVideo.localFilePath;
      if (quality != DownloadQuality.original &&
          !kIsWeb &&
          savedPath != null &&
          savedPath.isNotEmpty &&
          await File(savedPath).exists()) {
        final String compressedPath = await VideoCompressionService.compress(
          inputPath: savedPath,
          quality: quality,
          onProgress: onCompressProgress,
        );
        if (compressedPath != savedPath) {
          final File compressed = File(compressedPath);
          final int newSize = await compressed.length();
          // Replace the original file with the compressed one (same path).
          await File(savedPath).delete();
          await compressed.copy(savedPath);
          try {
            await compressed.delete();
          } catch (_) {}
          finalVideo = savedVideo.copyWith(
            localFilePath: savedPath,
            fileSize: newSize,
          );
          await OfflineManager.saveOfflineVideo(finalVideo);
        }
      }

      if (_activeTasks.containsKey(taskId)) {
        _updateTask(_activeTasks[taskId]!.copyWith(
          progress: 1.0,
          status: DownloadStatus.completed,
        ));
      }

      _removeTask(taskId);
      return finalVideo;
    } catch (e) {
      if (_activeTasks.containsKey(taskId)) {
        _updateTask(_activeTasks[taskId]!.copyWith(
          status: DownloadStatus.failed,
          errorMessage: e.toString(),
        ));
      }
      debugPrint('[DownloadService] Video download error: $e');
      rethrow;
    }
  }

  /// Download Short Note PDF once into protected storage with progress callbacks
  static Future<OfflinePdfModel> downloadPdf({
    required String unitId,
    required String pdfUrl,
    required String title,
    required String subject,
    required int grade,
    required int unit,
    Function(double progress, int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final noteId = unitId.trim().endsWith('_note')
        ? OfflineManager.cleanKey(unitId)
        : OfflineManager.buildShortNoteId(
            grade: grade,
            subject: subject,
            unit: unit,
          );
    final taskId = 'pdf_$noteId';

    // Ask the database for the newest link; the passed one is the fallback.
    final String validPdfUrl = (await ShortNoteService.getPdfUrl(
              grade: grade,
              subject: subject,
              unitNumber: unit,
            ) ??
            pdfUrl)
        .trim();

    if (validPdfUrl.isEmpty || !validPdfUrl.startsWith('http')) {
      throw StateError(
        'No PDF note link found in database for Grade $grade $subject Unit $unit.',
      );
    }

    _updateTask(DownloadTaskState(
      taskId: taskId,
      type: DownloadType.pdfNote,
      title: title,
      subject: subject,
      grade: grade,
      unit: unit,
      progress: 0.05,
      status: DownloadStatus.downloading,
    ));

    try {
      final model = await OfflineManager.downloadAndSavePdfFile(
        unitId: noteId,
        pdfUrl: validPdfUrl,
        title: title,
        subject: subject,
        grade: grade,
        unit: unit,
        onProgress: (progress, received, total) {
          if (_activeTasks.containsKey(taskId)) {
            _updateTask(_activeTasks[taskId]!.copyWith(
              progress: progress,
              bytesReceived: received,
              totalBytes: total,
            ));
          }
          onProgress?.call(progress, received, total);
        },
      );

      if (model == null) {
        throw StateError('Failed to save PDF offline.');
      }

      if (_activeTasks.containsKey(taskId)) {
        _updateTask(_activeTasks[taskId]!.copyWith(
          progress: 1.0,
          status: DownloadStatus.completed,
        ));
      }

      _removeTask(taskId);
      return model;
    } catch (e) {
      if (_activeTasks.containsKey(taskId)) {
        _updateTask(_activeTasks[taskId]!.copyWith(
          status: DownloadStatus.failed,
          errorMessage: e.toString(),
        ));
      }
      debugPrint('[DownloadService] PDF download error: $e');
      rethrow;
    }
  }

  /// Download full Practice and Exam question package for a unit directly from database
  static Future<OfflineQuestionPackage> downloadQuestionPackage({
    required String unitId,
    required String title,
    required String subject,
    required int grade,
    required int unit,
    Function(double progress, String status)? onProgress,
  }) async {
    final cleanId = OfflineManager.cleanKey(unitId);
    final taskId = 'pkg_$cleanId';

    _updateTask(DownloadTaskState(
      taskId: taskId,
      type: DownloadType.questionPackage,
      title: title,
      subject: subject,
      grade: grade,
      unit: unit,
      progress: 0.1,
      status: DownloadStatus.downloading,
    ));

    try {
      if (onProgress != null) {
        onProgress(0.15, 'Fetching Practice Questions from database...');
      }

      // Practice + exam questions are independent -> fetch them together.
      final fetched = await Future.wait([
        QuizService.fetchPracticeQuestions(
          grade: grade,
          subject: subject,
          unit: unit,
          questionType: 'all',
        ),
        QuizService.fetchExamQuestions(
          grade: grade,
          subject: subject,
          unit: unit,
        ),
      ]);
      final practiceQuestions = fetched[0];
      final examQuestions = fetched[1];

      _updateTask(_activeTasks[taskId]!.copyWith(progress: 0.75));
      if (onProgress != null) {
        onProgress(0.80, 'Validating and saving offline database...');
      }

      if (practiceQuestions.isEmpty && examQuestions.isEmpty) {
        throw Exception(
            'ለክፍል $grade $subject ምዕራፍ $unit ጥያቄዎች በዳታቤዝ ውስጥ ገና አልተገኙም (Coming Soon)');
      }

      await OfflineManager.saveQuestionPackage(
        unitId: cleanId,
        title: title,
        subject: subject,
        grade: grade,
        unit: unit,
        practiceQuestions: practiceQuestions,
        examQuestions: examQuestions,
      );

      _updateTask(_activeTasks[taskId]!.copyWith(
        progress: 1.0,
        status: DownloadStatus.completed,
      ));

      if (onProgress != null) onProgress(1.0, 'Saved successfully!');

      final savedPkg = await OfflineManager.getQuestionPackage(cleanId);

      _removeTask(taskId);

      return savedPkg ??
          OfflineQuestionPackage(
            unitId: cleanId,
            title: title,
            subject: subject,
            grade: grade,
            unit: unit,
            totalQuestions: practiceQuestions.length + examQuestions.length,
            mcqCount: practiceQuestions.where((q) => q.isMultipleChoice).length,
            trueFalseCount:
                practiceQuestions.where((q) => q.isTrueFalse).length,
            blankCount: practiceQuestions.where((q) => q.isBlankSpace).length,
            matchingCount: 0,
            examCount: examQuestions.length,
            downloadedAt: DateTime.now().millisecondsSinceEpoch,
            payloadSizeBytes: 1024 * 28,
          );
    } catch (e) {
      _updateTask(_activeTasks[taskId]!.copyWith(
        status: DownloadStatus.failed,
        errorMessage: e.toString(),
      ));
      debugPrint('[DownloadService] Question package download error: $e');
      rethrow;
    }
  }

  static Future<void> downloadFullUnitBundle({
    required String unitId,
    required String title,
    required String subject,
    required int grade,
    required int unit,
    String? pdfUrl,
    Function(double progress, String status)? onProgress,
  }) async {
    if (onProgress != null) onProgress(0.1, 'Downloading PDF Notes...');
    try {
      await downloadPdf(
        unitId: unitId,
        pdfUrl: pdfUrl ?? '',
        title: title,
        subject: subject,
        grade: grade,
        unit: unit,
      );
    } catch (e) {
      debugPrint('[DownloadService] PDF bundle step notice: $e');
    }

    if (onProgress != null) onProgress(0.5, 'Downloading Question Package...');
    await downloadQuestionPackage(
      unitId: unitId,
      title: title,
      subject: subject,
      grade: grade,
      unit: unit,
      onProgress: onProgress,
    );
  }

  static void cancelDownload(String taskId) {
    _removeTask(taskId);
  }
}