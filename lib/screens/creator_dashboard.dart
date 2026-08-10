import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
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

  Future<void> _showCashoutDialog(int cashableAmount) async {
    final l10n = AppLocalizations.of(context);

    // 조회 전이거나 실패한 상태에서는 등록 여부를 알 수 없다. 미등록으로
    // 단정하면 이미 계좌가 있는 유저에게 재등록을 강요하게 된다.
    final accountAsync = ref.read(payoutAccountProvider);
    if (!accountAsync.hasValue) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(accountAsync.hasError
              ? l10n.dashPayoutAccountLoadError
              : l10n.dashPayoutAccountLoading),
        ),
      );
      return;
    }

    // 등록된 지급 계좌가 없으면 통장 등록부터 유도한다.
    final account = accountAsync.value;
    if (account == null || account['registered'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.dashPayoutAccountRequired)),
      );
      await _showPayoutAccountDialog();
      return;
    }
    final maskedAccount =
        '${account['bank_code']} ${account['account_number']} (${account['account_holder']})';

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.dialogBg,
        title: Text(l10n.dashCashoutDialogTitle,
            style: TextStyle(color: ctx.colors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.dashCashoutAmount(cashableAmount.toString()),
              style: TextStyle(
                  color: ctx.colors.accent,
                  fontWeight: FontWeight.bold,
                  fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.dashCashoutAccountInfo(maskedAccount),
              style: TextStyle(color: ctx.colors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.dashCashoutImmediate,
              style: TextStyle(color: ctx.colors.textTertiary, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: ctx.colors.accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.dashSubmitButton,
                style: TextStyle(color: ctx.colors.textPrimary)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final res =
          await apiClient.requestCashout({'cash_amount': cashableAmount});

      if (!mounted) return;
      ref.invalidate(revenueProvider);
      // 토스 EXPRESS 시간창(영업일 08~15시 KST) 밖이면 다음 영업일 예약(SCHEDULED)
      final scheduled = res['schedule_type'] == 'SCHEDULED';
      final payoutDate = res['payout_date'] as String? ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(scheduled
                ? l10n.dashCashoutScheduled(payoutDate)
                : l10n.dashCashoutSuccess)),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.dashCashoutFailed;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  /// 지급 계좌(통장) 등록/변경 다이얼로그.
  Future<void> _showPayoutAccountDialog() async {
    final l10n = AppLocalizations.of(context);
    final bankCodeCtrl = TextEditingController();
    final accountCtrl = TextEditingController();
    final holderCtrl = TextEditingController();
    final residentCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.dialogBg,
        title: Text(l10n.dashPayoutAccountTitle,
            style: TextStyle(color: ctx.colors.textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
              const SizedBox(height: 12),
              _buildDialogField(
                label: l10n.dashAccountHolderLabel,
                hint: l10n.dashAccountHolderHint,
                controller: holderCtrl,
              ),
              const SizedBox(height: 12),
              _buildDialogField(
                label: l10n.dashResidentLabel,
                hint: l10n.dashResidentHint,
                controller: residentCtrl,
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
                backgroundColor: ctx.colors.accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.dashSubmitButton,
                style: TextStyle(color: ctx.colors.textPrimary)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    if (bankCodeCtrl.text.trim().isEmpty ||
        accountCtrl.text.trim().isEmpty ||
        holderCtrl.text.trim().isEmpty ||
        residentCtrl.text.trim().length != 7) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.dashValidationError)),
      );
      return;
    }

    try {
      await apiClient.registerPayoutAccount({
        'bank_code': bankCodeCtrl.text.trim(),
        'account_number': accountCtrl.text.trim(),
        'account_holder': holderCtrl.text.trim(),
        'resident_number_last': residentCtrl.text.trim(),
      });

      if (!mounted) return;
      ref.invalidate(payoutAccountProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.dashPayoutAccountSaved)),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.dashPayoutAccountSaveFailed;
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
            style: TextStyle(color: context.colors.textSecondary, fontSize: 13)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: TextStyle(color: context.colors.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                TextStyle(color: context.colors.textDisabled, fontSize: 12),
            filled: true,
            fillColor: context.colors.cardBgElevated,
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
    final payoutAccountAsync =
        user.isProCreator ? ref.watch(payoutAccountProvider) : null;

    // 첫 진입 로딩 — 본문 전체가 revenue에 걸려 있어 값이 없으면 빈 화면이 된다.
    // 새로고침은 hasValue가 남아 있어 오버레이를 다시 띄우지 않는다.
    // 계좌·시세는 각 카드가 자체 로딩을 표시하므로 조건에 넣지 않는다
    // (PRO 전환 직후 두 프로바이더가 새로 뜨면서 채워진 화면을 덮는 걸 막는다).
    final initialLoading = revenueAsync.isLoading && !revenueAsync.hasValue;
    final anyLoading = revenueAsync.isLoading ||
        (cashRateAsync?.isLoading ?? false) ||
        (payoutAccountAsync?.isLoading ?? false);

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
                ref.invalidate(payoutAccountProvider);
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
                  _buildRevenueCard(
                      cashableAmount,
                      pendingAmount,
                      user.isProCreator),
                  if (user.isProCreator && payoutAccountAsync != null) ...[
                    const SizedBox(height: 16),
                    _buildPayoutAccountCard(payoutAccountAsync),
                  ],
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

  Widget _buildRevenueCard(
      int cashable, int pending, bool isProCreator) {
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
          Text(l10n.dashCashableAmount(cashable.toString()),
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
              Text(l10n.dashPendingAmount(pending.toString()),
                  style: TextStyle(color: context.colors.textPrimary)),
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
                backgroundColor: context.colors.accent,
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
                        ? context.colors.textPrimary
                        : Colors.grey.shade500,
                    fontWeight: FontWeight.bold),
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildPayoutAccountCard(
      AsyncValue<Map<String, dynamic>> payoutAccountAsync) {
    final l10n = AppLocalizations.of(context);
    final account = payoutAccountAsync.value;
    // 값이 없으면 등록 여부를 알 수 없다 — 미등록으로 표시하면 계좌가 있는
    // 유저에게 "등록된 계좌 없음"이 뜬다. 로딩·오류를 따로 구분한다.
    final bool unknown = !payoutAccountAsync.hasValue;
    final bool registered = account?['registered'] == true;
    return Card(
      color: context.colors.dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.account_balance, color: context.colors.info, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.dashPayoutAccountTitle,
                      style: TextStyle(
                          color: context.colors.textPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(
                    unknown
                        ? (payoutAccountAsync.hasError
                            ? l10n.dashPayoutAccountLoadError
                            : l10n.dashPayoutAccountLoading)
                        : registered
                            ? '${account!['bank_code']} ${account['account_number']} (${account['account_holder']})'
                            : l10n.dashPayoutAccountNone,
                    style: TextStyle(
                        color: unknown
                            ? (payoutAccountAsync.hasError
                                ? context.colors.error
                                : context.colors.textTertiary)
                            : registered
                                ? context.colors.textSecondary
                                : context.colors.textTertiary,
                        fontSize: 12),
                  ),
                ],
              ),
            ),
            // 등록/변경 중 무엇인지 알 수 없는 동안은 버튼을 감춘다.
            // 조회 실패는 당겨서 새로고침으로 재시도한다.
            if (!unknown)
              TextButton(
                onPressed: _showPayoutAccountDialog,
                child: Text(
                  registered
                      ? l10n.dashPayoutAccountChange
                      : l10n.dashPayoutAccountRegister,
                  style: TextStyle(color: context.colors.accent, fontSize: 13),
                ),
              ),
          ],
        ),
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
