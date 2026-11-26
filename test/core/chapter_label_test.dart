import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/core/chapter_label.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';

void main() {
  final l10n = AppLocalizations(const Locale('ko'));

  test('소제목이 있으면 번호와 소제목, 비운 회는 n화, 소제목이 없는 작품은 원작 회 표시', () {
    final titles = chapterTitlesOf({'chapter_titles': ['복숭아밭의 맹세', '', null]});
    expect(chapterLabel(l10n, 1, 4, titles), '1. 복숭아밭의 맹세');
    expect(chapterLabel(l10n, 2, 4, titles), '2화');
    expect(chapterLabel(l10n, 4, 4, titles), '4화');
    expect(chapterLabel(l10n, 1, 4, chapterTitlesOf({})), '원작 1/4회');
  });
}
