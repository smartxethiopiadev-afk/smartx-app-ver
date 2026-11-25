import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ethio_concept_center/models/entrance_exam_models.dart';
import 'package:ethio_concept_center/models/question_model.dart';
import 'package:ethio_concept_center/services/content_support_service.dart';
import 'package:ethio_concept_center/services/credential_auth_service.dart';
import 'package:ethio_concept_center/services/device_session_service.dart';
import 'package:ethio_concept_center/services/entrance_exam_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SharedPreferences Offline Storage (EntranceExamDb)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('saves, reads, and deletes Grade 12 subject questions using SharedPreferences only', () async {
      final sampleQuestions = [
        QuestionModel(
          id: 'g12_phys_01',
          grade: 12,
          subject: 'Physics',
          questionNumber: 1,
          orderIndex: 1,
          questionText: 'What is Newton second law?',
          options: [
            QuestionOption(key: 'A', text: 'F = ma', isCorrect: true),
            QuestionOption(key: 'B', text: 'E = mc^2', isCorrect: false),
          ],
          explanation: 'Force equals mass times acceleration.',
          examCategory: 'entrance_12',
        ),
      ];

      await EntranceExamDb.saveSubjectQuestions(
        subject: 'Physics',
        stream: 'Natural',
        questions: sampleQuestions,
      );

      final loaded = await EntranceExamDb.getOfflineSubjectQuestions('Physics');
      expect(loaded.length, 1);
      expect(loaded.first.id, 'g12_phys_01');
      expect(loaded.first.options.first.isCorrect, true);

      final statuses = await EntranceExamDb.getStreamStatuses(EntranceStream.natural);
      expect(statuses['Physics']?.isDownloaded, true);
      expect(statuses['Physics']?.questionCount, 1);

      await EntranceExamDb.deleteOfflineSubject('Physics');
      final afterDelete = await EntranceExamDb.getOfflineSubjectQuestions('Physics');
      expect(afterDelete, isEmpty);
    });

    test('tracks local exam results and pending online sync cleanly', () async {
      final submission = EntranceExamSubmission(
        subject: 'Mathematics',
        stream: 'Natural',
        scorePercent: 85,
        correctCount: 17,
        totalQuestions: 20,
        timeSpentSeconds: 610,
        submittedAt: DateTime.utc(2026, 5, 1),
        isSynced: false,
      );

      await EntranceExamDb.saveLocalResult(submission);

      final pending = await EntranceExamDb.getPendingSyncSubmissions();
      expect(pending.length, 1);
      expect(pending.first.subject, 'Mathematics');
      expect(pending.first.scorePercent, 85);

      await EntranceExamDb.markResultSynced('Mathematics');
      final afterSync = await EntranceExamDb.getPendingSyncSubmissions();
      expect(afterSync, isEmpty);
    });
  });

  group('Single-Device Security & Persistent Device ID', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('persistent device ID stays consistent across clearLocalBinding (logout)', () async {
      final firstId = await DeviceService.getPersistentDeviceId();
      expect(firstId, startsWith('dev_'));

      await DeviceService.clearLocalBinding();
      final afterLogoutId = await DeviceService.getPersistentDeviceId();
      expect(afterLogoutId, firstId);
    });

    test('device lock message matches exact prompt wording', () {
      expect(
        CredentialAuthService.deviceBlockedMessage,
        'Account active on another device. Please log out from your previous device first',
      );
    });

    test('SessionService holds no session token when unauthenticated and logout clears session state', () async {
      // Unauthenticated user must never be issued a local session token
      expect(await SessionService.getSessionToken(), isEmpty);
      expect(await SessionService.getOrCreateSessionToken(), isEmpty);

      // Simulate an authenticated session
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_authenticated', true);
      await prefs.setString('active_session_token', 'test-session-token-123');
      await prefs.setString('device_session_token', 'test-session-token-123');
      await prefs.setString('student_phone', '+251912345678');

      expect(await CredentialAuthService.isAuthenticated(), isTrue);
      expect(await SessionService.getSessionToken(), 'test-session-token-123');

      final deviceIdBeforeLogout = await DeviceService.getPersistentDeviceId();

      // Logout must wipe session tokens and auth flags
      await CredentialAuthService.logout();

      expect(await CredentialAuthService.isAuthenticated(), isFalse);
      expect(await SessionService.getSessionToken(), isEmpty);
      expect(prefs.getString('active_session_token'), isNull);
      expect(prefs.getString('device_session_token'), isNull);
      expect(prefs.getString('student_phone'), isNull);
      // Persistent device ID remains intact for device tracking
      expect(await DeviceService.getPersistentDeviceId(), deviceIdBeforeLogout);
    });

    test('PricePlanService contains no hardcoded sample pricing fallback HTML', () {
      expect(PricePlanService.getDefaultWhitePricingHtml(), isEmpty);
      expect(PricePlanService.getDefaultWhitePricingHtml(grade: 12), isEmpty);
    });
  });
}
