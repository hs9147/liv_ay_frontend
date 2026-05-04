import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../providers/user_provider.dart';
import '../providers/home_provider.dart';
import '../models/content_summary.dart';
import 'gameplay_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 서버가 통제하는 유저 재화 및 상태 구독
    final user = ref.watch(userProvider);
    // 홈 화면 데이터 스트림 구독
    final featuredAsync = ref.watch(featuredContentsProvider);
    final trendingAsync = ref.watch(trendingContentsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Liv_ay 로비"),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Text(
                "🪙 ${user.coins}",
                style: const TextStyle(color: Colors.yellow, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          )
        ],
      ),
      // 💡 당겨서 새로고침: 프로바이더를 무효화(invalidate)하여 Firestore 재구독 및 셔플 재작동
      body: RefreshIndicator(
        color: Colors.purpleAccent,
        backgroundColor: const Color(0xFF1E1E1E),
        onRefresh: () async {
          ref.invalidate(featuredContentsProvider);
          ref.invalidate(trendingContentsProvider);
          // 프로필 정보도 함께 최신화
          await ref.read(userProvider.notifier).fetchMe(); 
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. 배너 영역
              _buildBanners(context, ref, user),
              const SizedBox(height: 24),

              // 2. 오늘의 기대작 섹션 (상단 메인)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  "🏆 오늘의 기대작",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.cyanAccent),
                ),
              ),
              const SizedBox(height: 12),
              _buildFeaturedSection(context, featuredAsync),

              const SizedBox(height: 32),

              // 3. 최신 인기작 섹션 (하단 가로 스크롤)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  "🔥 최신 인기작",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.purpleAccent),
                ),
              ),
              const SizedBox(height: 12),
              _buildTrendingSection(context, trendingAsync),
              
              const SizedBox(height: 40), // 하단 여백
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // UI 위젯 분리 파트
  // =========================================================================

  /// 출석 보상 및 어뷰징 판별 안내 배너
  Widget _buildBanners(BuildContext context, WidgetRef ref, UserState user) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        children: [
          // 매일 출석 보상 배너
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.purple.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.purpleAccent),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("오늘의 출석 보상", style: TextStyle(fontSize: 16, color: Colors.white)),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent),
                  onPressed: () async {
                    try {
                      // 💡 프론트 단독 계산 금지: 무조건 API 호출 후 응답 기반으로 잔액 동기화
                      final res = await apiClient.getDailyCoin();
                      if (res['coin_balance'] != null) {
                        ref.read(userProvider.notifier).syncBalance(res['coin_balance']);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(res['message'] ?? "50 코인을 받았습니다!")),
                        );
                      }
                    } on DioException catch (e) {
                      if (e.error is ApiException && (e.error as ApiException).statusCode == 429) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("이미 오늘 출석 보상을 수령하셨습니다.")),
                          );
                        }
                      }
                    }
                  },
                  child: const Text("50 코인 받기", style: TextStyle(color: Colors.white)),
                )
              ],
            ),
          ),
          
          // 첫 계정 환영 배너 (어뷰징 통과된 유저에게만 노출)
          if (user.isRewardEligible) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.cyan.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.cyanAccent),
              ),
              child: const Row(
                children: [
                  Icon(Icons.stars, color: Colors.cyanAccent),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "첫 번째 계정 환영! 첫 콘텐츠 게시 시 100코인, 90점 달성 시 200코인을 자동 지급해 드립니다.",
                      style: TextStyle(color: Colors.white, fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 오늘의 기대작 (랜덤 1개 대형 카드)
  Widget _buildFeaturedSection(BuildContext context, AsyncValue<List<ContentSummary>> asyncValue) {
    return asyncValue.when(
      loading: () => const SizedBox(height: 220, child: Center(child: CircularProgressIndicator(color: Colors.cyanAccent))),
      error: (err, stack) => SizedBox(height: 220, child: Center(child: Text('데이터 오류: $err', style: const TextStyle(color: Colors.red)))),
      data: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16), 
            child: Text("현재 등록된 기대작이 없습니다.", style: TextStyle(color: Colors.grey))
          );
        }
        
        // Provider에서 이미 셔플되었으므로 단순히 첫 번째 요소를 사용하면 됩니다.
        final content = list.first;
        // 생성 시 필요한 세션 ID는 빈 값으로 넘기고, 서버(/game/start)에서 발급받는 로직을 타게 됨
        // (주의: GameplayScreen에 진입하기 전 또는 내부에서 API 통신으로 세션 ID를 받아야 합니다.)
        
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: GestureDetector(
            onTap: () {
              // 실제 프로덕션에서는 /game/start API를 호출하여 sessionId를 받아온 뒤 이동
              // 예: Navigator.push(context, MaterialPageRoute(builder: (_) => GameplayScreen(contentId: content.contentId, sessionId: "발급받은ID")));
              // 여기서는 UI 테스트를 위해 임의의 세션 ID로 넘깁니다. (실 연동 시에는 Start Game 로직 연결 필요)
              Navigator.push(context, MaterialPageRoute(builder: (_) => GameplayScreen(contentId: content.contentId, sessionId: "temp_session")));
            },
            child: Container(
              height: 220,
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A3E),
                borderRadius: BorderRadius.circular(16), 
                border: Border.all(color: Colors.cyanAccent, width: 2),
                image: DecorationImage(
                  image: NetworkImage(content.thumbnailUrl ?? "https://via.placeholder.com/800x400/1E1E2C/FFFFFF?text=No+Image"),
                  fit: BoxFit.cover,
                ),
              ),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    content.title, 
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 10)])
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "★ AI 기대치: ${content.evalScore}점", 
                    style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, shadows: [Shadow(color: Colors.black, blurRadius: 5)])
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// 최신 인기작 (가로 스크롤 리스트)
  Widget _buildTrendingSection(BuildContext context, AsyncValue<List<ContentSummary>> asyncValue) {
    return asyncValue.when(
      loading: () => const SizedBox(height: 160, child: Center(child: CircularProgressIndicator(color: Colors.purpleAccent))),
      error: (err, stack) => SizedBox(height: 160, child: Center(child: Text('오류 발생: $err', style: const TextStyle(color: Colors.red)))),
      data: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16), 
            child: Text("현재 핫한 인기작이 없습니다.", style: TextStyle(color: Colors.grey))
          );
        }

        return SizedBox(
          height: 170,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: list.length,
            separatorBuilder: (context, index) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final content = list[index];
              return GestureDetector(
                onTap: () {
                   Navigator.push(context, MaterialPageRoute(builder: (_) => GameplayScreen(contentId: content.contentId, sessionId: "temp_session")));
                },
                child: Container(
                  width: 140,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2C),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 썸네일 영역
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                            image: DecorationImage(
                              image: NetworkImage(content.thumbnailUrl ?? "https://via.placeholder.com/300x300/2A2A3E/FFFFFF?text=Trending"),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      // 하단 정보 영역 (타이틀, 조회수)
                      Padding(
                        padding: const EdgeInsets.all(10.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              content.title, 
                              maxLines: 1, 
                              overflow: TextOverflow.ellipsis, 
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.play_arrow, color: Colors.purpleAccent, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  "${content.playCount}회", 
                                  style: const TextStyle(color: Colors.white54, fontSize: 12)
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}