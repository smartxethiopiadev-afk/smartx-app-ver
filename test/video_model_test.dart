import 'package:flutter_test/flutter_test.dart';
import 'package:ethio_concept_center/models/video_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VideoModel & Tutorial Tests (Anti-Crash Verification)', () {
    test('VideoModel.fromJson safely handles valid tutorial data', () {
      final json = {
        'id': 'tut_1',
        'grade': 0,
        'subject': 'Tutorial',
        'unit_number': 1,
        'part_number': 1,
        'title': 'How to start',
        'video_url': 'https://example.com/video.mp4',
        'video_type': 'how_to_start',
        'duration_text': '5 mins',
      };

      final model = VideoModel.fromJson(json);
      expect(model.id, equals('tut_1'));
      expect(model.title, equals('How to start'));
      expect(model.isHowToStart, isTrue);
      expect(model.isMotivation, isFalse);
    });

    test(
        'VideoModel.fromJson safely handles null and malformed types without crashing',
        () {
      final json = {
        'id': 12345, // int instead of string
        'grade': '12', // string instead of int
        'unit_number': null,
        'title': null,
        'video_type': 'motivation',
      };

      final model = VideoModel.fromJson(json);
      expect(model.id, equals('12345'));
      expect(model.grade, equals(12));
      expect(model.unitNumber, equals(1)); // fallback
      expect(model.title, isEmpty);
      expect(model.isMotivation, isTrue);
    });

    test('VideoModel.toJson serializes cleanly', () {
      final model = VideoModel(
        id: 'vid_123',
        grade: 12,
        subject: 'Mathematics',
        unitNumber: 2,
        partNumber: 3,
        title: 'Sequences & Series Part 3',
        videoUrl: 'https://example.com/stream.mp4',
        videoType: 'curriculum',
      );

      final json = model.toJson();
      expect(json['id'], equals('vid_123'));
      expect(json['grade'], equals(12));
      expect(json['subject'], equals('Mathematics'));
      expect(json['unit_number'], equals(2));
      expect(json['part_number'], equals(3));
    });

    test(
        'VideoModel supports cover_image_url column and effectiveCoverUrl for 16:9 Subject Cover Page',
        () {
      final json = {
        'id': 'vid_math_cover_1',
        'grade': 12,
        'subject': 'Mathematics',
        'unit_number': 1,
        'part_number': 1,
        'title': 'Unit 1: Sequences and Series - Part 1',
        'cover_image_url': 'https://example.com/math_cover_16_9.jpg',
        'video_url': 'https://example.com/math_u1_p1.mp4',
      };

      final model = VideoModel.fromJson(json);
      expect(model.coverImageUrl,
          equals('https://example.com/math_cover_16_9.jpg'));
      expect(model.effectiveCoverUrl,
          equals('https://example.com/math_cover_16_9.jpg'));
      expect(model.toJson()['cover_image_url'],
          equals('https://example.com/math_cover_16_9.jpg'));

      final fallbackCover = VideoModel.defaultSubjectCoverUrl('Physics');
      expect(fallbackCover, isNotEmpty);
      expect(fallbackCover, startsWith('https://'));

      final modelWithoutCover = VideoModel.fromJson({
        'id': 'vid_phys_no_cover',
        'grade': 12,
        'subject': 'Physics',
        'unit_number': 1,
        'part_number': 1,
        'title': 'Kinematics Part 1',
        'video_url': 'https://example.com/phys_u1_p1.mp4',
      });
      expect(modelWithoutCover.effectiveCoverUrl, equals(fallbackCover));
    });

    test(
        'VideoModel prioritizes play_link and derives YouTube thumbnails accurately',
        () {
      final json = {
        'id': 'vid_yt_play_1',
        'grade': 11,
        'subject': 'Physics',
        'unit_number': 1,
        'part_number': 1,
        'title': 'Vectors and Kinematics',
        'video_url': 'https://example.com/fallback.mp4',
        'play_link': 'https://youtu.be/dQw4w9WgXcQ',
      };

      final model = VideoModel.fromJson(json);
      expect(model.playLink, equals('https://youtu.be/dQw4w9WgXcQ'));
      expect(model.streamUrl, equals('https://youtu.be/dQw4w9WgXcQ'));
      expect(model.youtubeId, equals('dQw4w9WgXcQ'));
      expect(
        model.thumbnailUrl,
        equals('https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg'),
      );
      expect(
        model.effectiveCoverUrl,
        equals('https://img.youtube.com/vi/dQw4w9WgXcQ/hqdefault.jpg'),
      );
      expect(
          model.toJson()['play_link'], equals('https://youtu.be/dQw4w9WgXcQ'));
    });

    test(
        'VideoModel supports separate play_link and download_url/video_url links',
        () {
      final ytWithSeparateDownload = VideoModel.fromJson({
        'id': 'vid_sep_1',
        'grade': 12,
        'subject': 'Mathematics',
        'title': 'Calculus Part 1',
        'play_link': 'https://youtu.be/dQw4w9WgXcQ',
        'download_url': 'https://cdn.example.com/calculus_p1.mp4',
      });
      expect(ytWithSeparateDownload.streamUrl,
          equals('https://youtu.be/dQw4w9WgXcQ'));
      expect(ytWithSeparateDownload.downloadUrl,
          equals('https://cdn.example.com/calculus_p1.mp4'));
      expect(ytWithSeparateDownload.hasDownloadableFile, isTrue);
      expect(ytWithSeparateDownload.isDownloadBlocked, isFalse);

      final ytOnly = VideoModel.fromJson({
        'id': 'vid_yt_only',
        'grade': 0,
        'subject': 'Motivation',
        'video_type': 'motivation',
        'title': 'Study Motivation 1',
        'play_link': 'https://youtu.be/dQw4w9WgXcQ',
      });
      expect(ytOnly.downloadUrl, isEmpty);
      expect(ytOnly.hasDownloadableFile, isFalse);
      expect(ytOnly.isDownloadBlocked, isTrue);

      final driveDownloadFallback = VideoModel.fromJson({
        'id': 'vid_drive_sep',
        'grade': 0,
        'subject': 'Motivation',
        'video_type': 'motivation',
        'title': 'Study Motivation 2',
        'play_link': 'https://youtu.be/dQw4w9WgXcQ',
        'video_url':
            'https://drive.google.com/file/d/1AbCDefGhIJkLMnOpQRstuVWxyz/view',
      });
      expect(
        driveDownloadFallback.downloadUrl,
        equals(
            'https://drive.google.com/uc?export=download&id=1AbCDefGhIJkLMnOpQRstuVWxyz&confirm=t'),
      );
      expect(driveDownloadFallback.isDownloadBlocked, isFalse);
    });
  });
}
