import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/content_summary.dart';
import '../core/api_client.dart';

// 오늘의 기대작 (90점 이상, 랜덤 셔플) Provider
final featuredContentsProvider = StreamProvider<List<ContentSummary>>((ref) {
  final now = Timestamp.now();
  
  return FirebaseFirestore.instance
      .collection('contents_public')
      .where('is_published', isEqualTo: true) // 발행된 것만
      .where('is_featured', isEqualTo: true)
      .where('featured_until', isGreaterThan: now)
      .snapshots()
      .map((snapshot) {
        // 1. Firestore에서 JSON을 ContentSummary 객체로 변환
        var list = snapshot.docs
            .map((doc) => ContentSummary.fromJson(doc.data()))
            .toList();
        
        // 2. ⭐️ 기획안 반영: 프론트엔드 단에서 랜덤 셔플 (Random 노출)
        list.shuffle();
        return list;
      });
});

// 최신 인기작 (최대 7일 연장) Provider
final trendingContentsProvider = StreamProvider<List<ContentSummary>>((ref) {
  final now = Timestamp.now();
  
  return FirebaseFirestore.instance
      .collection('contents_public')
      .where('is_published', isEqualTo: true)
      .where('is_trending', isEqualTo: true)
      .where('trending_until', isGreaterThan: now)
      // 만료 시간이 적게 남은 것부터 혹은 최신 연장된 것부터 정렬 (기획에 맞춰 변경 가능)
      .orderBy('trending_until', descending: false) 
      .snapshots()
      .map((snapshot) => snapshot.docs
          .map((doc) => ContentSummary.fromJson(doc.data()))
          .toList());
});

// 진행 중인 게임 세션 목록 Provider
final gameSessionsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final data = await apiClient.getGameSessions();
  final raw = data['sessions'] ?? data['data'] ?? data;
  if (raw is List) return raw.cast<Map<String, dynamic>>();
  return [];
});

// 콘텐츠 키워드 검색 Provider
final contentSearchProvider =
    FutureProvider.family<List<ContentSummary>, String>((ref, q) async {
  if (q.trim().isEmpty) return [];
  final data = await apiClient.getContentList(q: q.trim());
  final items = (data['items'] as List?) ?? [];
  return items
      .map((e) => ContentSummary.fromJson(e as Map<String, dynamic>))
      .toList();
});
