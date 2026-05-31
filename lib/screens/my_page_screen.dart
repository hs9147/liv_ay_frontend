import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';
import 'auth_screen.dart';

class MyPageScreen extends ConsumerWidget {
  const MyPageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(userProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('마이페이지')),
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
                user.nickname.isEmpty ? '(닉네임 없음)' : user.nickname,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${user.coins}코인 · ${user.gems}보석'
                '${user.isPro ? " · PRO" : ""}',
                style: const TextStyle(color: Colors.white54),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.edit_outlined, color: Colors.white70),
                tooltip: '닉네임 변경',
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
              title: const Text('성인 인증', style: TextStyle(color: Colors.white)),
              subtitle: Text(
                user.isAdultVerified ? '인증 완료' : '미완료 (성인 콘텐츠 접근 제한)',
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
                      child: const Text('인증하기',
                          style: TextStyle(color: Colors.white)),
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
                title: const Text('NSFW 필터 해제',
                    style: TextStyle(color: Colors.white)),
                subtitle: const Text(
                  '성인 콘텐츠를 피드에 표시합니다',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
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
            title: const Text('로그아웃', style: TextStyle(color: Colors.white)),
            onTap: () => _confirmLogout(context, ref),
          ),

          const Divider(color: Colors.white12),
          const SizedBox(height: 8),

          // 탈퇴
          if (!user.hasPendingWithdraw)
            ListTile(
              leading: const Icon(Icons.exit_to_app, color: Colors.redAccent),
              title: const Text('탈퇴',
                  style: TextStyle(color: Colors.redAccent)),
              subtitle: const Text(
                '탈퇴 요청 후 24시간 보류 기간이 있습니다.',
                style: TextStyle(color: Colors.white38, fontSize: 12),
              ),
              onTap: () => _confirmWithdraw(context, ref),
            )
          else
            ListTile(
              leading: const Icon(Icons.cancel, color: Colors.orange),
              title: const Text('탈퇴 취소',
                  style: TextStyle(color: Colors.orange)),
              subtitle: Text(
                '탈퇴 요청일: ${user.withdrawRequestedAt?.toLocal().toString().split(".").first}\n'
                '24시간 이내 취소 가능',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              onTap: () => _cancelWithdraw(context, ref),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('로그아웃', style: TextStyle(color: Colors.white)),
        content: const Text('로그아웃 하시겠습니까?',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('로그아웃',
                style: TextStyle(color: Colors.white70)),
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
    final controller = TextEditingController(text: current);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('닉네임 변경',
            style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          maxLength: 20,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: '새 닉네임 (2~20자)',
            hintStyle: TextStyle(color: Colors.white38),
            counterStyle: TextStyle(color: Colors.white38),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('변경',
                style: TextStyle(color: Colors.purpleAccent)),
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
          const SnackBar(content: Text('닉네임이 변경되었습니다.')),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).message
          : '닉네임 변경에 실패했습니다.';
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
          : 'NSFW 설정 변경에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _doAdultVerify(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('성인 인증',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          '만 19세 이상이며 성인 콘텐츠 이용에 동의합니까?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('아니오', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('동의',
                style: TextStyle(color: Colors.purpleAccent)),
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
          const SnackBar(content: Text('성인 인증이 완료되었습니다.')),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).message
          : '성인 인증에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _confirmWithdraw(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('탈퇴 요청',
            style: TextStyle(color: Colors.redAccent)),
        content: const Text(
          '탈퇴 요청 시 24시간 후 계정이 영구 삭제되며,\n'
          '보유 코인/보석/콘텐츠가 모두 사라집니다.\n\n'
          '24시간 이내에는 취소할 수 있습니다.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('탈퇴 요청',
                style: TextStyle(color: Colors.redAccent)),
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
          const SnackBar(
              content: Text(
                  '탈퇴 요청이 접수되었습니다. 24시간 이내 취소 가능합니다.')),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).message
          : '탈퇴 요청에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _cancelWithdraw(BuildContext context, WidgetRef ref) async {
    try {
      await apiClient.cancelWithdraw();
      await ref.read(userProvider.notifier).fetchMe();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('탈퇴 요청이 취소되었습니다.')),
        );
      }
    } on DioException catch (e) {
      if (!context.mounted) return;
      final msg = e.error is ApiException
          ? (e.error as ApiException).message
          : '탈퇴 취소에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.red),
      );
    }
  }
}
