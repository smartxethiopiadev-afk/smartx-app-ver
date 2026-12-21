import 'package:flutter_test/flutter_test.dart';
import 'package:ethio_concept_center/models/entrance_exam_models.dart';
import 'package:ethio_concept_center/services/entrance_exam_service.dart';
import 'package:ethio_concept_center/services/student_progress_service.dart';

void main() {
  group('Grade 12 Entrance Exam Models & Rules', () {
    test('Natural stream has exact 6 requested subjects', () {
      final subjects =
          EntranceSubjectMeta.subjectsForStream(EntranceStream.natural)
              .map((s) => s.name)
              .toList();
      expect(
        subjects,
        ['English', 'Mathematics', 'SAT-Aptitude', 'Physics', 'Chemistry', 'Biology'],
      );
    });

    test('Social stream has exact 6 requested subjects', () {
      final subjects =
          EntranceSubjectMeta.subjectsForStream(EntranceStream.social)
              .map((s) => s.name)
              .toList();
      expect(
        subjects,
        ['English', 'Mathematics', 'SAT-Aptitude', 'History', 'Geography', 'Economics'],
      );
    });

    test('Freemium gate and countdown timing constants match spec', () {
      expect(EntranceExamService.freeQuestionLimit, 10);
      expect(EntranceExamService.secondsPerQuestion, 60);
    });

    test('StudentProgressDbRecord parses exam_12_score, exam_12_time_seconds, and report', () {
      final record = StudentProgressDbRecord.fromMap({
        'id': 'test_g12_physics',
        'student_phone': '0911223344',
        'student_name': 'Test Student',
        'grade': 12,
        'subject': 'Physics',
        'exam_12_score': 88,
        'exam_12_time_seconds': 2415,
        'report': 'Strong conceptual grasp on kinematics',
      });

      expect(record.exam12Score, 88);
      expect(record.exam12TimeSeconds, 2415);
      expect(record.report, 'Strong conceptual grasp on kinematics');
      expect(record.toMap()['exam_12_score'], 88);
      expect(record.toMap()['exam_12_time_seconds'], 2415);
      expect(record.toMap()['report'], 'Strong conceptual grasp on kinematics');
    });

    test('Leaderboard entry formats elapsed time accurately', () {
      const entry = EntranceLeaderboardEntry(
        rank: 1,
        studentPhone: '0911223344',
        studentName: 'Selam',
        stream: 'Natural',
        subject: 'Physics',
        scorePercent: 95,
        timeSpentSeconds: 185,
        correctCount: 57,
        totalQuestions: 60,
      );
      expect(entry.formattedTime, '03:05');
    });
  });

  group('Entrance subject list catalogue', () {
    test('General Aptitude, English & Mathematics are common to both streams', () {
      final common = EntranceCatalog.common.map((s) => s.name).toList();
      expect(common, ['SAT-Aptitude', 'English', 'Mathematics']);
    });

    test('Stream-only lists hold just their own department subjects', () {
      expect(
        EntranceCatalog.streamOnly(EntranceStream.natural).map((s) => s.name),
        ['Physics', 'Chemistry', 'Biology'],
      );
      expect(
        EntranceCatalog.streamOnly(EntranceStream.social).map((s) => s.name),
        ['History', 'Geography', 'Economics'],
      );
    });
  });
}
