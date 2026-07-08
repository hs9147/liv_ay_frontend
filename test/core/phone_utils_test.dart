import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/core/phone_utils.dart';

void main() {
  group('defaultDialCode', () {
    test('returns +82 for Korean (ko)', () {
      expect(defaultDialCode('ko'), '+82');
    });

    test('returns +81 for Japanese (ja)', () {
      expect(defaultDialCode('ja'), '+81');
    });

    test('returns +86 for Chinese (zh)', () {
      expect(defaultDialCode('zh'), '+86');
    });

    test('returns +1 for unsupported language code (en)', () {
      expect(defaultDialCode('en'), '+1');
    });

    test('returns +1 for empty string', () {
      expect(defaultDialCode(''), '+1');
    });

    test('returns +1 for random unknown code', () {
      expect(defaultDialCode('unknown'), '+1');
    });
  });
}
