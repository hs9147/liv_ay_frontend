import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/app_colors.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import 'auth_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myPageAppbarTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 프로필 카드
          Card(
            color: context.colors.cardBg,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: CircleAvatar(
                backgroundColor: context.colors.accent,
                child: Icon(Icons.person, color: context.colors.textPrimary),
              ),
              title: Text(
                user.nickname.isEmpty ? l10n.myPageNicknameEmpty : user.nickname,
                style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                l10n.myPageCoinsGems(user.coins.toString(), user.gems.toString()) +
                '${user.isPro ? " · PRO" : ""}',
                style: TextStyle(color: context.colors.textTertiary),
              ),
              trailing: IconButton(
                icon: Icon(Icons.edit_outlined, color: context.colors.textSecondary),
                tooltip: l10n.myPageNicknameTooltip,
                onPressed: () => _showNicknameDialog(context, ref, user.nickname),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // 선호 카테고리
          Card(
            color: context.colors.cardBg,
            child: ListTile(
              leading: Icon(Icons.favorite_outline, color: context.colors.accent),
              title: Text('선호 카테고리', style: TextStyle(color: context.colors.textPrimary)),
              trailing: _PreferenceChips(
                options: const ['all', 'female', 'male'],
                labels: const ['무관', '여성향', '남성향'],
                selected: user.preferredCategory,
                onChanged: (v) => _savePreference(context, ref, category: v),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // 플레이 방식
          Card(
            color: context.colors.cardBg,
            child: ListTile(
              leading: Icon(Icons.sports_esports_outlined, color: context.colors.accent),
              title: Text('플레이 방식', style: TextStyle(color: context.colors.textPrimary)),
              trailing: _PreferenceChips(
                options: const ['all', 'single', 'multi'],
                labels: const ['모두', '싱글', '멀티'],
                selected: user.preferredPlayMode,
                onChanged: (v) => _savePreference(context, ref, playMode: v),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 성인 인증
          Card(
            color: context.colors.cardBg,
            child: ListTile(
              leading: Icon(
                Icons.verified_user,
                color: user.isAdultVerified ? Colors.green : context.colors.textTertiary,
              ),
              title: Text(l10n.myPageAdultVerifTitle, style: TextStyle(color: context.colors.textPrimary)),
              subtitle: Text(
                user.isAdultVerified ? l10n.myPageAdultVerifComplete : l10n.myPageAdultVerifIncomplete,
                style: TextStyle(
                  color: user.isAdultVerified ? Colors.green : context.colors.textTertiary,
                ),
              ),
              trailing: user.isAdultVerified
                  ? const Icon(Icons.check_circle, color: Colors.green)
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: context.colors.accent),
                      onPressed: () => _doAdultVerify(context, ref),
                      child: Text(l10n.myPageVerifyButton,
                          style: TextStyle(color: context.colors.textPrimary)),
                    ),
            ),
          ),
          const SizedBox(height: 8),

          // NSFW 필터 (성인 인증 완료 시에만 표시)
          if (user.isAdultVerified) ...[
            Card(
              color: context.colors.cardBg,
              child: SwitchListTile(
                secondary: Icon(Icons.visibility_off_outlined,
                    color: context.colors.accent),
                title: Text(l10n.myPageNsfwTitle,
                    style: TextStyle(color: context.colors.textPrimary)),
                subtitle: Text(
                  l10n.myPageNsfwDesc,
                  style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
                ),
                value: user.nsfwEnabled,
                activeColor: context.colors.accent,
                onChanged: (val) => _toggleNsfw(context, ref, val),
              ),
            ),
            const SizedBox(height: 8),
          ],

          Divider(color: context.colors.divider),
          const SizedBox(height: 8),

          // 로그아웃
          ListTile(
            leading: Icon(Icons.logout, color: context.colors.textSecondary),
            title: Text(l10n.myPageLogoutTitle, style: TextStyle(color: context.colors.textPrimary)),
            onTap: () => _confirmLogout(context, ref),
          ),

          Divider(color: context.colors.divider),
          const SizedBox(height: 8),

          // 탈퇴
          if (!user.hasPendingWithdraw)
            ListTile(
              leading: Icon(Icons.exit_to_app, color: context.colors.error),
              title: Text(l10n.myPageWithdrawTitle,
                  style: TextStyle(color: context.colors.error)),
              subtitle: Text(
                l10n.myPageWithdrawDesc,
                style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
              ),
              onTap: () => _confirmWithdraw(context, ref),
            )
          else
            ListTile(
              leading: const Icon(Icons.cancel, color: Colors.orange),
              title: Text(
                l10n.myPageWithdrawCancelTitle(
                  user.withdrawRequestedAt?.toLocal().toString().split('.').first ?? ''),
                style: const TextStyle(color: Colors.orange)),
              subtitle: Text(
                l10n.myPageWithdrawCancelDesc,
                style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
              ),
              onTap: () => _cancelWithdraw(context, ref),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(l10n.myPageLogoutTitle, style: TextStyle(color: context.colors.textPrimary)),
        content: Text(l10n.myPageLogoutConfirm,
            style: TextStyle(color: context.colors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.myPageLogoutTitle,
                style: TextStyle(color: context.colors.textSecondary)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AuthScreen()),
        (route) => false,
      );
    }
  }

  Future<void> _showNicknameDialog(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: current);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(l10n.myPageNicknameDialogTitle,
            style: TextStyle(color: context.colors.textPrimary)),
        content: TextField(
          controller: controller,
          maxLength: 20,
          style: TextStyle(color: context.colors.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.myPageNicknameHint,
            hintStyle: TextStyle(color: context.colors.textDisabled),
            counterStyle: TextStyle(color: context.colors.textDisabled),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.myPageChangeButton,
                style: TextStyle(color: context.colors.accent)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await apiClient.updateNickname(controller.text.trim());
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.myPageNicknameChanged)),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.myPageNicknameChangeFailed;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _toggleNsfw(
      BuildContext context, WidgetRef ref, bool enabled) async {
    try {
      await apiClient.setNsfwFilter(enabled);
      await ref.read(userProvider.notifier).fetchMe();
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).myPageNsfwChangeFailed;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _doAdultVerify(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(l10n.myPageAdultDialogTitle,
            style: TextStyle(color: context.colors.textPrimary)),
        content: Text(
          l10n.myPageAdultDialogContent,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.myPageDisagreeButton, style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.myPageAgreeButton,
                style: TextStyle(color: context.colors.accent)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await apiClient.adultVerify();
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.myPageAdultVerifComplete)),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.myPageAdultVerifTitle;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _confirmWithdraw(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(l10n.myPageWithdrawTitle,
            style: TextStyle(color: context.colors.error)),
        content: Text(
          l10n.myPageWithdrawDesc,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.myPageWithdrawTitle,
                style: TextStyle(color: context.colors.error)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await apiClient.requestWithdraw();
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.myPageWithdrawCancelDesc)),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.myPageWithdrawTitle;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _savePreference(BuildContext context, WidgetRef ref,
      {String? category, String? playMode}) async {
    try {
      await apiClient.patchPreferences(category: category, playMode: playMode);
      ref.read(userProvider.notifier).updatePreferences(
        category: category, playMode: playMode,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('설정 저장에 실패했습니다.')),
        );
      }
    }
  }

  Future<void> _cancelWithdraw(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    try {
      await apiClient.cancelWithdraw();
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.navCancelDeletion)),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.navCancelDeletionError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }
}

class _PreferenceChips extends StatelessWidget {
  final List<String> options;
  final List<String> labels;
  final String selected;
  final ValueChanged<String> onChanged;

  const _PreferenceChips({
    required this.options,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          GestureDetector(
            onTap: () => onChanged(options[i]),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: selected == options[i]
                    ? context.colors.accent.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected == options[i]
                      ? context.colors.accent
                      : context.colors.divider,
                ),
              ),
              child: Text(
                labels[i],
                style: TextStyle(
                  color: selected == options[i]
                      ? context.colors.accent
                      : context.colors.textTertiary,
                  fontSize: 12,
                  fontWeight: selected == options[i]
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
