import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';

final imageStylesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  try {
    final res = await apiClient.getImageStyles();
    final list = (res['styles'] as List?)?.cast<Map<String, dynamic>>();
    if (list != null && list.isNotEmpty) return list;
  } catch (_) {}
  return const [];
});

/// 스타일 id를 UI 언어 라벨로 변환한다.
/// 백엔드 /image/styles 의 label 은 한국어 고정이므로 표시에는 사용하지 않는다.
String styleLabel(AppLocalizations l10n, String? id) {
  switch (id) {
    case 'anime':
      return l10n.gameStyleAnime;
    case 'webtoon':
      return l10n.gameStyleWebtoon;
    case 'comics':
      return l10n.gameStyleComics;
    case 'semi_realistic':
      return l10n.gameStyleSemiRealistic;
    case 'realistic':
      return l10n.gameStyleRealistic;
    case 'diorama':
      return l10n.gameStyleDiorama;
    case 'game_scene':
      return l10n.gameStyleGameScene;
    case 'pixel_art':
      return l10n.gameStylePixelArt;
    default:
      return id ?? '';
  }
}

