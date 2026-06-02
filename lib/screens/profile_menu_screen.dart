import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';
import '../services/audio_manager.dart';
import '../widgets/common_app_bar_actions.dart';
import 'linked_accounts_screen.dart';
import 'my_page_screen.dart';
import 'creator_dashboard.dart';
import 'transactions_screen.dart';
import 'usage_screen.dart';

class ProfileMenuScreen extends ConsumerStatefulWidget {
  const ProfileMenuScreen({super.key});

  @override
  ConsumerState<ProfileMenuScreen> createState() => _ProfileMenuScreenState();
}

class _ProfileMenuScreenState extends ConsumerState<ProfileMenuScreen> {
  late double _bgmVolume;
  late double _sfxVolume;
  bool _langSaving = false;

  @override
  void initState() {
    super.initState();
    final audio = ref.read(audioManagerProvider);
    _bgmVolume = audio.bgmVolume;
    _sfxVolume = audio.sfxVolume;
  }

  Future<void> _setLanguage({String? uiLanguage, String? gameLanguage}) async {
    setState(() => _langSaving = true);
    try {
      await apiClient.patchLanguage(
          uiLanguage: uiLanguage, gameLanguage: gameLanguage);
      ref.read(userProvider.notifier).updateLanguage(
          uiLanguage: uiLanguage, gameLanguage: gameLanguage);
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '저장에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('저장에 실패했습니다.')));
      }
    } finally {
      if (mounted) setState(() => _langSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final audio = ref.read(audioManagerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('프로필'),
        backgroundColor: Colors.black,
        automaticallyImplyLeading: false,
        actions: const [CommonAppBarActions()],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 8),

          // ── 계정 ────────────────────────────────────────────
          _buildMenuItem(
            context,
            icon: Icons.person_outline,
            title: '마이페이지',
            subtitle: '프로필, 성인 인증, 회원 탈퇴',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MyPageScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          _buildMenuItem(
            context,
            icon: Icons.link,
            title: '연동 계정 관리',
            subtitle: 'Google · Apple · 이메일 · 전화번호',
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
              title: 'PRO 크리에이터 스튜디오',
              subtitle: '수익 현황, 정산 신청',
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
            title: '사용량',
            subtitle: 'AI 기능 일일 한도 현황',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const UsageScreen()),
            ),
          ),
          const Divider(color: Colors.white12, height: 1),
          _buildMenuItem(
            context,
            icon: Icons.receipt_long_outlined,
            title: '거래 내역',
            subtitle: '코인, 보석, 구매 내역',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TransactionsScreen()),
            ),
          ),

          // ── 설정 섹션 ──────────────────────────────────────
          const Divider(color: Colors.white12, height: 1),
          const _SectionLabel('설정'),

          // 음량
          _SettingsCard(
            icon: Icons.volume_up_outlined,
            title: '음량',
            child: Column(
              children: [
                _VolumeRow(
                  icon: Icons.music_note_outlined,
                  label: 'BGM',
                  value: _bgmVolume,
                  onChanged: (v) {
                    setState(() => _bgmVolume = v);
                    audio.setBgmVolume(v);
                  },
                ),
                const SizedBox(height: 2),
                _VolumeRow(
                  icon: Icons.graphic_eq,
                  label: '효과음',
                  value: _sfxVolume,
                  onChanged: (v) {
                    setState(() => _sfxVolume = v);
                    audio.setSfxVolume(v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // 언어
          _SettingsCard(
            icon: Icons.language_outlined,
            title: '언어',
            trailing: _langSaving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white54))
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _LangSection(
                  label: 'UI',
                  current: user.uiLanguage,
                  saving: _langSaving,
                  onSelect: (code) => _setLanguage(uiLanguage: code),
                ),
                const SizedBox(height: 16),
                _LangSection(
                  label: '게임플레이',
                  current: user.gameLanguage,
                  saving: _langSaving,
                  onSelect: (code) => _setLanguage(gameLanguage: code),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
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
      title: Text(title,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle,
          style: const TextStyle(color: Colors.white54, fontSize: 12)),
      trailing: const Icon(Icons.chevron_right, color: Colors.white38),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      onTap: onTap,
    );
  }
}

// ── 섹션 레이블 ─────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: Colors.white38,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

// ── 설정 카드 ────────────────────────────────────────────────────

class _SettingsCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SettingsCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E2C),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.purpleAccent, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                if (trailing != null) ...[
                  const Spacer(),
                  trailing!,
                ],
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

// ── 볼륨 슬라이더 행 ─────────────────────────────────────────────

class _VolumeRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  const _VolumeRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.white54, size: 18),
        const SizedBox(width: 8),
        SizedBox(
          width: 48,
          child: Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape:
                  const RoundSliderThumbShape(enabledThumbRadius: 7),
              overlayShape:
                  const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: Slider(
              value: value,
              onChanged: onChanged,
              activeColor: Colors.purpleAccent,
              inactiveColor: Colors.white24,
            ),
          ),
        ),
        SizedBox(
          width: 34,
          child: Text(
            '${(value * 100).round()}%',
            textAlign: TextAlign.right,
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

// ── 언어 선택 섹션 ────────────────────────────────────────────────

class _LangSection extends StatelessWidget {
  static const _langs = [
    ('ko', '한국어', '🇰🇷'),
    ('en', 'English', '🇺🇸'),
    ('ja', '日本語', '🇯🇵'),
    ('zh', '中文', '🇨🇳'),
  ];

  final String label;
  final String current;
  final bool saving;
  final ValueChanged<String> onSelect;

  const _LangSection({
    required this.label,
    required this.current,
    required this.saving,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: _langs.map((lang) {
            final (code, name, flag) = lang;
            final selected = current == code;
            return GestureDetector(
              onTap: saving ? null : () => onSelect(code),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.purpleAccent.withOpacity(0.15)
                      : const Color(0xFF2A2A3E),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color:
                        selected ? Colors.purpleAccent : Colors.white12,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(flag, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 6),
                    Text(
                      name,
                      style: TextStyle(
                        color: selected
                            ? Colors.purpleAccent
                            : Colors.white54,
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ── 크리에이터 현황 카드 (기존 유지) ─────────────────────────────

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
    final gradeName = _gradeLabel(widget.grade);
    final nextGradeName =
        widget.grade == 'player' ? '크리에이터' : 'PRO 크리에이터';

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
                '크리에이터 현황: $gradeName',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('$nextGradeName 승급 조건',
              style:
                  const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 10),
          if (_loading)
            const Center(
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_status != null)
            ..._buildConditions(
                _status!['conditions'] as Map<String, dynamic>? ?? {}),
        ],
      ),
    );
  }

  List<Widget> _buildConditions(Map<String, dynamic> conditions) {
    final allMet = conditions.values.every((c) => c['met'] == true);
    final rows = conditions.entries.map((e) {
      final label = _conditionLabel(e.key);
      final current = e.value['current'];
      final required = e.value['required'];
      final met = e.value['met'] == true;
      return _ConditionRow(
          label: label,
          current: current?.toString() ?? '0',
          required: required?.toString() ?? '-',
          met: met);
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
          child: const Text(
            '크리에이터 자격 달성! 자동 승급됩니다.',
            style: TextStyle(
                color: Colors.purpleAccent,
                fontWeight: FontWeight.bold,
                fontSize: 13),
          ),
        ),
      ],
    ];
  }

  String _gradeLabel(String grade) {
    switch (grade) {
      case 'creator': return '크리에이터';
      case 'pro_creator': return 'PRO 크리에이터';
      default: return '일반 유저';
    }
  }

  String _conditionLabel(String key) {
    switch (key) {
      case 'attendance_days': return '출석 일수';
      case 'eval_score_90': return '흥행 기대치 90점+';
      case 'unique_users_10': return '고유 플레이어 10명+';
      case 'play_count_100': return '플레이수 100회+';
      case 'unique_users_30': return '고유 플레이어 30명+';
      case 'rating_15_3_5': return '평가 15건 + 별점 3.5+';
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
            child: Text(label,
                style: TextStyle(
                    color: met ? Colors.white : Colors.white70,
                    fontSize: 13)),
          ),
          Text('$current / $required',
              style: TextStyle(
                  color: met ? Colors.greenAccent : Colors.white38,
                  fontSize: 12)),
        ],
      ),
    );
  }
}
