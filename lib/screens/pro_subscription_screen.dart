import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../services/purchase_manager.dart';

class ProSubscriptionScreen extends ConsumerWidget {
  const ProSubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final l10n = AppLocalizations.of(context);

    final benefits = [
      ('💰', l10n.proBenefit1),
      ('🚫', l10n.proBenefit2),
      ('📊', l10n.proBenefit3),
      ('🎖', l10n.proBenefit4),
      ('⚡', l10n.proBenefit5),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.proAppbarTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatusCard(context, user),
            const SizedBox(height: 28),
            Text(
              l10n.proFeaturesTitle,
              style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ...benefits.map((b) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.$1,
                          style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(b.$2,
                            style: TextStyle(
                                color: context.colors.textSecondary, fontSize: 15, height: 1.4)),
                      ),
                    ],
                  ),
                )),
            const SizedBox(height: 28),
            _buildPurchaseCard(context, user),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () async {
                  await purchaseManager.restorePurchases();
                },
                child: Text(
                  l10n.proRestoreButton,
                  style: TextStyle(color: context.colors.textTertiary, fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.proLegalText,
              style: TextStyle(
                  color: context.colors.textDisabled, fontSize: 11, height: 1.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard(BuildContext context, UserState user) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: user.isPro
            ? Colors.purple.withValues(alpha: 0.15)
            : context.colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: user.isPro ? context.colors.accent : context.colors.divider,
        ),
      ),
      child: Row(
        children: [
          Icon(
            user.isPro ? Icons.verified : Icons.person_outline,
            color: user.isPro ? context.colors.accent : context.colors.textTertiary,
            size: 36,
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.isPro ? l10n.proProPlanLabel : l10n.proFreePlanLabel,
                style: TextStyle(
                  color: user.isPro ? context.colors.accent : context.colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Text(
                user.isPro ? l10n.proEnjoyingLabel : l10n.proUpgradePrompt,
                style: TextStyle(color: context.colors.textTertiary, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPurchaseCard(BuildContext context, UserState user) {
    final l10n = AppLocalizations.of(context);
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
            color: context.colors.accent.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Text(l10n.proMonthlyLabel,
              style: TextStyle(color: context.colors.textTertiary, fontSize: 13)),
          const SizedBox(height: 6),
          Text(
            l10n.proMonthlyPrice,
            style: TextStyle(
                color: context.colors.textPrimary,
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
                backgroundColor: context.colors.accent,
                disabledBackgroundColor: Colors.grey.shade800,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(
                user.isPro ? l10n.proSubscribingLabel : l10n.proStartButton,
                style: TextStyle(
                    color: user.isPro ? Colors.grey : context.colors.textPrimary,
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
