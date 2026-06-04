import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../providers/creator_provider.dart';
import 'pro_subscription_screen.dart';

class CreatorDashboard extends ConsumerStatefulWidget {
  const CreatorDashboard({super.key});

  @override
  ConsumerState<CreatorDashboard> createState() => _CreatorDashboardState();
}

class _CreatorDashboardState extends ConsumerState<CreatorDashboard> {

  Future<void> _showCashoutDialog(int cashableAmount) async {
    final l10n = AppLocalizations.of(context);
    final bankCodeCtrl = TextEditingController();
    final accountCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(l10n.dashCashoutDialogTitle,
            style: const TextStyle(color: Colors.white)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.dashCashoutAmount(cashableAmount.toString()),
                style: const TextStyle(
                    color: Colors.purpleAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.dashCashoutPayday,
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 20),
              _buildDialogField(
                label: l10n.dashBankCodeLabel,
                hint: l10n.dashBankCodeHint,
                controller: bankCodeCtrl,
              ),
              const SizedBox(height: 12),
              _buildDialogField(
                label: l10n.dashAccountLabel,
                hint: l10n.dashAccountHint,
                controller: accountCtrl,
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.dashSubmitButton,
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    if (bankCodeCtrl.text.trim().isEmpty || accountCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.dashValidationError)),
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
        SnackBar(content: Text(l10n.dashCashoutSuccess)),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : l10n.dashCashoutFailed;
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
    final cashRateAsync = user.isProCreator ? ref.watch(cashRateProvider) : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).dashAppbarTitle),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(revenueProvider);
          if (user.isProCreator) ref.invalidate(cashRateProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: revenueAsync.when(
            loading: () => const Center(
                child: CircularProgressIndicator(
                    color: Colors.purpleAccent)),
            error: (err, _) => Center(
                child: Text(AppLocalizations.of(context).dashLoadError,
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

              final l10n = AppLocalizations.of(context);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildRankCard(rank, rate, nextRankThreshold),
                  const SizedBox(height: 16),
                  _buildRevenueCard(
                      cashableAmount,
                      pendingAmount,
                      excludedAmount,
                      user.isProCreator),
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
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 12),
                  _buildRuleBullet(l10n.dashRevenueRate(rate.toString())),
                  _buildRuleBullet(l10n.dashRevenueRule1),
                  _buildRuleBullet(l10n.dashRevenueRule2),
                  _buildRuleBullet(l10n.dashRevenueRule3, color: Colors.redAccent),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildRankCard(int rank, int rate, int nextRankThreshold) {
    final l10n = AppLocalizations.of(context);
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
              Text(l10n.dashCurrentRankLabel,
                  style: TextStyle(color: Colors.purple.shade200)),
              const SizedBox(height: 4),
              Text(l10n.dashTopRank(rank.toString()),
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white)),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(l10n.dashAppliedRate(rate.toString()),
                  style: const TextStyle(
                      color: Colors.cyanAccent,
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

  Widget _buildRevenueCard(
      int cashable, int pending, int excluded, bool isProCreator) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: const Color(0xFF1E1E2C),
          borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.dashCashableLabel,
              style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 8),
          Text(l10n.dashCashableAmount(cashable.toString()),
              style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Colors.purpleAccent)),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.dashPendingLabel,
                  style: const TextStyle(color: Colors.white70)),
              Text(l10n.dashPendingAmount(pending.toString()),
                  style: const TextStyle(color: Colors.white)),
            ],
          ),
          const Divider(color: Colors.white12, height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: Colors.redAccent, size: 16),
                  const SizedBox(width: 4),
                  Text(l10n.dashExcludedLabel,
                      style: const TextStyle(color: Colors.redAccent)),
                ],
              ),
              Text(l10n.dashExcludedAmount(excluded.toString()),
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
              onPressed: isProCreator && cashable >= 10000
                  ? () => _showCashoutDialog(cashable)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent,
                disabledBackgroundColor: Colors.grey.shade800,
              ),
              child: Text(
                !isProCreator
                    ? l10n.dashCashoutNeedsPro
                    : cashable < 10000
                        ? l10n.dashCashoutMinAmount(cashable.toString())
                        : l10n.dashCashoutButton,
                style: TextStyle(
                    color: isProCreator && cashable >= 10000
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

  Widget _buildCashRateCard(AsyncValue<Map<String, dynamic>> cashRateAsync) {
    return Card(
      color: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: cashRateAsync.when(
          loading: () => const Center(
              child: CircularProgressIndicator(color: Colors.purpleAccent)),
          error: (_, __) => Text(
            '캐시 시세를 불러올 수 없습니다.',
            style: const TextStyle(color: Colors.red, fontSize: 13),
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
                    const Icon(Icons.monetization_on, color: Colors.amber, size: 18),
                    const SizedBox(width: 6),
                    const Text('캐시 시세',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    const Spacer(),
                    Text('기준일: $date',
                        style: const TextStyle(color: Colors.white38, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 12),
                _cashRateRow('캐시 시세', '${cashRate.toStringAsFixed(2)} KRW / 보석'),
                const SizedBox(height: 6),
                _cashRateRow('수익률', '$revenueRate%'),
                const SizedBox(height: 6),
                _cashRateRow(
                  '예상 로열티',
                  '${royalty.toStringAsFixed(4)} KRW / 보석',
                  highlight: true,
                ),
                const SizedBox(height: 8),
                const Text(
                  '* 보석 1개 소비 시 크리에이터에게 귀속되는 예상 금액입니다.\n* 매일 자정 업데이트됩니다.',
                  style: TextStyle(color: Colors.white38, fontSize: 11),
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
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        Text(
          value,
          style: TextStyle(
            color: highlight ? Colors.purpleAccent : Colors.white,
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
              color: Colors.purpleAccent.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.workspace_premium,
                color: Colors.purpleAccent, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppLocalizations.of(context).dashProBenefit,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white38, size: 18),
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
