import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import 'self_model_provider.dart';

/// 화풍 목록. 어드민이 자체 모델을 켜면 화풍 대신 자체 이미지(SD) 모델을 나열한다 —
/// 각 항목의 id는 그 모델로 그리게 하는 화풍 id, 'model'은 보여 줄 모델 이름.
final imageStylesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  if (ref.watch(selfModelProvider)) {
    try {
      final st = await apiClient.getSelfModelStatus();
      final models = ((st['image'] as Map?)?['models'] as List?)?.cast<Map>() ?? const [];
      if (models.isNotEmpty) {
        return [for (final m in models) {'id': '${m['style']}', 'model': '${m['name']}'}];
      }
    } catch (_) {}
  }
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
    case 'real_anime':
      return l10n.gameStyleRealAnime;
    case 'diorama':
      return l10n.gameStyleDiorama;
    case 'game_cg':
      return l10n.gameStyleGameCg;
    case 'pixel_art':
      return l10n.gameStylePixelArt;
    default:
      return id ?? '';
  }
}


/// 목록 항목의 표시 이름 — 자체 모델이면 모델 이름, 아니면 화풍 이름.
String styleItemLabel(AppLocalizations l10n, Map<String, dynamic> item) =>
    (item['model'] as String?) ?? styleLabel(l10n, '${item['id']}');

/// 지금 고른 화풍 id의 표시 이름. 모델 목록에 없는 화풍이면 서버가 기본 모델로 그리므로 첫 모델 이름.
String selectedStyleLabel(AppLocalizations l10n, String id, List<Map<String, dynamic>> items) {
  final models = items.where((e) => e['model'] != null).toList();
  if (models.isEmpty) return styleLabel(l10n, id);
  return styleItemLabel(l10n, models.firstWhere((e) => e['id'] == id, orElse: () => models.first));
}
