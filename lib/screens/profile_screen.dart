import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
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
    final isEmailUser = FirebaseAuth.instance.currentUser?.providerData
            .any((p) => p.providerId == 'password') ??
        false;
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
            child: _PreferenceRow(
              icon: Icons.favorite_outline,
              title: l10n.profileCategoryPrefTitle,
              chips: _PreferenceChips(
                options: const ['all', 'female', 'male'],
                labels: [l10n.profileCategoryAll, l10n.profileCategoryFemale, l10n.profileCategoryMale],
                selected: user.preferredCategory,
                onChanged: (v) => _savePreference(context, ref, category: v),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // 플레이 방식
          Card(
            color: context.colors.cardBg,
            child: _PreferenceRow(
              icon: Icons.sports_esports_outlined,
              title: l10n.profilePlayModeTitle,
              chips: _PreferenceChips(
                options: const ['all', 'single', 'multi'],
                labels: [l10n.profilePlayModeAll, l10n.profilePlayModeSingle, l10n.profilePlayModeMulti],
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
          ],

          if (isEmailUser) ...[
            Card(
              color: context.colors.cardBg,
              child: ListTile(
                leading: Icon(Icons.lock_outline, color: context.colors.accent),
                title: Text(l10n.profileChangePasswordTitle, style: TextStyle(color: context.colors.textPrimary)),
                trailing: Icon(Icons.chevron_right, color: context.colors.textTertiary),
                onTap: () => _showChangePasswordDialog(context),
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

  /// 성인 인증 — 본인확인 제공사 인증을 마친 뒤 서버가 생년월일로 나이를 판정한다.
  ///
  /// 예전에는 "만 19세 이상입니까" 동의 다이얼로그만 띄우고 서버 플래그를 세웠다.
  /// 자가 신고라 확인이 아니었다. 인증 세션을 열어 제공사 화면으로 보내고,
  /// 돌아온 뒤 세션 id로 확정한다.
  Future<void> _doAdultVerify(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final method = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: dialogCtx.colors.dialogBg,
        title: Text(l10n.myPageAdultDialogTitle,
            style: TextStyle(color: dialogCtx.colors.textPrimary)),
        content: Text(
          l10n.myPageAdultDialogContent,
          style: TextStyle(color: dialogCtx.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(l10n.myPageDisagreeButton,
                style: const TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, 'pass'),
            child: Text(l10n.authAdultVerifyPassButton,
                style: TextStyle(color: dialogCtx.colors.accent)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, 'card'),
            child: Text(l10n.authAdultVerifyCardButton,
                style: TextStyle(color: dialogCtx.colors.accent)),
          ),
        ],
      ),
    );
    if (method == null || !context.mounted) return;

    String? verificationId;
    try {
      final res = await apiClient.startAdultVerify(method);
      verificationId = res['verification_id'] as String?;
      final url = res['verification_url'] as String?;
      final uri = url != null ? Uri.tryParse(url) : null;
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      _showAdultVerifyError(context, e, l10n);
      return;
    }
    if (verificationId == null || !context.mounted) return;

    // 제공사 화면에서 돌아온 뒤 확정. 아직 인증이 끝나지 않았으면 서버가
    // VERIFICATION_NOT_COMPLETE로 거절하므로 다시 시도하면 된다.
    try {
      await apiClient.adultVerify(
          verificationId: verificationId, method: method);
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.myPageAdultVerifComplete)),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      _showAdultVerifyError(context, e, l10n);
    }
  }

  void _showAdultVerifyError(
      BuildContext context, DioException e, AppLocalizations l10n) {
    final msg = e.error is ApiException
        ? (e.error as ApiException).localizedMessage(context)
        : l10n.myPageAdultVerifTitle;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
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
          SnackBar(content: Text(AppLocalizations.of(context).profileSavePreferenceFailed)),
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

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final currentPwCtrl = TextEditingController();
    final newPwCtrl = TextEditingController();
    final confirmPwCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setState) {
            bool loading = false;
            String? errorMsg;

            Future<void> submit() async {
              final currentPw = currentPwCtrl.text;
              final newPw = newPwCtrl.text;
              final confirmPw = confirmPwCtrl.text;

              if (currentPw.isEmpty || newPw.isEmpty || confirmPw.isEmpty) {
                setState(() => errorMsg = l10n.profileChangePasswordFillAll);
                return;
              }
              if (newPw.length < 6) {
                setState(() => errorMsg = l10n.profileChangePasswordTooShort);
                return;
              }
              if (newPw != confirmPw) {
                setState(() => errorMsg = l10n.profileChangePasswordConfirmMismatch);
                return;
              }

              setState(() {
                loading = true;
                errorMsg = null;
              });

              try {
                final user = FirebaseAuth.instance.currentUser;
                if (user != null && user.email != null) {
                  final credential = EmailAuthProvider.credential(
                    email: user.email!,
                    password: currentPw,
                  );
                  await user.reauthenticateWithCredential(credential);
                  await user.updatePassword(newPw);

                  if (dialogCtx.mounted) {
                    Navigator.pop(dialogCtx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.profileChangePasswordSuccess)),
                    );
                  }
                } else {
                  setState(() {
                    errorMsg = l10n.profileChangePasswordUserNotFound;
                    loading = false;
                  });
                }
              } on FirebaseAuthException catch (e) {
                setState(() {
                  loading = false;
                  if (e.code == 'wrong-password') {
                    errorMsg = l10n.profileChangePasswordWrongCurrent;
                  } else if (e.code == 'weak-password') {
                    errorMsg = l10n.profileChangePasswordTooWeak;
                  } else {
                    errorMsg = l10n.profileChangePasswordFailed(e.message ?? '');
                  }
                });
              } catch (e) {
                setState(() {
                  loading = false;
                  errorMsg = l10n.profileChangePasswordRetry;
                });
              }
            }

            return AlertDialog(
              backgroundColor: context.colors.dialogBg,
              title: Text(l10n.profileChangePasswordTitle, style: TextStyle(color: context.colors.textPrimary)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: currentPwCtrl,
                      obscureText: true,
                      style: TextStyle(color: context.colors.textPrimary),
                      decoration: InputDecoration(
                        labelText: l10n.profileChangePasswordCurrentLabel,
                        labelStyle: TextStyle(color: context.colors.textSecondary),
                        hintText: l10n.profileChangePasswordCurrentHint,
                        hintStyle: TextStyle(color: context.colors.textDisabled),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newPwCtrl,
                      obscureText: true,
                      style: TextStyle(color: context.colors.textPrimary),
                      decoration: InputDecoration(
                        labelText: l10n.profileChangePasswordNewLabel,
                        labelStyle: TextStyle(color: context.colors.textSecondary),
                        hintText: l10n.profileChangePasswordNewHint,
                        hintStyle: TextStyle(color: context.colors.textDisabled),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmPwCtrl,
                      obscureText: true,
                      style: TextStyle(color: context.colors.textPrimary),
                      decoration: InputDecoration(
                        labelText: l10n.profileChangePasswordConfirmLabel,
                        labelStyle: TextStyle(color: context.colors.textSecondary),
                        hintText: l10n.profileChangePasswordConfirmHint,
                        hintStyle: TextStyle(color: context.colors.textDisabled),
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorMsg!,
                        style: TextStyle(color: context.colors.error, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: loading ? null : () => Navigator.pop(dialogCtx),
                  child: Text(l10n.cancel, style: const TextStyle(color: Colors.grey)),
                ),
                TextButton(
                  onPressed: loading ? null : submit,
                  child: loading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.profileChangePasswordSubmit, style: TextStyle(color: context.colors.accent)),
                ),
              ],
            );
          },
        );
      },
    );

    currentPwCtrl.dispose();
    newPwCtrl.dispose();
    confirmPwCtrl.dispose();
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
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (int i = 0; i < options.length; i++)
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
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget chips;

  const _PreferenceRow({
    required this.icon,
    required this.title,
    required this.chips,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: context.colors.accent),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(color: context.colors.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: chips),
        ],
      ),
    );
  }
}
