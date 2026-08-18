import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/fam_format.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../providers/creator_provider.dart';
import 'pro_subscription_screen.dart';
import '../core/app_colors.dart';

class CreatorDashboard extends ConsumerStatefulWidget {
  const CreatorDashboard({super.key});

  @override
  ConsumerState<CreatorDashboard> createState() => _CreatorDashboardState();
}

class _CreatorDashboardState extends ConsumerState<CreatorDashboard> {

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final revenueAsync = ref.watch(revenueProvider);
    final cashRateAsync = user.isProCreator ? ref.watch(cashRateProvider) : null;

    // 첫 진입 로딩 — 본문 전체가 revenue에 걸려 있어 값이 없으면 빈 화면이 된다.
    // 새로고침은 hasValue가 남아 있어 오버레이를 다시 띄우지 않는다.
    // 시세는 카드가 자체 로딩을 표시하므로 조건에 넣지 않는다
    // (PRO 전환 직후 프로바이더가 새로 뜨면서 채워진 화면을 덮는 걸 막는다).
    final initialLoading = revenueAsync.isLoading && !revenueAsync.hasValue;
    final anyLoading = revenueAsync.isLoading ||
        (cashRateAsync?.isLoading ?? false);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).dashAppbarTitle),
      ),
      // Stack 기본 fit은 loose라 비-positioned 자식 크기로 줄어든다. 로딩·오류
      // 상태에서는 스크롤뷰 자식이 폭 0이라 Stack이 padding 폭까지 collapse했고,
      // Positioned.fill 오버레이가 화면 왼쪽에 좁게 붙어 나왔다. body는 화면을
      // 채워야 하므로 expand로 고정한다(오류 문구의 Center 정렬도 함께 해결).
      body: Stack(
        fit: StackFit.expand,
        children: [
          RefreshIndicator(
            color: context.colors.accent,
            backgroundColor: context.colors.dialogBg,
            onRefresh: () async {
              ref.invalidate(revenueProvider);
              if (user.isProCreator) {
                ref.invalidate(cashRateProvider);
              }
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: revenueAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (err, _) => Padding(
                    padding: const EdgeInsets.only(top: 80),
                    child: Center(
                        child: Text(AppLocalizations.of(context).dashLoadError,
                            style: TextStyle(color: context.colors.error)))),
                data: (revenue) {
              final int cashableAmount =
                  revenue['cashable_cash'] as int? ?? 0;
              final int pendingAmount =
                  revenue['pending_cash'] as int? ?? 0;
              final int rank = revenue['rank'] as int? ?? 0;
              final int rate =
                  revenue['revenue_rate'] as int? ?? 0;
              final int nextRankThreshold =
                  revenue['next_rank_threshold'] as int? ?? 0;

              final l10n = AppLocalizations.of(context);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildRankCard(rank, rate, nextRankThreshold),
                  const SizedBox(height: 16),
                  _buildRevenueCard(cashableAmount, pendingAmount),
                  if (user.isProCreator && cashRateAsync != null) ...[
                    const SizedBox(height: 16),
                    _buildCashRateCard(cashRateAsync),
                  ],
                  if (!user.isProCreator) ...[
                    const SizedBox(height: 16),
                    _buildProBanner(context),
                  ],
                  const SizedBox(height: 24),
                  Text(l10n.dashRevenueInfoTitle,
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: context.colors.textPrimary)),
                  const SizedBox(height: 12),
                  _buildRuleBullet(l10n.dashRevenueRate(rate.toString())),
                  _buildRuleBullet(l10n.dashRevenueRule1),
                  _buildRuleBullet(l10n.dashRevenueRule2),
                ],
              );
            },
          ),
        ),
      ),
      // 첫 진입 로딩 — 빈 본문 대신 전체 화면으로 덮는다.
      if (initialLoading)
        Positioned.fill(
          child: ColoredBox(
            color: context.colors.scaffoldBg,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: context.colors.accent),
                  const SizedBox(height: 16),
                  Text(
                    AppLocalizations.of(context).dashInitialLoading,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.colors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      // 백그라운드 갱신 중 상단 로딩 바 — 계좌·시세 조회까지 함께 추적한다.
      if (anyLoading && !initialLoading)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: LinearProgressIndicator(
              color: context.colors.accent,
              backgroundColor: Colors.transparent,
            ),
          ),
        ),
    ],
      ),
    );
  }

  Widget _buildRankCard(int rank, int rate, int nextRankThreshold) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: [context.colors.accentSurface, context.colors.scaffoldBg]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: context.colors.accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.dashCurrentRankLabel,
                  style: TextStyle(color: context.colors.accent.withValues(alpha: 0.7))),
              const SizedBox(height: 4),
              Text(l10n.dashTopRank(rank.toString()),
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: context.colors.textPrimary)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(l10n.dashAppliedRate(rate.toString()),
                  style: TextStyle(
                      color: context.colors.info,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(l10n.dashNextRankSteps((nextRankThreshold - rank).toString()),
                  style:
                      const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildRevenueCard(int cashable, int pending) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: context.colors.cardBg,
          borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.dashCashableLabel,
              style: TextStyle(color: context.colors.textTertiary)),
          const SizedBox(height: 8),
          Text(formatFam(l10n, cashable),
              style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: context.colors.accent)),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.dashPendingLabel,
                  style: TextStyle(color: context.colors.textSecondary)),
              Text('+${formatFam(l10n, pending)}',
                  style: TextStyle(color: context.colors.textPrimary)),
            ],
          ),
          const SizedBox(height: 16),
          // 팸은 현금으로 정산하지 않고 상점에서 보석·코인으로 교환한다.
          Text(l10n.dashFamUsageHint,
              style: TextStyle(color: context.colors.textTertiary, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildCashRateCard(AsyncValue<Map<String, dynamic>> cashRateAsync) {
    final l10n = AppLocalizations.of(context);
    return Card(
      color: context.colors.dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: cashRateAsync.when(
          loading: () => SizedBox(
            height: 100,
            child: Center(
              child: CircularProgressIndicator(color: context.colors.accent),
            ),
          ),
          error: (_, __) => Text(
            l10n.dashCashRateLoadError,
            style: TextStyle(color: context.colors.error, fontSize: 13),
          ),
          data: (data) {
            final double cashRate = (data['cash_rate_krw'] as num?)?.toDouble() ?? 0;
            final int revenueRate = data['revenue_rate'] as int? ?? 0;
            final double royalty = (data['expected_royalty_krw'] as num?)?.toDouble() ?? 0;
            final String date = data['date'] as String? ?? '';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.monetization_on, color: context.colors.warning, size: 18),
                    const SizedBox(width: 6),
                    Text(l10n.dashCashRateTitle,
                        style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.bold, fontSize: 15)),
                    const Spacer(),
                    Text(l10n.dashCashRateDate(date),
                        style: TextStyle(color: context.colors.textDisabled, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 12),
                _cashRateRow(l10n.dashCashRateTitle,
                    '${cashRate.toStringAsFixed(2)} ${l10n.dashCashUnit} / ${l10n.dashCashRateGemUnit}'),
                const SizedBox(height: 6),
                _cashRateRow(l10n.dashCashRateRevenueRate, '$revenueRate%'),
                const SizedBox(height: 6),
                _cashRateRow(
                  l10n.dashCashRateExpectedRoyalty,
                  '${royalty.toStringAsFixed(4)} ${l10n.dashCashUnit} / ${l10n.dashCashRateGemUnit}',
                  highlight: true,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.dashCashRateFootnote,
                  style: TextStyle(color: context.colors.textDisabled, fontSize: 11),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cashRateRow(String label, String value, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: context.colors.textSecondary, fontSize: 13)),
        Text(
          value,
          style: TextStyle(
            color: highlight ? context.colors.accent : context.colors.textPrimary,
            fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
            fontSize: 13,
          ),
        ),
      ],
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
              color: context.colors.accent.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(Icons.workspace_premium,
                color: context.colors.accent, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppLocalizations.of(context).dashProBenefit,
                style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
              ),
            ),
            Icon(Icons.chevron_right, color: context.colors.textDisabled, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildRuleBullet(String text, {Color? color}) {
    final c = color ?? context.colors.textSecondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• ', style: TextStyle(color: c, fontSize: 16)),
          Expanded(
              child:
                  Text(text, style: TextStyle(color: c, height: 1.4))),
        ],
      ),
    );
  }
}
