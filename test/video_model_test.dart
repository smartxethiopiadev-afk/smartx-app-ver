import 'package:flutter_test/flutter_test.dart';
import 'package:smart_learn_ethiopian/models/video_model.dart';

void main() {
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

    test('VideoModel.fromJson safely handles null and malformed types without crashing', () {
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
  });
}
