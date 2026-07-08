import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/core/phone_utils.dart';

void main() {
  group('PhoneFormatter', () {
    test('strips non-digit characters', () {
      const formatter = PhoneFormatter('+1', 10);
      const newValue = TextEditingValue(text: '1a2b3c-4.5/6 7,8*9#0');
      final result = formatter.formatEditUpdate(TextEditingValue.empty, newValue);

      // For +1, 123-456-7890
      expect(result.text, '123-456-7890');
    });

    test('caps input length at maxDigits', () {
      const formatter = PhoneFormatter('+1', 10);
      const newValue = TextEditingValue(text: '1234567890123'); // 13 digits
      final result = formatter.formatEditUpdate(TextEditingValue.empty, newValue);

      // Should cap at 10 digits
      expect(result.text, '123-456-7890');
    });

    group('+82 (Korea) formatting', () {
      test('formats Seoul area code (02) correctly', () {
        const formatter = PhoneFormatter('+82', 11);

        // 2 digits
        var result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '02'));
        expect(result.text, '02');

        // 3-6 digits
        result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '021234'));
        expect(result.text, '02-1234');

        // 7+ digits
        result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '0212345678'));
        expect(result.text, '02-1234-5678');
      });

      test('formats other area codes (e.g., 010) correctly', () {
        const formatter = PhoneFormatter('+82', 11);

        // 3 digits
        var result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '010'));
        expect(result.text, '010');

        // 4-7 digits
        result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '0101234'));
        expect(result.text, '010-1234');

        // 8+ digits
        result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '01012345678'));
        expect(result.text, '010-1234-5678');
      });
    });

    group('+1 (US/Canada) formatting', () {
      test('formats correctly', () {
        const formatter = PhoneFormatter('+1', 10);

        // 3 digits
        var result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '123'));
        expect(result.text, '123');

        // 4-6 digits
        result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '123456'));
        expect(result.text, '123-456');

        // 7+ digits
        result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '1234567890'));
        expect(result.text, '123-456-7890');
      });
    });

    group('default formatting', () {
      test('formats correctly', () {
        const formatter = PhoneFormatter('+44', 11);

        // 3 digits
        var result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '123'));
        expect(result.text, '123');

        // 4-7 digits
        result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '1234567'));
        expect(result.text, '123-4567');

        // 8+ digits
        result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '12345678901'));
        expect(result.text, '123-4567-8901');
      });
    });

    test('handles empty input', () {
      const formatter = PhoneFormatter('+1', 10);
      final result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: ''));
      expect(result.text, '');
    });

    test('updates selection correctly', () {
      const formatter = PhoneFormatter('+1', 10);
      final result = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '1234'));
      expect(result.text, '123-4');
      expect(result.selection.baseOffset, 5); // 123-4 is 5 characters
      expect(result.selection.extentOffset, 5);
    });
  });
}
