import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';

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
      final list = (res['transactions'] as List?)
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
      appBar: AppBar(title: const Text('거래 내역')),
      body: _transactions.isEmpty && !_isLoading
          ? const Center(
              child: Text('거래 내역이 없습니다.',
                  style: TextStyle(color: Colors.grey)))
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
                    const Divider(color: Colors.white12, height: 1),
                itemBuilder: (context, i) {
                  if (i == _transactions.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                          child: CircularProgressIndicator(
                              color: Colors.purpleAccent)),
                    );
                  }
                  return _buildTxItem(_transactions[i]);
                },
              ),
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
          style: const TextStyle(color: Colors.white, fontSize: 14)),
      subtitle: Text(
        _formatDate(createdAt),
        style: const TextStyle(color: Colors.white38, fontSize: 12),
      ),
      trailing: Text(
        '${isGain ? '+' : ''}$amount $icon',
        style: TextStyle(
          color: isGain ? Colors.greenAccent : Colors.redAccent,
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
      ),
    );
  }

  String _txTypeLabel(String type) {
    const labels = {
      'daily_coin': '출석 보너스',
      'ad_watch': '광고 시청',
      'game_turn': '게임 턴 소비',
      'gem_to_coin': '보석 → 코인 교환',
      'purchase': '보석 구매',
      'creator_revenue': '크리에이터 수익',
      'cashout': '현금화 신청',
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
