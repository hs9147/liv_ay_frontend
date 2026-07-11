import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/content_summary.dart';
import '../core/api_client.dart';
import 'user_provider.dart';

// 홈 화면 목록(기대작/인기작/신작)은 백엔드에도 자체 TTL 캐시가 있어(기대작·인기작
// 1시간, 신작 10분) 그보다 자주 새로고침해도 서버 응답 자체가 잘 바뀌지 않는다.
// 마지막 성공 조회 시각을 기록해두고, 홈 새로고침 시 아직 캐시가 유효하면(5분 이내)
// invalidate를 건너뛰어 불필요한 재조회를 막는다.
const sectionCacheTtl = Duration(minutes: 5);
DateTime? _featuredFetchedAt;
DateTime? _trendingFetchedAt;
DateTime? _recentFetchedAt;

bool _isSectionCacheStale(DateTime? fetchedAt) =>
    fetchedAt == null || DateTime.now().difference(fetchedAt) >= sectionCacheTtl;

/// 기대작 캐시가 유효하면(5분 이내) 그대로 두고, 만료됐을 때만 새로고침한다.
void invalidateFeaturedIfStale(WidgetRef ref) {
  if (_isSectionCacheStale(_featuredFetchedAt)) {
    ref.invalidate(featuredContentsProvider);
  }
}

/// 인기작 캐시가 유효하면(5분 이내) 그대로 두고, 만료됐을 때만 새로고침한다.
void invalidateTrendingIfStale(WidgetRef ref) {
  if (_isSectionCacheStale(_trendingFetchedAt)) {
    ref.invalidate(trendingContentsProvider);
  }
}

/// 신작 캐시가 유효하면(5분 이내) 그대로 두고, 만료됐을 때만 새로고침한다.
void invalidateRecentIfStale(WidgetRef ref) {
  if (_isSectionCacheStale(_recentFetchedAt)) {
    ref.invalidate(recentContentsProvider);
  }
}

// 오늘의 기대작 (90점 이상, 랜덤 셔플) Provider
final featuredContentsProvider = FutureProvider<List<ContentSummary>>((ref) async {
  final nsfw = ref.watch(userProvider.select((u) => u.nsfwEnabled));
  final category = ref.watch(userProvider.select((u) => u.preferredCategory));
  final playMode = ref.watch(userProvider.select((u) => u.preferredPlayMode));
  final data = await ref.read(apiClientProvider).getContentList(
    featured: true, adult: nsfw,
    category: category, playMode: playMode,
  );
  final items = (data['items'] as List?) ?? [];
  final result = items
      .map((e) => ContentSummary.fromJson(e as Map<String, dynamic>))
      .toList();
  _featuredFetchedAt = DateTime.now();
  return result;
});

// 최신 인기작 (최대 7일 연장) Provider
final trendingContentsProvider = FutureProvider<List<ContentSummary>>((ref) async {
  final nsfw = ref.watch(userProvider.select((u) => u.nsfwEnabled));
  final category = ref.watch(userProvider.select((u) => u.preferredCategory));
  final playMode = ref.watch(userProvider.select((u) => u.preferredPlayMode));
  final data = await ref.read(apiClientProvider).getContentList(
    trending: true, adult: nsfw,
    category: category, playMode: playMode,
  );
  final items = (data['items'] as List?) ?? [];
  final result = items
      .map((e) => ContentSummary.fromJson(e as Map<String, dynamic>))
      .toList();
  _trendingFetchedAt = DateTime.now();
  return result;
});

// 진행 중인 게임 세션 목록 Provider
final gameSessionsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final data = await ref.read(apiClientProvider).getGameSessions();
  final raw = data['sessions'] ?? data['data'] ?? data;
  if (raw is List) return raw.cast<Map<String, dynamic>>();
  return [];
});

// 멀티 세션별 미확인 알림 수 Provider
final multiUnreadCountsProvider = FutureProvider<Map<String, int>>((ref) async {
  final sessions = await ref.watch(gameSessionsProvider.future);
  final instanceIds = sessions
      .where((s) {
        final status = s['status'] as String? ?? s['room_status'] as String? ?? '';
        return status != 'ended' && s['instance_id'] != null;
      })
      .map((s) => s['instance_id'] as String)
      .toList();
  if (instanceIds.isEmpty) return {};
  final data = await ref.read(apiClientProvider).getMultiUnreadCounts(instanceIds);
  final counts = data['counts'] as Map<String, dynamic>? ?? {};
  return counts.map((k, v) => MapEntry(k, v as int? ?? 0));
});

// 콘텐츠 키워드 검색 Provider
final contentSearchProvider =
    FutureProvider.family<List<ContentSummary>, String>((ref, q) async {
  if (q.trim().isEmpty) return [];
  final nsfw = ref.watch(userProvider.select((u) => u.nsfwEnabled));
  final category = ref.watch(userProvider.select((u) => u.preferredCategory));
  final playMode = ref.watch(userProvider.select((u) => u.preferredPlayMode));
  final data = await ref.read(apiClientProvider).getContentList(
    q: q.trim(), adult: nsfw,
    category: category, playMode: playMode,
  );
  final items = (data['items'] as List?) ?? [];
  return items
      .map((e) => ContentSummary.fromJson(e as Map<String, dynamic>))
      .toList();
});

// 최근 등록 콘텐츠 Provider (공개된 작품만 표시)
final recentContentsProvider = FutureProvider<List<ContentSummary>>((ref) async {
  final nsfw = ref.watch(userProvider.select((u) => u.nsfwEnabled));
  final category = ref.watch(userProvider.select((u) => u.preferredCategory));
  final playMode = ref.watch(userProvider.select((u) => u.preferredPlayMode));
  final data = await ref.read(apiClientProvider).getContentList(
    page: 1, size: 10, adult: nsfw,
    category: category, playMode: playMode,
  );
  final items = (data['items'] as List?) ?? [];
  final result = items
      .map((e) => ContentSummary.fromJson(e as Map<String, dynamic>))
      .where((c) => c.status == 'published')
      .toList();
  _recentFetchedAt = DateTime.now();
  return result;
});

// 인기 검색어 top 10
final trendingSearchesProvider = FutureProvider<List<String>>((ref) async {
  try {
    return await ref.read(apiClientProvider).getTrendingSearches();
  } catch (_) {
    return [];
  }
});

// 인기 작가 top 10
final trendingAuthorsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  try {
    return await ref.read(apiClientProvider).getTrendingAuthors();
  } catch (_) {
    return [];
  }
});
