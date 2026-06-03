import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../widgets/common_app_bar_actions.dart';
import 'language_settings_screen.dart';
import 'linked_accounts_screen.dart';
import 'my_page_screen.dart';
import 'creator_dashboard.dart';
import 'transactions_screen.dart';
import 'usage_screen.dart';

class ProfileMenuScreen extends ConsumerWidget {
  const ProfileMenuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.profileAppbarTitle),
        backgroundColor: Colors.black,
        automaticallyImplyLeading: false,
        actions: const [CommonAppBarActions()],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _buildMenuItem(
            context,
            icon: Icons.person_outline,
            title: l10n.profileMyPageTitle,
            subtitle: l10n.profileMyPageSubtitle,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyPageScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          _buildMenuItem(
            context,
            icon: Icons.link,
            title: l10n.profileLinkedAccountsTitle,
            subtitle: l10n.profileLinkedAccountsSubtitle,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LinkedAccountsScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          if (user.isProCreator) ...[
            _buildMenuItem(
              context,
              icon: Icons.dashboard_outlined,
              title: l10n.profileCreatorStudioTitle,
              subtitle: l10n.profileCreatorStudioSubtitle,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CreatorDashboard()),
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
          ],
          if (!user.isProCreator) ...[
            _CreatorStatusCard(grade: user.creatorGrade),
            const Divider(color: Colors.white12, height: 1),
          ],
          _buildMenuItem(
            context,
            icon: Icons.bar_chart_outlined,
            title: l10n.profileUsageTitle,
            subtitle: l10n.profileUsageSubtitle,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const UsageScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          _buildMenuItem(
            context,
            icon: Icons.receipt_long_outlined,
            title: l10n.profileTransactionsTitle,
            subtitle: l10n.profileTransactionsSubtitle,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TransactionsScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          _buildMenuItem(
            context,
            icon: Icons.language_outlined,
            title: l10n.profileLanguageSettingsTitle,
            subtitle: l10n.profileLanguageSettingsSubtitle,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => const LanguageSettingsScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
        ],
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.purpleAccent, size: 28),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Colors.white54, fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right, color: Colors.white38),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      onTap: onTap,
    );
  }
}

class _CreatorStatusCard extends StatefulWidget {
  final String grade;
  const _CreatorStatusCard({required this.grade});

  @override
  State<_CreatorStatusCard> createState() => _CreatorStatusCardState();
}

class _CreatorStatusCardState extends State<_CreatorStatusCard> {
  Map<String, dynamic>? _status;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await apiClient.getCreatorStatus();
      if (mounted) setState(() { _status = data; _loading = false; });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gradeName = _gradeLabel(widget.grade, l10n);
    final nextGradeName = widget.grade == 'player' ? l10n.profileCreatorGrade : l10n.profileProCreatorGrade;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.star_outline, color: Colors.amber, size: 20),
              const SizedBox(width: 8),
              Text(
                '${l10n.profileCreatorStatusTitle} $gradeName',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$nextGradeName ${l10n.profileCreatorPromotionCondition}',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (_status != null)
            ..._buildConditions(_status!['conditions'] as Map<String, dynamic>? ?? {}),
        ],
      ),
    );
  }

  List<Widget> _buildConditions(Map<String, dynamic> conditions) {
    bool allMet = conditions.values.every((c) => c['met'] == true);
    final rows = conditions.entries.map((e) {
      final label = _conditionLabel(e.key);
      final current = e.value['current'];
      final required = e.value['required'];
      final met = e.value['met'] == true;
      return _ConditionRow(
        label: label,
        current: current?.toString() ?? '0',
        required: required?.toString() ?? '-',
        met: met,
      );
    }).toList();

    return [
      ...rows,
      if (allMet) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.purpleAccent.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.purpleAccent),
          ),
          child: Text(
            AppLocalizations.of(context).profileCreatorQualified,
            style: TextStyle(
              color: Colors.purpleAccent,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ],
    ];
  }

  String _gradeLabel(String grade, AppLocalizations l10n) {
    switch (grade) {
      case 'creator': return l10n.profileCreatorGrade;
      case 'pro_creator': return l10n.profileProCreatorGrade;
      default: return l10n.profileNormalGrade;
    }
  }

  String _conditionLabel(String key) {
    final l10n = AppLocalizations.of(context);
    switch (key) {
      case 'attendance_days': return l10n.conditionAttendanceDays;
      case 'eval_score_90': return l10n.conditionEvalScore90;
      case 'unique_users_10': return l10n.conditionUniqueUsers10;
      case 'play_count_100': return l10n.conditionPlayCount100;
      case 'unique_users_30': return l10n.conditionUniqueUsers30;
      case 'rating_15_3_5': return l10n.conditionRating1535;
      default: return key;
    }
  }
}

class _ConditionRow extends StatelessWidget {
  final String label;
  final String current;
  final String required;
  final bool met;

  const _ConditionRow({
    required this.label,
    required this.current,
    required this.required,
    required this.met,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            met ? Icons.check_circle : Icons.radio_button_unchecked,
            color: met ? Colors.greenAccent : Colors.white38,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: met ? Colors.white : Colors.white70,
                fontSize: 13,
              ),
            ),
          ),
          Text(
            '$current / $required',
            style: TextStyle(
              color: met ? Colors.greenAccent : Colors.white38,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
