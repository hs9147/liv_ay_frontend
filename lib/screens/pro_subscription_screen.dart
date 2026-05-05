import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/user_provider.dart';
import '../services/purchase_manager.dart';

class ProSubscriptionScreen extends ConsumerWidget {
  const ProSubscriptionScreen({super.key});

  static const _benefits = [
    ('💰', '수익 현금화 (10,000코인 이상 시 신청 가능)'),
    ('🚫', '광고 없는 경험 (구독 기간 동안)'),
    ('📊', '프리미엄 크리에이터 분석 대시보드'),
    ('🎖', '프로필 PRO 뱃지'),
    ('⚡', '게임 턴 10% 할인 (추후 적용 예정)'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('PRO 구독')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatusCard(user),
            const SizedBox(height: 28),
            const Text(
              'PRO 구독 혜택',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ..._benefits.map((b) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.$1,
                          style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(b.$2,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 15, height: 1.4)),
                      ),
                    ],
                  ),
                )),
            const SizedBox(height: 28),
            _buildPurchaseCard(context, user),
            const SizedBox(height: 16),
            const Text(
              '• 구독은 App Store / Google Play에서 관리됩니다.\n'
              '• 다음 결제일 24시간 전까지 취소하지 않으면 자동 갱신됩니다.\n'
              '• 환불은 각 스토어 정책을 따릅니다.',
              style: TextStyle(
                  color: Colors.white38, fontSize: 11, height: 1.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(UserState user) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: user.isPro
            ? Colors.purple.withValues(alpha: 0.15)
            : const Color(0xFF1E1E2C),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: user.isPro ? Colors.purpleAccent : Colors.white12,
        ),
      ),
      child: Row(
        children: [
          Icon(
            user.isPro ? Icons.verified : Icons.person_outline,
            color: user.isPro ? Colors.purpleAccent : Colors.white54,
            size: 36,
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.isPro ? 'PRO 구독 중' : '현재 무료 플랜',
                style: TextStyle(
                  color: user.isPro ? Colors.purpleAccent : Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Text(
                user.isPro
                    ? '모든 PRO 혜택을 이용하고 있습니다'
                    : '구독 후 프리미엄 혜택을 누리세요',
                style:
                    const TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPurchaseCard(BuildContext context, UserState user) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.purple.shade900, Colors.indigo.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Colors.purpleAccent.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          const Text('월정액 구독',
              style: TextStyle(color: Colors.white54, fontSize: 13)),
          const SizedBox(height: 6),
          const Text(
            '₩29,000 / 월',
            style: TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: user.isPro
                  ? null
                  : () => purchaseManager.buyProduct('pro_monthly'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent,
                disabledBackgroundColor: Colors.grey.shade800,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                user.isPro ? '구독 중' : 'PRO 구독 시작하기',
                style: TextStyle(
                    color: user.isPro ? Colors.grey : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
