import 'package:flutter_test/flutter_test.dart';
import 'package:ethio_concept_center/services/device_session_service.dart';

void main() {
  group('SessionService UUID Tests', () {
    test('generateUuidV4 generates valid RFC-4122 v4 UUID format', () {
      final uuid = SessionService.generateUuidV4();
      expect(uuid, isNotEmpty);
      expect(uuid.length, equals(36));

      // RFC-4122 UUID v4 regex: 8-4-4-4-12 hex with '4' at version position and [89ab] at variant position
      final uuidRegex = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      expect(uuidRegex.hasMatch(uuid), isTrue, reason: 'Generated string $uuid is not a valid UUID v4');
    });

    test('Each generated UUID is cryptographically unique', () {
      final uuids = List.generate(100, (_) => SessionService.generateUuidV4());
      final uniqueSet = uuids.toSet();
      expect(uniqueSet.length, equals(100));
    });

    test('formatForDisplay truncates long tokens cleanly', () {
      const sample = 'c4b18c7d-8157-4b72-9c12-3286377e8412';
      final formatted = SessionService.formatForDisplay(sample);
      expect(formatted, equals('c4b18c7d...7e8412'));
    });
  });
}
