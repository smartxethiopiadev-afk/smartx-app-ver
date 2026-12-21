import 'package:supabase_flutter/supabase_flutter.dart';

class VideoModel {
  final String id;
  final int grade;
  final String subject;
  final int unitNumber;
  final int partNumber;
  final String title;
  final String? videoUrl;
  final String? playLink;
  final String? downloadLink;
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
    this.playLink,
    this.downloadLink,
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

  static String? _cleanNullableUrl(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    return s;
  }

  /// Resolves a database thumbnail/cover value to a loadable URL.
  /// Supports full HTTP(S) links (such as Supabase Storage public URLs),
  /// local file paths, or relative storage object paths inside `thumbnails`.
  static String? resolveThumbnailUrl(dynamic raw) {
    final s = _cleanNullableUrl(raw);
    if (s == null) return null;
    final lower = s.toLowerCase();
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        s.startsWith('/')) {
      return s;
    }
    try {
      final String cleanPath =
          s.startsWith('thumbnails/') ? s.substring('thumbnails/'.length) : s;
      return Supabase.instance.client.storage
          .from('thumbnails')
          .getPublicUrl(cleanPath);
    } catch (_) {
      return s;
    }
  }

  /// Extracts an 11-character YouTube Video ID from watch, youtu.be, embed, shorts, or live URLs.
  static String extractYoutubeIdFromUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) return '';
    final url = rawUrl.trim();
    if (isValidYoutubeId(url)) return url;

    final RegExp regExp = RegExp(
   r'(?:youtube(?:-nocookie)?\.com\/(?:watch\?(?:.*&)?v=|embed\/|v\/|shorts\/|live\/)|youtu\.be\/)([a-zA-Z0-9_-]{11})',
      caseSensitive: false,
    );
    final match = regExp.firstMatch(url);
    if (match != null && match.groupCount >= 1) {
      return match.group(1) ?? '';
    }
    return '';
  }

  /// Subjects used by app guide / motivation videos (not school subjects).
  static bool isAppContentSubject(String subject) {
    final s = subject.toLowerCase();
    return s.contains('motivation') ||
        s.contains('ተነሳሽነት') ||
        s.contains('tutorial') ||
        s.contains('መተግበሪያ') ||
        s.contains('አጠቃቀም');
  }

  factory VideoModel.fromJson(Map<String, dynamic> json) {
    final String ytid = _cleanNullableUrl(json['youtube_video_id']) ?? '';
    final String? sPath = _cleanNullableUrl(json['storage_path']);
    final String? pLink = _cleanNullableUrl(json['play_link']) ??
        _cleanNullableUrl(json['playLink']);
    final String? dLink = _cleanNullableUrl(json['download_url']) ??
        _cleanNullableUrl(json['download_link']) ??
        _cleanNullableUrl(json['downloadLink']);
    String? vUrl = _cleanNullableUrl(json['video_url']) ??
        _cleanNullableUrl(json['direct_video_url']) ??
        _cleanNullableUrl(json['hls_url']);
    final String? cUrl = resolveThumbnailUrl(json['cover_image_url']) ??
        resolveThumbnailUrl(json['cover_url']) ??
        resolveThumbnailUrl(json['subject_cover_url']) ??
        resolveThumbnailUrl(json['banner_url']);
    final String? tUrl = resolveThumbnailUrl(json['thumbnail_url']) ??
        resolveThumbnailUrl(json['thumbnail']) ??
        resolveThumbnailUrl(json['thumbnail_link']) ??
        resolveThumbnailUrl(json['image_url']) ??
        resolveThumbnailUrl(json['custom_thumbnail_url']) ??
        cUrl;

    // If videoUrl is empty but storage_path exists in Supabase Storage
    if ((vUrl == null || vUrl.isEmpty) && sPath != null && sPath.isNotEmpty) {
      try {
        vUrl =
            Supabase.instance.client.storage.from('videos').getPublicUrl(sPath);
      } catch (_) {}
    }

    final String title = json['title']?.toString() ?? '';
    final String? description = json['description']?.toString() ??
        json['desc']?.toString() ??
        json['details']?.toString();
    final String subjectStr = json['subject']?.toString() ?? '';
    // App guide / motivation videos must never be treated as grade lessons,
    // even when the database row carries a grade number.
    const appTypes = {'how_to_start', 'motivation', 'app_tutorial'};
    final String contentType =
        json['content_type']?.toString().toLowerCase().trim() ?? '';
    final bool isAppContent =
        appTypes.contains(contentType) || isAppContentSubject(subjectStr);

    final String parsedType = (appTypes.contains(contentType)
            ? contentType
            : null) ??
        json['video_type']?.toString() ??
        json['material_type']?.toString() ??
        json['type']?.toString() ??
        json['category']?.toString() ??
        (contentType == 'video' && !isAppContent ? 'video' : null) ??
        (title.toLowerCase().contains('start') ||
                title.toLowerCase().contains('እንዴት')
            ? 'how_to_start'
            : (title.toLowerCase().contains('motiv') ||
                    title.toLowerCase().contains('ተነሳሽነት')
                ? 'motivation'
                : 'how_to_start'));

    final String subjectLower = subjectStr.toLowerCase();
    final bool isTutorialOrMotivation = parsedType == 'how_to_start' ||
        parsedType == 'motivation' ||
        subjectLower.contains('tutorial') ||
        subjectLower.contains('መተግበሪያ') ||
        subjectLower.contains('አጠቃቀም');

    int resolvedGrade;
    if (isAppContent) {
      resolvedGrade = 0;
    } else if (json['grade'] is int) {
      resolvedGrade = json['grade'] as int;
    } else if (json['grade'] != null &&
        int.tryParse(json['grade'].toString()) != null) {
      resolvedGrade = int.parse(json['grade'].toString());
    } else {
      resolvedGrade = isTutorialOrMotivation ? 0 : 9;
    }

    return VideoModel(
      id: json['id']?.toString() ?? '',
      grade: resolvedGrade,
      subject: subjectStr,
      unitNumber: json['unit_number'] is int
          ? json['unit_number']
          : int.tryParse(json['unit_number']?.toString() ?? '1') ?? 1,
      partNumber: json['part_number'] is int
          ? json['part_number']
          : int.tryParse(json['part_number']?.toString() ?? '1') ?? 1,
      title: title,
      description: description,
      videoUrl: vUrl,
      playLink: pLink,
      downloadLink: dLink,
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
      localFilePath:
          json['local_file_path']?.toString() ?? json['localPath']?.toString(),
      localThumbnailPath: json['local_thumbnail_path']?.toString() ??
          json['localThumbnailPath']?.toString(),
      fileSize: json['file_size'] is int
          ? json['file_size']
          : int.tryParse(json['file_size']?.toString() ?? ''),
      isFavorite: json['is_favorite'] == true ||
          json['isFavorite'] == true ||
          (json['favorite'] == true),
      pricePlanHtml: json['price_plan_html']?.toString() ??
          json['pricePlanHtml']?.toString(),
      bankAccountInfo: json['bank_account_info']?.toString() ??
          json['bankAccountInfo']?.toString(),
      telegramAdminUrl: json['telegram_admin_url']?.toString() ??
          json['telegramAdminUrl']?.toString(),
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
      'play_link': playLink,
      'download_url': downloadLink,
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
    String? playLink,
    String? downloadLink,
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
      playLink: playLink ?? this.playLink,
      downloadLink: downloadLink ?? this.downloadLink,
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
    if (vt == 'motivation' ||
        vt.contains('motiv') ||
        vt.contains('inspire') ||
        vt.contains('advice') ||
        vt.contains('tip')) {
      return true;
    }
    if (t.contains('motiv') ||
        t.contains('ተነሳሽነት') ||
        t.contains('ሞራል') ||
        t.contains('ምክር') ||
        t.contains('ጥናት ዘዴ') ||
        t.contains('study tips')) {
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
    if (vt == 'how_to_start' ||
        vt.contains('start') ||
        vt.contains('tutorial') ||
        vt.contains('guide') ||
        vt.contains('onboarding')) {
      return true;
    }
    if (t.contains('start') ||
        t.contains('እንዴት') ||
        t.contains('መመሪያ') ||
        t.contains('አጠቃቀም') ||
        t.contains('tutorial')) {
      return true;
    }
    if (desc.contains('እንዴት') ||
        desc.contains('መመሪያ') ||
        desc.contains('how to')) {
      return true;
    }
    return false;
  }

  /// Returns true if this video has a downloaded local file
  bool get isOfflineDownloaded =>
      localFilePath != null && localFilePath!.isNotEmpty;

  /// Returns true if this video is unlocked by default (e.g. Unit 1 content)
  bool get isUnlocked => unitNumber <= 1;

  /// Returns true if this video has a playable link or direct stream URL
  bool get hasDirectStream =>
      (playLink != null && playLink!.trim().isNotEmpty) ||
      (videoUrl != null && videoUrl!.trim().isNotEmpty) ||
      (downloadLink != null && downloadLink!.trim().isNotEmpty) ||
      (storagePath != null && storagePath!.trim().isNotEmpty) ||
      youtubeId.isNotEmpty ||
      isGoogleDrive;

  static bool _isGoogleDriveUrl(String? url) {
    if (url == null || url.isEmpty) return false;
    final v = url.toLowerCase();
    return v.contains('drive.google.com') || v.contains('docs.google.com');
  }

  static bool _isYoutubeUrlString(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final lower = url.toLowerCase();
    return extractYoutubeIdFromUrl(url).isNotEmpty ||
        lower.contains('youtube.com') ||
        lower.contains('youtu.be');
  }

  static String _resolveDirectFileUrl(String url) {
    final trimmed = url.trim();
    if (!_isGoogleDriveUrl(trimmed)) return trimmed;
    final fileId = _extractGoogleDriveFileId(trimmed);
    if (fileId.isEmpty) return trimmed;
    return 'https://drive.google.com/uc?export=download&id=$fileId&confirm=t';
  }

  static String _extractGoogleDriveFileId(String source) {
    final dRegex = RegExp(r'/file/d/([a-zA-Z0-9_-]+)');
    final dMatch = dRegex.firstMatch(source);
    if (dMatch != null && dMatch.groupCount >= 1) {
      return dMatch.group(1) ?? '';
    }
    final idRegex = RegExp(r'[?&]id=([a-zA-Z0-9_-]+)');
    final idMatch = idRegex.firstMatch(source);
    if (idMatch != null && idMatch.groupCount >= 1) {
      return idMatch.group(1) ?? '';
    }
    return '';
  }

  String? get _primaryPlaybackSource {
    if (playLink != null && playLink!.trim().isNotEmpty) {
      return playLink!.trim();
    }
    if (videoUrl != null && videoUrl!.trim().isNotEmpty) {
      return videoUrl!.trim();
    }
    if (downloadLink != null && downloadLink!.trim().isNotEmpty) {
      return downloadLink!.trim();
    }
    return null;
  }

  /// Whether this video is hosted on Google Drive
  bool get isGoogleDrive => _isGoogleDriveUrl(_primaryPlaybackSource);

  /// Extracts the Google Drive file ID if present
  String get googleDriveFileId {
    final source = _primaryPlaybackSource;
    if (!_isGoogleDriveUrl(source) || source == null) return '';
    return _extractGoogleDriveFileId(source);
  }

  /// Returns direct streaming/download URL for Google Drive
  String get googleDriveDirectUrl {
    final fileId = googleDriveFileId;
    if (fileId.isEmpty) return _primaryPlaybackSource ?? '';
    return 'https://drive.google.com/uc?export=download&id=$fileId&confirm=t';
  }

  /// Returns web preview/watch URL for Google Drive
  String get googleDrivePreviewUrl {
    final fileId = googleDriveFileId;
    if (fileId.isEmpty) return _primaryPlaybackSource ?? '';
    return 'https://drive.google.com/file/d/$fileId/view';
  }

  /// Returns the streaming/playback URL, prioritizing `play_link` over `video_url`, `download_url`, Supabase Storage, and YouTube.
  String get streamUrl {
    if (isGoogleDrive) {
      return googleDriveDirectUrl;
    }
    final primary = _primaryPlaybackSource;
    if (primary != null && primary.isNotEmpty) {
      return primary;
    }
    if (storagePath != null && storagePath!.trim().isNotEmpty) {
      try {
        return Supabase.instance.client.storage
            .from('videos')
            .getPublicUrl(storagePath!.trim());
      } catch (_) {}
    }
    if (youtubeVideoId.trim().isNotEmpty) {
      return 'https://www.youtube.com/watch?v=${youtubeVideoId.trim()}';
    }
    return '';
  }

  /// Direct (non-YouTube) playable file URL, e.g. a Hugging Face / Supabase
  /// file link. Preferred over any YouTube link so lessons play inside the app.
  String get directStreamUrl {
    for (final c in [playLink, videoUrl, downloadLink]) {
      final v = c?.trim();
      if (v != null && v.isNotEmpty && !_isYoutubeUrlString(v)) {
        return _isGoogleDriveUrl(v) ? _resolveDirectFileUrl(v) : v;
      }
    }
    if (storagePath != null && storagePath!.trim().isNotEmpty) {
      try {
        return Supabase.instance.client.storage
            .from('videos')
            .getPublicUrl(storagePath!.trim());
      } catch (_) {}
    }
    return '';
  }

  /// True when a direct (non-YouTube) file link exists for in-app playback.
  bool get hasDirectFile => directStreamUrl.isNotEmpty;

  /// Returns the dedicated offline download URL, prioritizing `download_url` / `download_link`,
  /// then non-YouTube `video_url`, then Supabase `storage_path`, and falling back to non-YouTube `play_link`.
  String get downloadUrl {
    final d = downloadLink?.trim();
    if (d != null && d.isNotEmpty && !_isYoutubeUrlString(d)) {
      return _resolveDirectFileUrl(d);
    }
    final v = videoUrl?.trim();
    if (v != null && v.isNotEmpty && !_isYoutubeUrlString(v)) {
      return _resolveDirectFileUrl(v);
    }
    if (storagePath != null && storagePath!.trim().isNotEmpty) {
      try {
        final sUrl = Supabase.instance.client.storage
            .from('videos')
            .getPublicUrl(storagePath!.trim());
        if (sUrl.trim().isNotEmpty) return sUrl.trim();
      } catch (_) {}
    }
    final p = playLink?.trim();
    if (p != null && p.isNotEmpty && !_isYoutubeUrlString(p)) {
      return _resolveDirectFileUrl(p);
    }
    return '';
  }

  /// True when a direct downloadable file URL (MP4 / Google Drive / Supabase Storage) is available.
  bool get hasDownloadableFile => downloadUrl.isNotEmpty;

  /// True when downloading must be blocked (e.g., YouTube-only video with no separate download_url/video_url).
  bool get isDownloadBlocked => !hasDownloadableFile && isYoutubeVideo;

  /// Returns the 16:9 Cover / Thumbnail URL from database (`thumbnail_url` / `cover_image_url`),
  /// auto-derived YouTube thumbnail, or default subject 16:9 banner.
  String get effectiveCoverUrl {
    if (localThumbnailPath != null && localThumbnailPath!.trim().isNotEmpty) {
      return localThumbnailPath!.trim();
    }
    if (customThumbnailUrl != null && customThumbnailUrl!.trim().isNotEmpty) {
      return customThumbnailUrl!.trim();
    }
    if (coverImageUrl != null && coverImageUrl!.trim().isNotEmpty) {
      return coverImageUrl!.trim();
    }
    final yid = youtubeId;
    if (yid.isNotEmpty) {
      return 'https://img.youtube.com/vi/$yid/hqdefault.jpg';
    }
    return defaultSubjectCoverUrl(subject);
  }

  /// Returns the best available thumbnail (prioritizing local offline thumbnail, then DB thumbnail, then YouTube thumbnail)
  String get thumbnailUrl {
    if (localThumbnailPath != null && localThumbnailPath!.trim().isNotEmpty) {
      return localThumbnailPath!.trim();
    }
    if (customThumbnailUrl != null && customThumbnailUrl!.trim().isNotEmpty) {
      return customThumbnailUrl!.trim();
    }
    if (coverImageUrl != null && coverImageUrl!.trim().isNotEmpty) {
      return coverImageUrl!.trim();
    }
    final yid = youtubeId;
    if (yid.isNotEmpty) {
      return 'https://img.youtube.com/vi/$yid/hqdefault.jpg';
    }
    return defaultSubjectCoverUrl(subject);
  }

  /// Returns the local offline file path if downloaded, otherwise the stream URL
  String get effectivePlaybackPath {
    if (localFilePath != null && localFilePath!.isNotEmpty) {
      return localFilePath!;
    }
    return streamUrl;
  }

  /// Returns the extracted 11-character YouTube Video ID if present in youtubeVideoId, play_link, or video_url
  String get youtubeId {
   final fromField = extractYoutubeIdFromUrl(youtubeVideoId);
    if (fromField.isNotEmpty) return fromField; 
    final fromPlayLink = extractYoutubeIdFromUrl(playLink);
    if (fromPlayLink.isNotEmpty) return fromPlayLink;
    final fromVideoUrl = extractYoutubeIdFromUrl(videoUrl);
    if (fromVideoUrl.isNotEmpty) return fromVideoUrl;
    return '';
  }

  /// True when the playback source is a YouTube link/ID
  bool get isYoutubeVideo {
    if (youtubeId.isNotEmpty) return true;
    final p = (playLink ?? '').toLowerCase();
    final v = (videoUrl ?? '').toLowerCase();
    return p.contains('youtube.com') ||
        p.contains('youtu.be') ||
        v.contains('youtube.com') ||
        v.contains('youtu.be');
  }

  /// Returns true if the given string is a valid 11-character YouTube ID
  static bool isValidYoutubeId(String? id) {
    if (id == null || id.trim().isEmpty) return false;
    return RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id.trim());
  }

  /// Alias for defaultSubjectCoverUrl used across subject & unit cover screens
  static String defaultCoverForSubject(String subjectName) =>
      defaultSubjectCoverUrl(subjectName);

  /// Returns standard 16:9 Subject Cover URL for curriculum subjects
  static String defaultSubjectCoverUrl(String subjectName) {
    final s = subjectName.trim().toLowerCase();
    if (s.contains('math')) {
      return 'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1200&auto=format&fit=crop&q=85';
    } else if (s.contains('phys')) {
      return 'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=1200&auto=format&fit=crop&q=85';
    } else if (s.contains('chem')) {
      return 'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=1200&auto=format&fit=crop&q=85';
    } else if (s.contains('bio')) {
      return 'https://images.unsplash.com/photo-1530497610245-94d3c16cda28?w=1200&auto=format&fit=crop&q=85';
    } else if (s.contains('hist')) {
      return 'https://images.unsplash.com/photo-1461360370896-922624d12aa1?w=1200&auto=format&fit=crop&q=85';
    } else if (s.contains('geo')) {
      return 'https://images.unsplash.com/photo-1524661135-423995f22d0b?w=1200&auto=format&fit=crop&q=85';
    } else if (s.contains('econ')) {
      return 'https://images.unsplash.com/photo-1611974789855-9c2a0a7236a3?w=1200&auto=format&fit=crop&q=85';
    } else if (s.contains('eng')) {
      return 'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?w=1200&auto=format&fit=crop&q=85';
    }
    return 'https://images.unsplash.com/photo-1523240795612-9a054b0db644?w=1200&auto=format&fit=crop&q=85';
  }
}
