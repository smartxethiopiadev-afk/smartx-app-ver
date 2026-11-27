import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ethio_concept_center/services/subscription_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SubscriptionService.init();
    await SubscriptionService.setUnlockedPackages([]);
  });

  group('Multi-Grade & Multi-Subject SubscriptionService Tests', () {
    test('1. Dynamic Package Array Append without overwriting existing packages', () async {
      // Step A: Student unlocks Grade 9 Physics
      await SubscriptionService.unlockPackage('pkg_g9_physics');
      var unlocked = SubscriptionService.getUnlockedPackagesSync();
      expect(unlocked.contains('pkg_g9_physics'), isTrue);
      expect(unlocked.length, equals(1));

      // Step B: Student purchases Grade 12 Mathematics
      await SubscriptionService.unlockPackage('pkg_g12_mathematics');
      unlocked = SubscriptionService.getUnlockedPackagesSync();

      // Verify BOTH packages are preserved
      expect(unlocked.contains('pkg_g9_physics'), isTrue);
      expect(unlocked.contains('pkg_g12_mathematics'), isTrue);
      expect(unlocked.length, equals(2));

      // Step C: Verify via applyActiveSubscription with mergeExisting: true
      await SubscriptionService.applyActiveSubscription(
        packages: ['pkg_g10_chemistry'],
        mergeExisting: true,
      );
      unlocked = SubscriptionService.getUnlockedPackagesSync();
      expect(unlocked.contains('pkg_g9_physics'), isTrue);
      expect(unlocked.contains('pkg_g12_mathematics'), isTrue);
      expect(unlocked.contains('pkg_g10_chemistry'), isTrue);
      expect(unlocked.length, equals(3));
    });

    test('2. Access Verification Rules: Subject-specific and Grade-wide packs', () async {
      await SubscriptionService.unlockPackage('pkg_g9_physics');
      await SubscriptionService.unlockPackage('pkg_g12_mathematics');

      // Grade 9 Physics is unlocked
      expect(SubscriptionService.isGradeUnlockedSync(9, subject: 'Physics'), isTrue);
      expect(SubscriptionService.isGradeUnlockedSync(9, subject: 'physics'), isTrue);

      // Grade 12 Mathematics is unlocked
      expect(SubscriptionService.isGradeUnlockedSync(12, subject: 'Mathematics'), isTrue);
      expect(SubscriptionService.isGradeUnlockedSync(12, subject: 'Math'), isTrue);

      // Unowned subjects in same or different grades remain locked
      expect(SubscriptionService.isGradeUnlockedSync(9, subject: 'Biology'), isFalse);
      expect(SubscriptionService.isGradeUnlockedSync(12, subject: 'History'), isFalse);
      expect(SubscriptionService.isGradeUnlockedSync(10, subject: 'Chemistry'), isFalse);

      // Master all-inclusive unlocks everything across all grades
      await SubscriptionService.unlockPackage('pkg_all_grades');
      expect(SubscriptionService.isGradeUnlockedSync(9, subject: 'Biology'), isTrue);
      expect(SubscriptionService.isGradeUnlockedSync(10, subject: 'Chemistry'), isTrue);
      expect(SubscriptionService.isGradeUnlockedSync(11, subject: 'Civics'), isTrue);
      expect(SubscriptionService.isGradeUnlockedSync(12, subject: 'History'), isTrue);
    });

    test('3. Core Business Rule: Unit 1 is ALWAYS 100% FREE; Unit 2+ requires unlock', () async {
      // No packages unlocked initially
      await SubscriptionService.setUnlockedPackages([]);

      // Unit 1 is FREE for all grades and subjects without any package
      expect(SubscriptionService.isUnitAccessibleSync(9, 1, subject: 'Physics'), isTrue);
      expect(SubscriptionService.isUnitAccessibleSync(10, 1, subject: 'Chemistry'), isTrue);
      expect(SubscriptionService.isUnitAccessibleSync(11, 1, subject: 'Biology'), isTrue);
      expect(SubscriptionService.isUnitAccessibleSync(12, 1, subject: 'Mathematics'), isTrue);

      // Unit 2+ is LOCKED when student has no package
      expect(SubscriptionService.isUnitAccessibleSync(9, 2, subject: 'Physics'), isFalse);
      expect(SubscriptionService.isUnitAccessibleSync(12, 2, subject: 'Mathematics'), isFalse);

      // When student unlocks Grade 12 Mathematics:
      await SubscriptionService.unlockPackage('pkg_g12_mathematics');

      // Unit 2+ of Grade 12 Math is now ACCESSIBLE
      expect(SubscriptionService.isUnitAccessibleSync(12, 2, subject: 'Mathematics'), isTrue);
      expect(SubscriptionService.isUnitAccessibleSync(12, 5, subject: 'Mathematics'), isTrue);

      // Unit 2+ of unowned subjects remain LOCKED
      expect(SubscriptionService.isUnitAccessibleSync(12, 2, subject: 'Physics'), isFalse);
      expect(SubscriptionService.isUnitAccessibleSync(9, 2, subject: 'Physics'), isFalse);
    });

    test('4. Expiration Logic: Adding new package preserves/extends active subscription', () async {
      const initialDuration = Duration(days: 300);
      await SubscriptionService.applyActiveSubscription(
        packages: ['pkg_g9_physics'],
        duration: initialDuration,
      );

      final firstExpiry = await SubscriptionService.getSubscriptionExpiresAt();
      expect(firstExpiry, isNotNull);

      // Now student activates a 30-day package:
      // Expiration must NOT be shortened to 30 days; it must preserve the 300-day expiry
      await SubscriptionService.applyActiveSubscription(
        packages: ['pkg_g12_mathematics'],
        duration: const Duration(days: 30),
        mergeExisting: true,
      );

      final secondExpiry = await SubscriptionService.getSubscriptionExpiresAt();
      expect(secondExpiry, isNotNull);
      expect(
        secondExpiry!.isAtSameMomentAs(firstExpiry!) || secondExpiry.isAfter(firstExpiry),
        isTrue,
        reason: 'New shorter package must not prematurely shorten existing longer subscription',
      );

      // Both packages remain unlocked
      final packages = SubscriptionService.getUnlockedPackagesSync();
      expect(packages.contains('pkg_g9_physics'), isTrue);
      expect(packages.contains('pkg_g12_mathematics'), isTrue);
    });

    test('5. SharedPreferences offline persistence', () async {
      await SubscriptionService.setUnlockedPackages(['pkg_g9_physics', 'pkg_g12_mathematics']);

      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('smartx_unlocked_packages');
      expect(saved, containsAll(['pkg_g9_physics', 'pkg_g12_mathematics']));
    });

    test('6. applyStudentSubscriptionRecord syncs newly granted packages and resets on free', () async {
      await SubscriptionService.applyStudentSubscriptionRecord({
        'subscription_status': 'active',
        'unlocked_packages': ['pkg_grade_11', 'pkg_g12_physics'],
        'subscription_expires_at': DateTime.now().toUtc().add(const Duration(days: 90)).toIso8601String(),
      });

      expect(SubscriptionService.isGradeUnlockedSync(11), isTrue);
      expect(SubscriptionService.isGradeUnlockedSync(12, subject: 'Physics'), isTrue);
      expect(SubscriptionService.isGradeUnlockedSync(12, subject: 'Biology'), isFalse);

      // Admin grants an additional package and student re-syncs via login
      await SubscriptionService.applyStudentSubscriptionRecord({
        'subscription_status': 'active',
        'unlocked_packages': ['pkg_grade_11', 'pkg_g12_physics', 'pkg_g12_biology'],
        'subscription_expires_at': DateTime.now().toUtc().add(const Duration(days: 90)).toIso8601String(),
      });

      expect(SubscriptionService.isGradeUnlockedSync(12, subject: 'Biology'), isTrue);
      expect(SubscriptionService.getUnlockedPackagesSync().length, equals(3));

      // Reverting status to free clears unlocked packages cleanly
      await SubscriptionService.applyStudentSubscriptionRecord({
        'subscription_status': 'free',
        'unlocked_packages': <String>[],
      });
      expect(SubscriptionService.getUnlockedPackagesSync(), isEmpty);
      expect(SubscriptionService.isGradeUnlockedSync(11), isFalse);
    });
  });
}
