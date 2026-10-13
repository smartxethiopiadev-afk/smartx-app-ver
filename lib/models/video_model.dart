import 'package:supabase_flutter/supabase_flutter.dart';

class VideoModel {
  final String id;
  final int grade;
  final String subject;
  final int unitNumber;
  final int partNumber;
  final String title;
  final String? videoUrl;
  final String? storagePath;
  final String? customThumbnailUrl;
  final String? coverImageUrl;
  final String youtubeVideoId;
  final String? durationText;
  final String? description;
  final int orderIndex;
  final DateTime? createdAt;
  final String videoType;
  final String? localFilePath;
  final String? localThumbnailPath;
  final int? fileSize;
  final bool isFavorite;
  final String? pricePlanHtml;
  final String? bankAccountInfo;
  final String? telegramAdminUrl;

  VideoModel({
    required this.id,
    required this.grade,
    required this.subject,
    required this.unitNumber,
    this.partNumber = 1,
    required this.title,
    this.description,
    this.videoUrl,
    this.storagePath,
    this.customThumbnailUrl,
    this.coverImageUrl,
    this.youtubeVideoId = '',
    this.durationText,
    this.orderIndex = 1,
    this.createdAt,
    this.videoType = 'how_to_start',
    this.localFilePath,
    this.localThumbnailPath,
    this.fileSize,
    this.isFavorite = false,
    this.pricePlanHtml,
    this.bankAccountInfo,
    this.telegramAdminUrl,
  });

  factory VideoModel.fromJson(Map<String, dynamic> json) {
    final String ytid = json['youtube_video_id']?.toString() ?? '';
    final String? sPath = json['storage_path']?.toString();
    String? vUrl = json['video_url']?.toString() ??
        json['direct_video_url']?.toString() ??
        json['hls_url']?.toString();
    final String? cUrl = json['cover_image_url']?.toString() ??
        json['subject_cover_url']?.toString() ??
        json['banner_url']?.toString();
    final String? tUrl = json['thumbnail_url']?.toString() ??
        json['custom_thumbnail_url']?.toString() ??
        cUrl;

    // If videoUrl is empty but storage_path exists in Supabase Storage
    if ((vUrl == null || vUrl.isEmpty) && sPath != null && sPath.isNotEmpty) {
      try {
        vUrl = Supabase.instance.client.storage.from('videos').getPublicUrl(sPath);
      } catch (_) {}
    }

    final String title = json['title']?.toString() ?? '';
    final String? description = json['description']?.toString() ??
        json['desc']?.toString() ??
        json['details']?.toString();
    final String parsedType = json['video_type']?.toString() ??
        json['type']?.toString() ??
        json['category']?.toString() ??
        (title.toLowerCase().contains('start') || title.toLowerCase().contains('እንዴት')
            ? 'how_to_start'
            : (title.toLowerCase().contains('motiv') || title.toLowerCase().contains('ተነሳሽነት')
                ? 'motivation'
                : 'how_to_start'));

    return VideoModel(
      id: json['id']?.toString() ?? '',
      grade: json['grade'] is int
          ? json['grade']
          : int.tryParse(json['grade']?.toString() ?? '9') ?? 9,
      subject: json['subject']?.toString() ?? '',
      unitNumber: json['unit_number'] is int
          ? json['unit_number']
          : int.tryParse(json['unit_number']?.toString() ?? '1') ?? 1,
      partNumber: json['part_number'] is int
          ? json['part_number']
          : int.tryParse(json['part_number']?.toString() ?? '1') ?? 1,
      title: title,
      description: description,
      videoUrl: vUrl,
      storagePath: sPath,
      customThumbnailUrl: tUrl,
      coverImageUrl: cUrl ?? tUrl,
      youtubeVideoId: ytid,
      durationText: json['duration_text']?.toString() ?? '15 mins',
      orderIndex: json['order_index'] is int
          ? json['order_index']
          : int.tryParse(json['order_index']?.toString() ?? '1') ?? 1,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      videoType: parsedType,
      localFilePath: json['local_file_path']?.toString() ?? json['localPath']?.toString(),
      localThumbnailPath: json['local_thumbnail_path']?.toString() ?? json['localThumbnailPath']?.toString(),
      fileSize: json['file_size'] is int
          ? json['file_size']
          : int.tryParse(json['file_size']?.toString() ?? ''),
      isFavorite: json['is_favorite'] == true ||
          json['isFavorite'] == true ||
          (json['favorite'] == true),
      pricePlanHtml: json['price_plan_html']?.toString() ?? json['pricePlanHtml']?.toString(),
      bankAccountInfo: json['bank_account_info']?.toString() ?? json['bankAccountInfo']?.toString(),
      telegramAdminUrl: json['telegram_admin_url']?.toString() ?? json['telegramAdminUrl']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'grade': grade,
      'subject': subject,
      'unit_number': unitNumber,
      'part_number': partNumber,
      'title': title,
      'description': description,
      'video_url': videoUrl,
      'storage_path': storagePath,
      'thumbnail_url': customThumbnailUrl,
      'cover_image_url': coverImageUrl ?? customThumbnailUrl,
      'youtube_video_id': youtubeVideoId,
      'duration_text': durationText,
      'order_index': orderIndex,
      'video_type': videoType,
      'local_file_path': localFilePath,
      'local_thumbnail_path': localThumbnailPath,
      'file_size': fileSize,
      'is_favorite': isFavorite,
      'price_plan_html': pricePlanHtml,
      'bank_account_info': bankAccountInfo,
      'telegram_admin_url': telegramAdminUrl,
    };
  }

  VideoModel copyWith({
    String? id,
    int? grade,
    String? subject,
    int? unitNumber,
    int? partNumber,
    String? title,
    String? description,
    String? videoUrl,
    String? storagePath,
    String? customThumbnailUrl,
    String? coverImageUrl,
    String? youtubeVideoId,
    String? durationText,
    int? orderIndex,
    DateTime? createdAt,
    String? videoType,
    String? localFilePath,
    String? localThumbnailPath,
    int? fileSize,
    bool? isFavorite,
  }) {
    return VideoModel(
      id: id ?? this.id,
      grade: grade ?? this.grade,
      subject: subject ?? this.subject,
      unitNumber: unitNumber ?? this.unitNumber,
      partNumber: partNumber ?? this.partNumber,
      title: title ?? this.title,
      description: description ?? this.description,
      videoUrl: videoUrl ?? this.videoUrl,
      storagePath: storagePath ?? this.storagePath,
      customThumbnailUrl: customThumbnailUrl ?? this.customThumbnailUrl,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      youtubeVideoId: youtubeVideoId ?? this.youtubeVideoId,
      durationText: durationText ?? this.durationText,
      orderIndex: orderIndex ?? this.orderIndex,
      createdAt: createdAt ?? this.createdAt,
      videoType: videoType ?? this.videoType,
      localFilePath: localFilePath ?? this.localFilePath,
      localThumbnailPath: localThumbnailPath ?? this.localThumbnailPath,
      fileSize: fileSize ?? this.fileSize,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  /// Whether this is a Motivation / Inspiration video
  bool get isMotivation {
    final vt = videoType.toLowerCase().trim();
    final t = title.toLowerCase().trim();
    final desc = (description ?? '').toLowerCase().trim();
    if (vt == 'motivation' || vt.contains('motiv') || vt.contains('inspire') || vt.contains('advice') || vt.contains('tip')) {
      return true;
    }
    if (t.contains('motiv') || t.contains('ተነሳሽነት') || t.contains('ሞራል') || t.contains('ምክር') || t.contains('ጥናት ዘዴ') || t.contains('study tips')) {
      return true;
    }
    if (desc.contains('ተነሳሽነት') || desc.contains('motivation')) {
      return true;
    }
    return false;
  }

  /// Whether this is a "How to Start" tutorial video
  bool get isHowToStart {
    if (isMotivation) return false; // Never overlap with Motivation
    final vt = videoType.toLowerCase().trim();
    final t = title.toLowerCase().trim();
    final desc = (description ?? '').toLowerCase().trim();
    if (vt == 'how_to_start' || vt.contains('start') || vt.contains('tutorial') || vt.contains('guide') || vt.contains('onboarding')) {
      return true;
    }
    if (t.contains('start') || t.contains('እንዴት') || t.contains('መመሪያ') || t.contains('አጠቃቀም') || t.contains('tutorial')) {
      return true;
    }
    if (desc.contains('እንዴት') || desc.contains('መመሪያ') || desc.contains('how to')) {
      return true;
    }
    return true; // Default fallback for tutorials
  }

  /// Returns true if this video has a downloaded local file
  bool get isOfflineDownloaded =>
      localFilePath != null && localFilePath!.isNotEmpty;

  /// Returns true if this video is unlocked by default (e.g. Unit 1 content)
  bool get isUnlocked => unitNumber <= 1;

  /// Returns true if this video has a direct secure streaming URL (MP4, HLS, Supabase Storage, Google Drive)
  bool get hasDirectStream =>
      (videoUrl != null && videoUrl!.isNotEmpty) ||
      (storagePath != null && storagePath!.isNotEmpty) ||
      isGoogleDrive;

  /// Whether this video is hosted on Google Drive
  bool get isGoogleDrive {
    if (videoUrl == null || videoUrl!.isEmpty) return false;
    final v = videoUrl!.toLowerCase();
    return v.contains('drive.google.com') || v.contains('docs.google.com');
  }

  /// Extracts the Google Drive file ID if present
  String get googleDriveFileId {
    if (!isGoogleDrive || videoUrl == null) return '';
    final url = videoUrl!;
    // Match /file/d/<id>/
    final dRegex = RegExp(r'/file/d/([a-zA-Z0-9_-]+)');
    final dMatch = dRegex.firstMatch(url);
    if (dMatch != null && dMatch.groupCount >= 1) {
      return dMatch.group(1) ?? '';
    }
    // Match id=<id>
    final idRegex = RegExp(r'[?&]id=([a-zA-Z0-9_-]+)');
    final idMatch = idRegex.firstMatch(url);
    if (idMatch != null && idMatch.groupCount >= 1) {
      return idMatch.group(1) ?? '';
    }
    return '';
  }

  /// Returns direct streaming/download URL for Google Drive
  String get googleDriveDirectUrl {
    final fileId = googleDriveFileId;
    if (fileId.isEmpty) return videoUrl ?? '';
    return 'https://drive.google.com/uc?export=download&id=$fileId';
  }

  /// Returns the streaming URL, resolving Supabase Storage bucket and Google Drive if necessary
  String get streamUrl {
    if (isGoogleDrive) {
      return googleDriveDirectUrl;
    }
    if (videoUrl != null && videoUrl!.isNotEmpty) {
      return videoUrl!;
    }
    if (storagePath != null && storagePath!.isNotEmpty) {
      try {
        return Supabase.instance.client.storage.from('videos').getPublicUrl(storagePath!);
      } catch (_) {}
    }
    return '';
  }

  /// Returns the 16:9 Subject Cover Banner URL from database (`cover_image_url`) or local cache.
  /// When offline or unavailable, returns empty string so UI displays "Failed to load / Field loading"
  /// without injecting random sample stock images.
  String get effectiveCoverUrl {
    if (localThumbnailPath != null && localThumbnailPath!.isNotEmpty) {
      return localThumbnailPath!;
    }
    if (coverImageUrl != null && coverImageUrl!.isNotEmpty) {
      return coverImageUrl!;
    }
    if (customThumbnailUrl != null && customThumbnailUrl!.isNotEmpty) {
      return customThumbnailUrl!;
    }
    return '';
  }

  /// Returns the best available thumbnail (prioritizing local offline thumbnail if downloaded)
  String get thumbnailUrl {
    if (localThumbnailPath != null && localThumbnailPath!.isNotEmpty) {
      return localThumbnailPath!;
    }
    if (customThumbnailUrl != null && customThumbnailUrl!.isNotEmpty) {
      return customThumbnailUrl!;
    }
    if (coverImageUrl != null && coverImageUrl!.isNotEmpty) {
      return coverImageUrl!;
    }
    String yid = youtubeVideoId;
    if (yid.isNotEmpty) {
      return 'https://img.youtube.com/vi/$yid/hqdefault.jpg';
    }
    return '';
  }

  /// Returns the local offline file path if downloaded, otherwise the stream URL
  String get effectivePlaybackPath {
    if (localFilePath != null && localFilePath!.isNotEmpty) {
      return localFilePath!;
    }
    return streamUrl;
  }

  /// Returns the extracted 11-character YouTube Video ID if present
  String get youtubeId {
    if (youtubeVideoId.isNotEmpty) return youtubeVideoId;
    if (videoUrl != null && videoUrl!.isNotEmpty) {
      final RegExp regExp = RegExp(
        r'(?:youtube\.com\/(?:[^\/]+\/.+\/|(?:v|e(?:mbed)?)\/|.*[?&]v=)|youtu\.be\/)([^"&?\/\s]{11})',
        caseSensitive: false,
      );
      final match = regExp.firstMatch(videoUrl!);
      if (match != null && match.groupCount >= 1) {
        return match.group(1) ?? '';
      }
    }
    return '';
  }

  /// Returns true if the given string is a valid 11-character YouTube ID
  static bool isValidYoutubeId(String? id) {
    if (id == null || id.trim().isEmpty) return false;
    return RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id.trim());
  }

  /// Alias for defaultSubjectCoverUrl used across subject & unit cover screens
  static String defaultCoverForSubject(String subjectName) =>
      defaultSubjectCoverUrl(subjectName);

  /// Curated high-resolution 16:9 cover images per subject when database cover_image_url is not yet set
  static String defaultSubjectCoverUrl(String subjectName) {
    final subjectLower = subjectName.toLowerCase();
    if (subjectLower.contains('physics') || subjectLower.contains('ፊዚክስ')) {
      return 'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('math') || subjectLower.contains('ሒሳብ')) {
      return 'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('chem') || subjectLower.contains('ኬሚስትሪ')) {
      return 'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('bio') || subjectLower.contains('ባዮሎጂ')) {
      return 'https://images.unsplash.com/photo-1530026405186-ed1f139313f8?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('eng') || subjectLower.contains('እንግሊዝኛ')) {
      return 'https://images.unsplash.com/photo-1457369804613-52c61a468e7d?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('econ') || subjectLower.contains('ኢኮኖሚክስ')) {
      return 'https://images.unsplash.com/photo-1611974789855-9c2a0a7236a3?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('geo') || subjectLower.contains('ጂኦግራፊ')) {
      return 'https://images.unsplash.com/photo-1524661135-423995f22d0b?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('hist') || subjectLower.contains('ታሪክ')) {
      return 'https://images.unsplash.com/photo-1461360370896-922624d12aa1?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('it') || subjectLower.contains('information') || subjectLower.contains('አይቲ')) {
      return 'https://images.unsplash.com/photo-1526374965328-7f61d4dc18c5?w=1200&auto=format&fit=crop&q=85';
    }
    if (subjectLower.contains('civic') || subjectLower.contains('ሥነ-ዜጋ') || subjectLower.contains('ሞራል')) {
      return 'https://images.unsplash.com/photo-1523240795612-9a054b0db644?w=1200&auto=format&fit=crop&q=85';
    }
    return 'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=1200&auto=format&fit=crop&q=85';
  }
}

