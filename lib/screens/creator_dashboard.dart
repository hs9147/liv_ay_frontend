import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/user_provider.dart';
import '../providers/creator_provider.dart';

class CreatorDashboard extends ConsumerWidget {
  // ✅ Lint 반영: super parameter 사용
  const CreatorDashboard({super.key}); 

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. 유저의 PRO 구독 여부 확인
    final user = ref.watch(userProvider);
    final isPro = user.isPro;

    // 2. 수익 데이터 비동기 호출
    final revenueAsync = ref.watch(revenueProvider);

    return Scaffold(
      appBar: AppBar(title: const Text("크리에이터 스튜디오")),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(revenueProvider),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: revenueAsync.when(
            loading: () => const Center(child: CircularProgressIndicator(color: Colors.purpleAccent)),
            error: (err, stack) => Center(child: Text("데이터를 불러올 수 없습니다.\n$err", style: const TextStyle(color: Colors.red))),
            data: (revenue) {
              
              final int cashableCoin = revenue['cashable_coin'] ?? 0;
              final int pendingCoin = revenue['pending_coin'] ?? 0;
              final int excludedCoin = revenue['excluded_coin'] ?? 0;
              final int rank = revenue['rank'] ?? 0;
              final int rate = revenue['revenue_rate'] ?? 0;
              final int nextRankThreshold = revenue['next_rank_threshold'] ?? 0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 상단: 등급 및 순위 카드
                  _buildRankCard(rank, rate, nextRankThreshold),
                  const SizedBox(height: 16),

                  // 메인: 수익 현황 카드
                  _buildRevenueCard(context, cashableCoin, pendingCoin, excludedCoin, isPro),
                  const SizedBox(height: 24),

                  // 하단: 정책 안내
                  const Text("📝 수익 정산 정책 안내", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 12),
                  _buildRuleBullet("내 콘텐츠에서 발생한 코인 소비량의 $rate%가 수익으로 정산됩니다."),
                  _buildRuleBullet("정산 신청된 금액은 익월 10일에 일괄 지급됩니다."),
                  _buildRuleBullet("비정상적인 소비(어뷰징) 내역은 정산 정책 기준에 따라 제외됩니다.", color: Colors.redAccent),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // --- 위젯 분리 --- //

  // 1. 현재 등급/순위 표시 UI
  Widget _buildRankCard(int rank, int rate, int nextRankThreshold) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        // ✅ 에러 수정: LinearKey -> LinearGradient
        gradient: const LinearGradient(colors: [Color(0xFF2A1A3E), Color(0xFF1A1A2E)]),
        borderRadius: BorderRadius.circular(16),
        // ✅ 경고 수정: withOpacity -> withValues(alpha: ...)
        border: Border.all(color: Colors.purpleAccent.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("현재 크리에이터 랭킹", style: TextStyle(color: Colors.purple.shade200)),
              const SizedBox(height: 4),
              Text("Top $rank 위", style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text("적용 수익률: $rate%", style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text("다음 등급까지 ${nextRankThreshold - rank}계단", style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          )
        ],
      ),
    );
  }

  // 2. 수익 현황 및 버튼 UI
  Widget _buildRevenueCard(BuildContext context, int cashable, int pending, int excluded, bool isPro) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: const Color(0xFF1E1E2C), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("현금화 가능 코인", style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 8),
          Text("$cashable 🪙", style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: Colors.purpleAccent)),
          const SizedBox(height: 24),
          
          // 정산 대기 및 제외 내역
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("정산 대기 내역", style: TextStyle(color: Colors.white70)),
              Text("+$pending 🪙", style: const TextStyle(color: Colors.white)),
            ],
          ),
          const Divider(color: Colors.white12, height: 24),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.redAccent, size: 16),
                  SizedBox(width: 4),
                  Text("정산 제외 내역 (정산 정책 기준)", style: TextStyle(color: Colors.redAccent)),
                ],
              ),
              Text("-$excluded 🪙", style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ],
          ),
          
          const SizedBox(height: 24),

          // 4. 현금화 신청 버튼
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: isPro && cashable > 0 ? () {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("현금화 신청이 완료되었습니다.")));
              } : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent,
                disabledBackgroundColor: Colors.grey.shade800,
              ),
              child: Text(
                isPro ? "수익 현금화 신청" : "현금화 신청 (PRO 등급 필요)", 
                style: TextStyle(color: isPro ? Colors.white : Colors.grey.shade500, fontWeight: FontWeight.bold)
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildRuleBullet(String text, {Color color = Colors.white70}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("• ", style: TextStyle(color: color, fontSize: 16)),
          Expanded(child: Text(text, style: TextStyle(color: color, height: 1.4))),
        ],
      ),
    );
  }
}