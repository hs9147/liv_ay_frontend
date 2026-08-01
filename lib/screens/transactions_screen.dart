import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_isLoading || !_hasMore) return;
    setState(() => _isLoading = true);
    try {
      final res = await apiClient.getTransactions(_page);
      final list = (res['items'] as List?)
              ?.cast<Map<String, dynamic>>() ??
          [];
      setState(() {
        _transactions.addAll(list);
        _hasMore = list.length >= 20;
        _page++;
        _isLoading = false;
      });
    } catch (_) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).transAppbarTitle)),
      body: Stack(
        children: [
          _transactions.isEmpty && _isLoading
              ? const SizedBox.shrink()
              : _transactions.isEmpty
              ? Center(
                  child: Text(AppLocalizations.of(context).transEmpty,
                      style: const TextStyle(color: Colors.grey)))
              : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n is ScrollEndNotification &&
                    n.metrics.pixels >= n.metrics.maxScrollExtent - 200) {
                  _loadMore();
                }
                return false;
              },
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: _transactions.length + (_hasMore ? 1 : 0),
                separatorBuilder: (_, __) =>
                    Divider(color: context.colors.divider, height: 1),
                itemBuilder: (context, i) {
                  if (i == _transactions.length) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(
                          child: CircularProgressIndicator(
                              color: context.colors.accent)),
                    );
                  }
                  return _buildTxItem(_transactions[i]);
                },
              ),
            ),
          // 초기 로딩 시 상단 로딩 바 표시
          if (_transactions.isEmpty && _isLoading)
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

  Widget _buildTxItem(Map<String, dynamic> tx) {
    final amount = tx['amount'] as int? ?? 0;
    final isGain = amount > 0;
    final type = tx['type'] as String? ?? '';
    final desc = tx['description'] as String? ??
        tx['detail'] as String? ??
        _txTypeLabel(type);
    final createdAt = tx['created_at'] as String? ?? '';
    final currency = tx['currency'] as String? ?? 'coin';
    final icon = currency == 'gem' ? '💎' : '🪙';

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(desc,
          style: TextStyle(color: context.colors.textPrimary, fontSize: 14)),
      subtitle: Text(
        _formatDate(createdAt),
        style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
      ),
      trailing: Text(
        '${isGain ? '+' : ''}$amount $icon',
        style: TextStyle(
          color: isGain ? context.colors.success : context.colors.error,
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
      ),
    );
  }

  String _txTypeLabel(String type) {
    final l10n = AppLocalizations.of(context);
    final labels = {
      'daily_coin': l10n.transDailyBonus,
      'play_mission': l10n.transPlayMission,
      'tutorial_mission': l10n.transTutorialMission,
      'ad_watch': l10n.transAdWatch,
      'game_turn': l10n.transGameTurn,
      'gem_to_coin': l10n.transGemToCoin,
      'purchase': l10n.transPurchase,
      'creator_revenue': l10n.transCreatorRevenue,
      'cashout': l10n.transCashout,
    };
    return labels[type] ?? type;
  }

  String _formatDate(String iso) {
    if (iso.isEmpty) return '';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.year}.${dt.month.toString().padLeft(2, '0')}.${dt.day.toString().padLeft(2, '0')} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }
}
