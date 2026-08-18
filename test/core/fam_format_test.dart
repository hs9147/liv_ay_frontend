import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/core/fam_format.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';

void main() {
  final l10n = AppLocalizations(const Locale('ko'));

  group('formatFam — 1,000팸부터 초팸으로 표기', () {
    test('1,000 미만은 팸 그대로 보여준다', () {
      expect(formatFam(l10n, 0), '0팸');
      expect(formatFam(l10n, 999), '999팸');
    });

    test('1,000팸은 1초팸이다', () {
      expect(formatFam(l10n, 1000), '1초팸');
    });

    test('1,000 단위가 아니면 소수로 보여준다', () {
      expect(formatFam(l10n, 1500), '1.5초팸');
      expect(formatFam(l10n, 20000), '20초팸');
      expect(formatFam(l10n, 1234), '1.23초팸');
    });
  });
}
