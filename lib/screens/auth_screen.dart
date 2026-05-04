import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import 'main_navigation.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({Key? key}) : super(key: key);

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLoading = false;
  final _nicknameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    // 이미 로그인된 유저는 바로 메인으로 이동
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (FirebaseAuth.instance.currentUser != null) {
        _goToMain();
      }
    });
  }

  @override
  void dispose() {
    _nicknameCtrl.dispose();
    super.dispose();
  }

  void _goToMain() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigation()),
    );
  }

  // ── 로컬 테스트 전용 (kDebugMode 빌드에서만 노출) ─────────────────────────
  Future<void> _signInAnonymously() async {
    setState(() => _isLoading = true);
    try {
      await FirebaseAuth.instance.signInAnonymously();
      // 로컬 서버에 테스트 유저 등록 시도 (실패해도 진행)
      try {
        await apiClient.registerUser('테스터');
      } catch (_) {}
      _goToMain();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('익명 로그인 실패: $e')),
      );
      setState(() => _isLoading = false);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        // 유저가 로그인 팝업을 닫은 경우
        setState(() => _isLoading = false);
        return;
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential =
          await FirebaseAuth.instance.signInWithCredential(credential);
      final isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;

      if (isNewUser) {
        // 신규 유저: 닉네임 입력 다이얼로그 표시 후 회원가입 API 호출
        final nickname = await _showNicknameDialog();
        if (!mounted) return;

        if (nickname == null) {
          // 닉네임 입력 취소 시 로그아웃하고 복귀
          await FirebaseAuth.instance.signOut();
          setState(() => _isLoading = false);
          return;
        }

        await apiClient.registerUser(nickname.isEmpty ? '뉴비' : nickname);
      }

      _goToMain();
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '회원가입 중 서버 오류가 발생했습니다.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
      // 서버 등록 실패 시 Firebase 계정도 로그아웃 처리
      await FirebaseAuth.instance.signOut();
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('로그인 실패: $e')),
      );
      setState(() => _isLoading = false);
    }
  }

  Future<String?> _showNicknameDialog() {
    _nicknameCtrl.clear();
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text(
          '환영합니다! 🎉',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '사용할 닉네임을 입력해 주세요.',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nicknameCtrl,
              autofocus: true,
              maxLength: 12,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: '닉네임 (최대 12자)',
                hintStyle: const TextStyle(color: Colors.white38),
                counterStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: const Color(0xFF2A2A2A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent),
            onPressed: () =>
                Navigator.pop(ctx, _nicknameCtrl.text.trim()),
            child: const Text('시작하기',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Liv_ay',
                style: TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.bold,
                  color: Colors.purpleAccent,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'AI와 함께 만들어가는 비주얼 노벨',
                style: TextStyle(color: Colors.white54, fontSize: 14),
              ),
              const SizedBox(height: 72),
              if (_isLoading)
                const CircularProgressIndicator(color: Colors.purpleAccent)
              else
                Column(
                  children: [
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _signInWithGoogle,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.login, color: Colors.black, size: 20),
                          SizedBox(width: 10),
                          Text(
                            'Google 계정으로 시작',
                            style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── 디버그 빌드 전용 로컬 테스트 버튼 ──────────────────
                    if (kDebugMode) ...[
                      const SizedBox(height: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.orange),
                          minimumSize: const Size(double.infinity, 46),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _signInAnonymously,
                        child: const Text(
                          '🛠 로컬 테스트 (익명 로그인)',
                          style: TextStyle(color: Colors.orange, fontSize: 14),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '서버: ${ApiClient.baseUrl}',
                        style: const TextStyle(
                            color: Colors.orange,
                            fontSize: 10,
                            fontFamily: 'monospace'),
                      ),
                    ],
                    // ────────────────────────────────────────────────────────
                  ],
                ),
              const SizedBox(height: 24),
              const Text(
                '가입 시 서비스 이용약관 및 개인정보 처리방침에 동의하게 됩니다.',
                style: TextStyle(color: Colors.white30, fontSize: 11),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
