import 'package:flutter/services.dart';

class CountryCode {
  final String flag;
  final String name;
  final String dialCode;
  final String example;
  final int maxDigits;
  const CountryCode(this.flag, this.name, this.dialCode, this.example, this.maxDigits);
}

const countryCodes = [
  CountryCode('🇰🇷', 'KR', '+82', '010-1234-5678', 11),
  CountryCode('🇺🇸', 'US', '+1', '123-456-7890', 10),
  CountryCode('🇯🇵', 'JP', '+81', '090-1234-5678', 11),
  CountryCode('🇨🇳', 'CN', '+86', '131-1234-5678', 11),
  CountryCode('🇬🇧', 'GB', '+44', '7911-123456', 11),
  CountryCode('🇩🇪', 'DE', '+49', '151-12345678', 12),
  CountryCode('🇫🇷', 'FR', '+33', '6-12-34-56-78', 10),
  CountryCode('🇮🇳', 'IN', '+91', '98765-43210', 10),
  CountryCode('🇦🇺', 'AU', '+61', '412-345-678', 10),
  CountryCode('🇹🇼', 'TW', '+886', '912-345-678', 9),
];

String defaultDialCode(String languageCode) {
  switch (languageCode) {
    case 'ko':
      return '+82';
    case 'ja':
      return '+81';
    case 'zh':
      return '+86';
    default:
      return '+1';
  }
}

String toE164(String dialCode, String rawDigits) {
  var digits = rawDigits;
  const stripLeadingZero = {'+82', '+81', '+44', '+49', '+33', '+61'};
  if (stripLeadingZero.contains(dialCode) && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return '$dialCode$digits';
}

class PhoneFormatter extends TextInputFormatter {
  final String dialCode;
  final int maxDigits;
  const PhoneFormatter(this.dialCode, this.maxDigits);

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.length > maxDigits) digits = digits.substring(0, maxDigits);
    final formatted = _fmt(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }

  String _fmt(String d) {
    if (d.isEmpty) return '';
    switch (dialCode) {
      case '+82':
        if (d.startsWith('02')) {
          if (d.length <= 2) return d;
          if (d.length <= 6) return '${d.substring(0, 2)}-${d.substring(2)}';
          return '${d.substring(0, 2)}-${d.substring(2, 6)}-${d.substring(6)}';
        }
        if (d.length <= 3) return d;
        if (d.length <= 7) return '${d.substring(0, 3)}-${d.substring(3)}';
        return '${d.substring(0, 3)}-${d.substring(3, 7)}-${d.substring(7)}';
      case '+1':
        if (d.length <= 3) return d;
        if (d.length <= 6) return '${d.substring(0, 3)}-${d.substring(3)}';
        return '${d.substring(0, 3)}-${d.substring(3, 6)}-${d.substring(6)}';
      default:
        if (d.length <= 3) return d;
        if (d.length <= 7) return '${d.substring(0, 3)}-${d.substring(3)}';
        return '${d.substring(0, 3)}-${d.substring(3, 7)}-${d.substring(7)}';
    }
  }
}
