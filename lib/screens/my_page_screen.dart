import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import 'auth_screen.dart';

class MyPageScreen extends ConsumerWidget {
  const MyPageScreen({super.key});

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
            color: const Color(0xFF1E1E2C),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: const CircleAvatar(
                backgroundColor: Colors.purpleAccent,
                child: Icon(Icons.person, color: Colors.white),
              ),
              title: Text(
                user.nickname.isEmpty ? l10n.myPageNicknameEmpty : user.nickname,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                l10n.myPageCoinsGems(user.coins.toString(), user.gems.toString()) +
                '${user.isPro ? " · PRO" : ""}',
                style: const TextStyle(color: Colors.white54),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.edit_outlined, color: Colors.white70),
                tooltip: l10n.myPageNicknameTooltip,
                onPressed: () => _showNicknameDialog(context, ref, user.nickname),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 성인 인증
          Card(
            color: const Color(0xFF1E1E2C),
            child: ListTile(
              leading: Icon(
                Icons.verified_user,
                color: user.isAdultVerified ? Colors.green : Colors.white54,
              ),
              title: Text(l10n.myPageAdultVerifTitle, style: const TextStyle(color: Colors.white)),
              subtitle: Text(
                user.isAdultVerified ? l10n.myPageAdultVerifComplete : l10n.myPageAdultVerifIncomplete,
                style: TextStyle(
                  color: user.isAdultVerified ? Colors.green : Colors.white54,
                ),
              ),
              trailing: user.isAdultVerified
                  ? const Icon(Icons.check_circle, color: Colors.green)
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purpleAccent),
                      onPressed: () => _doAdultVerify(context, ref),
                      child: Text(l10n.myPageVerifyButton,
                          style: const TextStyle(color: Colors.white)),
                    ),
            ),
          ),
          const SizedBox(height: 8),

          // NSFW 필터 (성인 인증 완료 시에만 표시)
          if (user.isAdultVerified) ...[
            Card(
              color: const Color(0xFF1E1E2C),
              child: SwitchListTile(
                secondary: const Icon(Icons.visibility_off_outlined,
                    color: Colors.purpleAccent),
                title: Text(l10n.myPageNsfwTitle,
                    style: const TextStyle(color: Colors.white)),
                subtitle: Text(
                  l10n.myPageNsfwDesc,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                value: user.nsfwEnabled,
                activeColor: Colors.purpleAccent,
                onChanged: (val) => _toggleNsfw(context, ref, val),
              ),
            ),
            const SizedBox(height: 8),
          ],

          const Divider(color: Colors.white12),
          const SizedBox(height: 8),

          // 로그아웃
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.white70),
            title: Text(l10n.myPageLogoutTitle, style: const TextStyle(color: Colors.white)),
            onTap: () => _confirmLogout(context, ref),
          ),

          const Divider(color: Colors.white12),
          const SizedBox(height: 8),

          // 탈퇴
          if (!user.hasPendingWithdraw)
            ListTile(
              leading: const Icon(Icons.exit_to_app, color: Colors.redAccent),
              title: Text(l10n.myPageWithdrawTitle,
                  style: const TextStyle(color: Colors.redAccent)),
              subtitle: Text(
                l10n.myPageWithdrawDesc,
                style: const TextStyle(color: Colors.white38, fontSize: 12),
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
                style: const TextStyle(color: Colors.white38, fontSize: 12),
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
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(l10n.myPageLogoutTitle, style: const TextStyle(color: Colors.white)),
        content: Text(l10n.myPageLogoutConfirm,
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.myPageLogoutTitle,
                style: const TextStyle(color: Colors.white70)),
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
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(l10n.myPageNicknameDialogTitle,
            style: const TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          maxLength: 20,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: l10n.myPageNicknameHint,
            hintStyle: const TextStyle(color: Colors.white38),
            counterStyle: const TextStyle(color: Colors.white38),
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
                style: const TextStyle(color: Colors.purpleAccent)),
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
          ? (e.error as ApiException).message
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
          ? (e.error as ApiException).message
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
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(l10n.myPageAdultDialogTitle,
            style: const TextStyle(color: Colors.white)),
        content: Text(
          l10n.myPageAdultDialogContent,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.myPageDisagreeButton, style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.myPageAgreeButton,
                style: const TextStyle(color: Colors.purpleAccent)),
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
          ? (e.error as ApiException).message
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
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(l10n.myPageWithdrawTitle,
            style: const TextStyle(color: Colors.redAccent)),
        content: Text(
          l10n.myPageWithdrawDesc,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.myPageWithdrawTitle,
                style: const TextStyle(color: Colors.redAccent)),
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
          ? (e.error as ApiException).message
          : l10n.myPageWithdrawTitle;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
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
          ? (e.error as ApiException).message
          : l10n.navCancelDeletionError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }
}
