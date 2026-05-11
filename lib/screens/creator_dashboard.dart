import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';
import '../providers/creator_provider.dart';
import 'my_page_screen.dart';
import 'pro_subscription_screen.dart';
import 'transactions_screen.dart';

class CreatorDashboard extends ConsumerStatefulWidget {
  const CreatorDashboard({super.key});

  @override
  ConsumerState<CreatorDashboard> createState() => _CreatorDashboardState();
}

class _CreatorDashboardState extends ConsumerState<CreatorDashboard> {

  Future<void> _showCashoutDialog(int cashableAmount) async {
    final bankCodeCtrl = TextEditingController();
    final accountCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('수익 현금화 신청',
            style: TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '현금화 신청 금액: $cashableAmount 캐시',
                style: const TextStyle(
                    color: Colors.purpleAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
              const SizedBox(height: 4),
              const Text(
                '지급은 익월 10일에 수리됩니다.',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 20),
              _buildDialogField(
                label: '은행 코드',
                hint: '예: 004 (국민), 020 (우리)',
                controller: bankCodeCtrl,
              ),
              const SizedBox(height: 12),
              _buildDialogField(
                label: '계좌번호',
                hint: '숫자만 입력 (예: 12345678901234)',
                controller: accountCtrl,
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('신청하기',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    if (bankCodeCtrl.text.trim().isEmpty || accountCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('은행 코드와 계좌번호를 모두 입력해 주세요.')),
      );
      return;
    }

    try {
      await apiClient.requestCashout({
        'coin_amount': cashableAmount,
        'bank_code': bankCodeCtrl.text.trim(),
        'account_number': accountCtrl.text.trim(),
      });

      if (!mounted) return;
      ref.invalidate(revenueProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('✅ 현금화 신청이 완료되었습니다. 익월 10일에 지급됩니다.')),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '신청에 실패했습니다. 잠시 후 다시 시도해 주세요.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Widget _buildDialogField({
    required String label,
    required String hint,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 13)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                const TextStyle(color: Colors.white38, fontSize: 12),
            filled: true,
            fillColor: const Color(0xFF2A2A2A),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final revenueAsync = ref.watch(revenueProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('크리에이터 스튜디오'),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: '거래 내역',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const TransactionsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.manage_accounts_outlined),
            tooltip: '마이페이지',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyPageScreen()),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(revenueProvider),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: revenueAsync.when(
            loading: () => const Center(
                child: CircularProgressIndicator(
                    color: Colors.purpleAccent)),
            error: (err, _) => Center(
                child: Text('데이터를 불러올 수 없습니다.\n$err',
                    style: const TextStyle(color: Colors.red))),
            data: (revenue) {
              final int cashableAmount =
                  revenue['cashable_coin'] as int? ?? 0;
              final int pendingAmount =
                  revenue['pending_coin'] as int? ?? 0;
              final int excludedAmount =
                  revenue['excluded_coin'] as int? ?? 0;
              final int rank = revenue['rank'] as int? ?? 0;
              final int rate =
                  revenue['revenue_rate'] as int? ?? 0;
              final int nextRankThreshold =
                  revenue['next_rank_threshold'] as int? ?? 0;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildRankCard(rank, rate, nextRankThreshold),
                  const SizedBox(height: 16),
                  _buildRevenueCard(
                      cashableAmount,
                      pendingAmount,
                      excludedAmount,
                      user.isPro),
                  if (!user.isPro) ...[  
                    const SizedBox(height: 16),
                    _buildProBanner(context),
                  ],
                  const SizedBox(height: 24),
                  const Text('📝 수익 정산 정송 안내',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 12),
                  _buildRuleBullet(
                      '내 콘텐츠에서 발생한 코인 소비량의 $rate%가 캐시로 정산됩니다.'),
                  _buildRuleBullet('정산 신청된 금액은 익월 10일에 일괄 지급됩니다.'),
                  _buildRuleBullet(
                      '비정상적인 소비(어비징) 내역은 정산 정송 기준에 따라 제외됩니다.',
                      color: Colors.redAccent),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildRankCard(int rank, int rate, int nextRankThreshold) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF2A1A3E), Color(0xFF1A1A2E)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Colors.purpleAccent.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('현재 크리에이터 랜킹',
                  style: TextStyle(color: Colors.purple.shade200)),
              const SizedBox(height: 4),
              Text('Top $rank 위',
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('적용 수익률: $rate%',
                  style: const TextStyle(
                      color: Colors.cyanAccent,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('다음 등급까지 ${nextRankThreshold - rank}계단',
                  style:
                      const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildRevenueCard(
      int cashable, int pending, int excluded, bool isPro) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: const Color(0xFF1E1E2C),
          borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('현금화 가능 캐시',
              style: TextStyle(color: Colors.white54)),
          const SizedBox(height: 8),
          Text('$cashable 캐시',
              style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Colors.purpleAccent)),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('정산 대기 내역',
                  style: TextStyle(color: Colors.white70)),
              Text('+$pending 캐시',
                  style: const TextStyle(color: Colors.white)),
            ],
          ),
          const Divider(color: Colors.white12, height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.info_outline,
                      color: Colors.redAccent, size: 16),
                  SizedBox(width: 4),
                  Text('정산 제외 내역',
                      style: TextStyle(color: Colors.redAccent)),
                ],
              ),
              Text('-$excluded 캐시',
                  style: const TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: isPro && cashable >= 10000
                  ? () => _showCashoutDialog(cashable)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent,
                disabledBackgroundColor: Colors.grey.shade800,
              ),
              child: Text(
                !isPro
                    ? '현금화 신청 (PRO 등급 필요)'
                    : cashable < 10000
                        ? '최소 10,000캐시 이상 필요 (현재 $cashable)'
                        : '수익 현금화 신청',
                style: TextStyle(
                    color: isPro && cashable >= 10000
                        ? Colors.white
                        : Colors.grey.shade500,
                    fontWeight: FontWeight.bold),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildProBanner(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => const ProSubscriptionScreen()),
      ),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: [Colors.purple.shade900, Colors.indigo.shade900]),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: Colors.purpleAccent.withValues(alpha: 0.4)),
        ),
        child: const Row(
          children: [
            Icon(Icons.workspace_premium,
                color: Colors.purpleAccent, size: 22),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'PRO 구독 시 현금화 신청 및 광고 제거 혼택',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
            Icon(Icons.chevron_right, color: Colors.white38, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildRuleBullet(String text, {Color color = Colors.white70}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• ', style: TextStyle(color: color, fontSize: 16)),
          Expanded(
              child:
                  Text(text, style: TextStyle(color: color, height: 1.4))),
        ],
      ),
    );
  }
}
