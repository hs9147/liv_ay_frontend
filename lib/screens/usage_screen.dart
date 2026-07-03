import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

class UsageScreen extends StatefulWidget {
  const UsageScreen({super.key});

  @override
  State<UsageScreen> createState() => _UsageScreenState();
}

class _UsageScreenState extends State<UsageScreen> {
  Map<String, dynamic>? _usage;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await apiClient.getUsage();
      if (mounted) setState(() { _usage = data; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _tierLabel(String tier) {
    final l10n = AppLocalizations.of(context);
    switch (tier) {
      case 'creator': return l10n.usageGradeCreator;
      case 'pro_user': return l10n.usageGradeProUser;
      case 'pro_creator': return l10n.usageGradeProCreator;
      default: return l10n.usageGradeUser;
    }
  }

  Color _tierColor(String tier) {
    switch (tier) {
      case 'creator': return context.colors.info;
      case 'pro_user': return context.colors.warning;
      case 'pro_creator': return context.colors.accent;
      default: return context.colors.textTertiary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).usageAppbarTitle),
        backgroundColor: context.colors.appBarBg,
      ),
      // 전체화면 로딩은 화면 중앙 원이 아니라 상단 로딩바로 통일한다.
      body: Stack(
        children: [
          _loading
              ? const SizedBox.shrink()
              : _usage == null
                  ? Center(
                      child: Text(AppLocalizations.of(context).usageLoadError,
                          style: TextStyle(color: context.colors.textTertiary)))
                  : _buildBody(),
          if (_loading)
            Positioned(
              top: 0, left: 0, right: 0,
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

  Widget _buildBody() {
    final data = _usage!;
    final tier = data['tier'] as String? ?? 'user';
    final date = data['date'] as String? ?? '';

    final l10n = AppLocalizations.of(context);
    final items = [
      _UsageItem(
        label: l10n.usageLabelGameTurns,
        icon: Icons.games_outlined,
        color: context.colors.success,
        data: data['game_next'] as Map<String, dynamic>? ?? {},
      ),
      _UsageItem(
        label: l10n.usageLabelImageGen,
        icon: Icons.image_outlined,
        color: context.colors.info,
        data: data['image_gen'] as Map<String, dynamic>? ?? {},
      ),
      _UsageItem(
        label: l10n.usageLabelEval,
        icon: Icons.assessment_outlined,
        color: context.colors.warning,
        data: data['content_eval'] as Map<String, dynamic>? ?? {},
      ),
      _UsageItem(
        label: l10n.usageLabelExtract,
        icon: Icons.auto_awesome_outlined,
        color: Colors.pinkAccent,
        data: data['content_extract'] as Map<String, dynamic>? ?? {},
      ),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: context.colors.cardBg,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.bar_chart, color: context.colors.accent),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _tierLabel(tier),
                      style: TextStyle(
                        color: _tierColor(tier),
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      l10n.usageDailyLabel(date),
                      style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
                    ),
                  ],
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.refresh, color: context.colors.textTertiary),
                  onPressed: () {
                    setState(() { _loading = true; _usage = null; });
                    _load();
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...items.map(_buildUsageCard),
        const SizedBox(height: 8),
        Text(
          AppLocalizations.of(context).usageDailyReset,
          style: TextStyle(color: context.colors.textDisabled, fontSize: 11),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildUsageCard(_UsageItem item) {
    final used = item.data['used'] as int? ?? 0;
    final limit = (item.data['limit'] as int?) ?? 1;
    final progress = limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;
    final isNearLimit = progress >= 0.8;
    final isMaxed = progress >= 1.0;

    final barColor = isMaxed
        ? context.colors.error
        : isNearLimit
            ? context.colors.warning
            : item.color;

    return Card(
      color: context.colors.cardBg,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(item.icon, color: item.color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                        color: context.colors.textPrimary, fontWeight: FontWeight.w500),
                  ),
                ),
                Text(
                  '$used / $limit',
                  style: TextStyle(
                    color: barColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: context.colors.divider,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
                minHeight: 6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UsageItem {
  final String label;
  final IconData icon;
  final Color color;
  final Map<String, dynamic> data;

  const _UsageItem({
    required this.label,
    required this.icon,
    required this.color,
    required this.data,
  });
}
