import '../l10n/app_localizations.dart';

/// 원작 회 표시. 소제목(스포일러 없는 회 제목)이 있으면 '2. 소제목', 없으면 '원작 2/4회'.
String chapterLabel(AppLocalizations l10n, int pointer, int chapters, List<String> titles) {
  final title = pointer >= 1 && pointer <= titles.length ? titles[pointer - 1].trim() : '';
  return title.isEmpty ? l10n.playChapter(pointer, chapters) : '$pointer. $title';
}

/// 원작 상태 응답의 chapter_titles를 읽는다.
List<String> chapterTitlesOf(Map<String, dynamic> status) =>
    ((status['chapter_titles'] as List?) ?? const []).map((e) => '${e ?? ''}').toList();
