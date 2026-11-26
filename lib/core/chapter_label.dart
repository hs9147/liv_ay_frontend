import '../l10n/app_localizations.dart';

/// 원작 회 표시. 소제목(스포일러 없는 회 제목)이 있으면 '2. 소제목', 소제목을 비운 회는 '2화',
/// 소제목을 아직 안 지은 작품은 '원작 2/4회'.
String chapterLabel(AppLocalizations l10n, int pointer, int chapters, List<String> titles) {
  final title = pointer >= 1 && pointer <= titles.length ? titles[pointer - 1].trim() : '';
  if (title.isNotEmpty) return '$pointer. $title';
  return titles.isEmpty ? l10n.playChapter(pointer, chapters) : l10n.playChapterNo(pointer);
}

/// 원작 상태 응답의 chapter_titles를 읽는다.
List<String> chapterTitlesOf(Map<String, dynamic> status) =>
    ((status['chapter_titles'] as List?) ?? const []).map((e) => '${e ?? ''}').toList();
