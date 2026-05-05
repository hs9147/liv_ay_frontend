import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../core/api_client.dart';
import '../providers/user_provider.dart';
import '../providers/home_provider.dart';
import '../models/content_summary.dart';
import 'gameplay_screen.dart';
import 'report_screen.dart';
import 'store_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {

  // /game/start API를 호출하여 sessionId를 받아온 뒤 GameplayScreen으로 이동
  Future<void> _startGame(String contentId) async {
    // 로딩 다이얼로그 표시
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Colors.purpleAccent),
      ),
    );

    try {
      // slot 1: 이어하기(슬롯 1). 새 게임이 필요하면 force_new: true
      final res = await apiClient.startGame(contentId, 1);
      final sessionId = res['session_id'] as String? ?? '';

      if (!mounted) return;
      Navigator.pop(context); // 로딩 닫기
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GameplayScreen(
            contentId: contentId,
            sessionId: sessionId,
          ),
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // 로딩 닫기

      if (e.error is ApiException) {
        final code = (e.error as ApiException).statusCode;
        if (code == 402) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const StoreScreen()),
          );
          return;
        }
        if (code == 409) {
          await _showSlotFullDialog(contentId);
          return;
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (e.error is ApiException)
                ? (e.error as ApiException).message
                : '게임 시작에 실패했습니다. 잠시 후 다시 시도해 주세요.',
          ),
        ),
      );
    }
  }

  // 슬롯이 가득 찼을 때(409): 기존 세션 목록을 보여주고 하나를 삭제 후 재시도
  Future<void> _showSlotFullDialog(String contentId) async {
    List<Map<String, dynamic>> sessions = [];
    try {
      final res = await apiClient.getGameSessions();
      final raw = res['sessions'] ?? res['data'] ?? res;
      if (raw is List) {
        sessions = raw.cast<Map<String, dynamic>>();
      } else if (raw is Map) {
        sessions = (raw.values.toList()).cast<Map<String, dynamic>>();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('진행 중인 게임 목록을 불러오지 못했습니다.')),
      );
      return;
    }

    if (!mounted) return;
    final selectedContentId = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text(
          '게임 슬롯이 가득 찼습니다',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '삭제할 게임을 선택해 주세요.',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            ...sessions.map((session) {
              final cId = session['content_id'] as String? ?? '';
              final title = session['title'] as String?
                  ?? session['content_title'] as String?
                  ?? cId;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(title,
                    style: const TextStyle(color: Colors.white, fontSize: 14)),
                subtitle: Text('슬롯 ${session['slot'] ?? '-'}',
                    style: const TextStyle(color: Colors.white54, fontSize: 12)),
                trailing: const Icon(Icons.delete_outline, color: Colors.redAccent),
                onTap: () => Navigator.pop(ctx, cId),
              );
            }),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );

    if (selectedContentId == null || !mounted) return;

    try {
      await apiClient.deleteGameSession(selectedContentId);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('게임 삭제에 실패했습니다. 다시 시도해 주세요.')),
      );
      return;
    }

    // 삭제 후 재시도
    if (mounted) await _startGame(contentId);
  }

  void _showContentOptions(BuildContext context, ContentSummary content) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                content.title,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontStyle: FontStyle.italic),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading: const Icon(Icons.play_arrow, color: Colors.purpleAccent),
              title: const Text('게임 시작',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _startGame(content.contentId);
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined, color: Colors.redAccent),
              title: const Text('신고하기',
                  style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReportScreen(
                      contentId: content.contentId,
                      contentTitle: content.title,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final featuredAsync = ref.watch(featuredContentsProvider);
    final trendingAsync = ref.watch(trendingContentsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liv_ay 로비'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Text(
                '🪙 ${user.coins}',
                style: const TextStyle(
                    color: Colors.yellow,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
            ),
          )
        ],
      ),
      body: RefreshIndicator(
        color: Colors.purpleAccent,
        backgroundColor: const Color(0xFF1E1E1E),
        onRefresh: () async {
          ref.invalidate(featuredContentsProvider);
          ref.invalidate(trendingContentsProvider);
          await ref.read(userProvider.notifier).fetchMe();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildBanners(context, ref, user),
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  '🏆 오늘의 기대작',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.cyanAccent),
                ),
              ),
              const SizedBox(height: 12),
              _buildFeaturedSection(context, featuredAsync),
              const SizedBox(height: 32),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  '🔥 최신 인기작',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.purpleAccent),
                ),
              ),
              const SizedBox(height: 12),
              _buildTrendingSection(context, trendingAsync),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================

  Widget _buildBanners(
      BuildContext context, WidgetRef ref, UserState user) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        children: [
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
                const Text('오늘의 출석 보상',
                    style: TextStyle(fontSize: 16, color: Colors.white)),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purpleAccent),
                  onPressed: () async {
                    try {
                      final res = await apiClient.getDailyCoin();
                      if (res['coin_balance'] != null) {
                        ref
                            .read(userProvider.notifier)
                            .syncBalance(res['coin_balance'] as int);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content:
                                  Text(res['message'] ?? '50 코인을 받았습니다!')),
                        );
                      }
                    } on DioException catch (e) {
                      if (e.error is ApiException &&
                          (e.error as ApiException).statusCode == 429) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('이미 오늘 출석 보상을 수령하셨습니다.')),
                          );
                        }
                      }
                    }
                  },
                  child: const Text('50 코인 받기',
                      style: TextStyle(color: Colors.white)),
                )
              ],
            ),
          ),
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
                      '첫 번째 계정 환영! 첫 콘텐츠 게시 시 100코인, 90점 달성 시 200코인을 자동 지급해 드립니다.',
                      style: TextStyle(
                          color: Colors.white, fontSize: 12, height: 1.4),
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

  Widget _buildFeaturedSection(
      BuildContext context, AsyncValue<List<ContentSummary>> asyncValue) {
    return asyncValue.when(
      loading: () => const SizedBox(
          height: 220,
          child: Center(
              child: CircularProgressIndicator(color: Colors.cyanAccent))),
      error: (err, _) => SizedBox(
          height: 220,
          child: Center(
              child: Text('데이터 오류: $err',
                  style: const TextStyle(color: Colors.red)))),
      data: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('현재 등록된 기대작이 없습니다.',
                style: TextStyle(color: Colors.grey)),
          );
        }

        final content = list.first;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: GestureDetector(
            onTap: () => _startGame(content.contentId),
            onLongPress: () => _showContentOptions(context, content),
            child: Container(
              height: 220,
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A3E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.cyanAccent, width: 2),
                image: DecorationImage(
                  image: NetworkImage(content.thumbnailUrl ??
                      'https://via.placeholder.com/800x400/1E1E2C/FFFFFF?text=No+Image'),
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
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        shadows: [Shadow(color: Colors.black, blurRadius: 10)]),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '★ AI 기대치: ${content.evalScore}점',
                    style: const TextStyle(
                        color: Colors.cyanAccent,
                        fontWeight: FontWeight.bold,
                        shadows: [Shadow(color: Colors.black, blurRadius: 5)]),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTrendingSection(
      BuildContext context, AsyncValue<List<ContentSummary>> asyncValue) {
    return asyncValue.when(
      loading: () => const SizedBox(
          height: 160,
          child: Center(
              child: CircularProgressIndicator(color: Colors.purpleAccent))),
      error: (err, _) => SizedBox(
          height: 160,
          child: Center(
              child: Text('오류 발생: $err',
                  style: const TextStyle(color: Colors.red)))),
      data: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('현재 핫한 인기작이 없습니다.',
                style: TextStyle(color: Colors.grey)),
          );
        }

        return SizedBox(
          height: 170,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final content = list[index];
              return GestureDetector(
                onTap: () => _startGame(content.contentId),
                onLongPress: () => _showContentOptions(context, content),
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
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(11)),
                            image: DecorationImage(
                              image: NetworkImage(content.thumbnailUrl ??
                                  'https://via.placeholder.com/300x300/2A2A3E/FFFFFF?text=Trending'),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              content.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.play_arrow,
                                    color: Colors.purpleAccent, size: 14),
                                const SizedBox(width: 4),
                                Text('${content.playCount}회',
                                    style: const TextStyle(
                                        color: Colors.white54, fontSize: 12)),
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
