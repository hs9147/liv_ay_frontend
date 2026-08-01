import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../screens/store_screen.dart';
import '../screens/ugc_creation_screen.dart';

/// 미션 목록 바텀시트. 일일 미션(출석·플레이·광고)과 달성 미션(첫 콘텐츠·
/// 90점·전화 인증)의 진행/수령 상태를 보여주고, 수령 가능한 보상은 이 자리에서
/// 받는다. 달성 미션 보상은 이벤트 시점에 자동 지급되므로 상태만 표시한다.
void showMissionSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const _MissionSheet(),
  );
}

class _MissionSheet extends ConsumerStatefulWidget {
  const _MissionSheet();

  @override
  ConsumerState<_MissionSheet> createState() => _MissionSheetState();
}

class _MissionSheetState extends ConsumerState<_MissionSheet> {
  Map<String, dynamic>? _missions;
  bool _claiming = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await apiClient.getMissions();
      if (mounted) setState(() => _missions = res);
    } catch (_) {
      if (mounted) Navigator.pop(context);
    }
  }

  Map<String, dynamic>? _mission(String section, String id) {
    final list = _missions?[section] as List?;
    if (list == null) return null;
    return list.cast<Map<String, dynamic>?>().firstWhere(
          (m) => m?['id'] == id,
          orElse: () => null,
        );
  }

  /// 보상 수령. 서버가 수령을 확정(성공 또는 429=이미 수령)했을 때만 true.
  Future<bool> _claim(Future<Map<String, dynamic>> Function() call) async {
    if (_claiming) return false;
    setState(() => _claiming = true);
    var confirmed = false;
    try {
      final res = await call();
      if (res['coin_balance'] != null) {
        ref.read(userProvider.notifier).syncBalance(res['coin_balance'] as int);
      }
      if (res['gem_balance'] != null) {
        ref
            .read(userProvider.notifier)
            .updateBalance(gem: res['gem_balance'] as int);
      }
      confirmed = true;
    } on DioException catch (e) {
      confirmed = e.error is ApiException &&
          (e.error as ApiException).statusCode == 429;
    } catch (_) {
      // 네트워크 오류 등 — 아래 _load()가 서버 상태로 다시 맞춘다.
    } finally {
      if (mounted) {
        await _load();
        if (mounted) setState(() => _claiming = false);
      }
    }
    return confirmed;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(
        color: context.colors.dialogBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewPadding.bottom + 20,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: _missions == null
          ? const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.homeMissionBanner,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                _sectionLabel(l10n.missionDailySection),
                _attendanceRow(l10n),
                _playRow(l10n),
                _adRow(l10n),
                const SizedBox(height: 16),
                _sectionLabel(l10n.missionTutorialSection),
                _tutorialRow(l10n.missionFirstSinglePlay, 'first_single_play'),
                _tutorialRow(l10n.missionFirstMultiPlay, 'first_multi_play'),
                _tutorialRow(
                  l10n.missionFirstContentCreate,
                  'first_content_create',
                  onGo: () => _navigate(const UGCCreationScreen()),
                ),
                _tutorialRow(l10n.missionFirstImageGen, 'first_image_gen'),
                _tutorialRow(l10n.missionFirstBgmGen, 'first_bgm_gen'),
                const SizedBox(height: 16),
                _sectionLabel(l10n.missionAchievementSection),
                _achievementRow(
                  l10n.missionFirstContent,
                  'first_content',
                  onGo: () => _navigate(const UGCCreationScreen()),
                ),
                _achievementRow(
                  l10n.missionViral90,
                  'viral_90',
                  onGo: () => _navigate(const UGCCreationScreen()),
                ),
                _achievementRow(l10n.missionPhoneVerify, 'phone_verify'),
              ],
            )),
    );
  }

  void _navigate(Widget screen) {
    // pop 이후에는 시트의 context를 쓸 수 없으므로 NavigatorState를 먼저 잡는다.
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(builder: (_) => screen));
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: context.colors.textSecondary,
          ),
        ),
      );

  Widget _attendanceRow(AppLocalizations l10n) {
    final m = _mission('daily', 'attendance');
    final claimed = m?['claimed'] == true;
    return _row(
      title: l10n.missionAttendance,
      reward: '+${m?['reward_coin'] ?? 20}',
      trailing: claimed
          ? _doneChip(l10n)
          : _claimButton(l10n, () async {
              // 홈 출석 배너와 동일 원칙: 서버 확정 후에만 완료 상태 반영
              if (await _claim(apiClient.getDailyCoin)) {
                ref.read(userProvider.notifier).markAttendanceClaimed();
              }
            }),
    );
  }

  Widget _playRow(AppLocalizations l10n) {
    final m = _mission('daily', 'play_turns');
    final target = (m?['target'] as num?)?.toInt() ?? 5;
    final progress = (m?['progress'] as num?)?.toInt() ?? 0;
    final claimed = m?['claimed'] == true;
    return _row(
      title: '${l10n.missionPlayTurns(target)} ($progress/$target)',
      reward: '+${m?['reward_coin'] ?? 10}',
      trailing: claimed
          ? _doneChip(l10n)
          : progress >= target
              ? _claimButton(l10n, () async {
                  await _claim(apiClient.claimPlayMission);
                })
              : null,
    );
  }

  Widget _adRow(AppLocalizations l10n) {
    final m = _mission('daily', 'ad_watch');
    final target = (m?['target'] as num?)?.toInt() ?? 3;
    final progress = (m?['progress'] as num?)?.toInt() ?? 0;
    return _row(
      title: '${l10n.missionAdWatch} ($progress/$target)',
      reward: '+${m?['reward_coin'] ?? 10}',
      trailing: m?['claimed'] == true
          ? _doneChip(l10n)
          : _goButton(l10n, () => _navigate(const StoreScreen())),
    );
  }

  Widget _tutorialRow(String title, String id, {VoidCallback? onGo}) {
    final l10n = AppLocalizations.of(context);
    final m = _mission('tutorial', id);
    final achieved = m?['achieved'] == true;
    final claimed = m?['claimed'] == true;
    final gem = m?['reward_gem'];
    return _row(
      title: title,
      reward: gem != null ? '+$gem💎' : '+${m?['reward_coin'] ?? 0}',
      trailing: claimed
          ? _doneChip(l10n)
          : achieved
              ? _claimButton(l10n, () async {
                  await _claim(() => apiClient.claimTutorialMission(id));
                })
              : onGo != null
                  ? _goButton(l10n, onGo)
                  : null,
    );
  }

  Widget _achievementRow(String title, String id, {VoidCallback? onGo}) {
    final l10n = AppLocalizations.of(context);
    final m = _mission('achievement', id);
    final claimed = m?['claimed'] == true;
    final gem = m?['reward_gem'];
    return _row(
      title: title,
      reward: gem != null ? '+$gem💎' : '+${m?['reward_coin'] ?? 0}',
      trailing: claimed
          ? _doneChip(l10n)
          : onGo != null
              ? _goButton(l10n, onGo)
              : null,
    );
  }

  Widget _row({required String title, required String reward, Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontSize: 14, color: context.colors.textPrimary),
            ),
          ),
          Text(
            reward,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: context.colors.accent,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(width: 76, child: trailing),
        ],
      ),
    );
  }

  Widget _doneChip(AppLocalizations l10n) => Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: context.colors.cardBgElevated,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          l10n.missionDone,
          style: TextStyle(fontSize: 12, color: context.colors.textDisabled),
        ),
      );

  Widget _claimButton(AppLocalizations l10n, Future<void> Function() onClaim) =>
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: context.colors.accent,
          padding: const EdgeInsets.symmetric(vertical: 6),
          minimumSize: Size.zero,
        ),
        onPressed: _claiming ? null : () => onClaim(),
        child: Text(
          l10n.missionClaim,
          style: const TextStyle(fontSize: 12, color: Colors.white),
        ),
      );

  Widget _goButton(AppLocalizations l10n, VoidCallback onTap) => OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 6),
          minimumSize: Size.zero,
          side: BorderSide(color: context.colors.accent),
        ),
        onPressed: onTap,
        child: Text(
          l10n.missionGo,
          style: TextStyle(fontSize: 12, color: context.colors.accent),
        ),
      );
}
