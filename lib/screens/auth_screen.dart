import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignIn, GoogleSignInException, GoogleSignInExceptionCode;
import 'package:google_sign_in/src/token_types.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';
import 'main_navigation.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  String? _loadingMethod;
  String? _verificationId;

  final _nicknameCtrl = TextEditingController();

  bool get _isAnyLoading => _loadingMethod != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (FirebaseAuth.instance.currentUser != null) _goToMain();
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

  // ───────────────────────────────────────────────────────────────────────────
  // 공통: 신규 유저 닉네임 입력 후 서버 등록
  // ───────────────────────────────────────────────────────────────────────────
  Future<bool> _handleNewUser({String? suggestedName}) async {
    final nickname = await _showNicknameDialog(suggested: suggestedName);
    if (!mounted) return false;
    if (nickname == null) {
      await FirebaseAuth.instance.signOut();
      return false;
    }
    try {
      await apiClient.registerUser(
          nickname.isEmpty ? (suggestedName ?? '뉴비') : nickname);
    } on DioException catch (e) {
      if (!mounted) return false;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '회원가입 중 서버 오류가 발생했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      await FirebaseAuth.instance.signOut();
      return false;
    }
    return true;
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Google 로그인
  // ───────────────────────────────────────────────────────────────────────────
  Future<void> _signInWithGoogle() async {
    setState(() => _loadingMethod = 'google');
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final credential = GoogleAuthProvider.credential(
        idToken: account.authentication.idToken,
        accessToken: account.authentication.accessToken,
      );
      final uc = await FirebaseAuth.instance.signInWithCredential(credential);
      if (uc.additionalUserInfo?.isNewUser == true) {
        final name = account.displayName?.split(' ').first;
        final ok = await _handleNewUser(suggestedName: name);
        if (!ok) {
          setState(() => _loadingMethod = null);
          return;
        }
      }
      _goToMain();
    } on GoogleSignInException catch (e) {
      if (mounted &&
          e.code != GoogleSignInExceptionCode.canceled &&
          e.code != GoogleSignInExceptionCode.interrupted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Google 오류: ${e.description ?? e.code.name}')));
      }
      if (mounted) setState(() => _loadingMethod = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('로그인 실패: $e')));
        setState(() => _loadingMethod = null);
      }
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // Apple 로그인 (iOS / macOS)
  // ───────────────────────────────────────────────────────────────────────────
  String _generateNonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final rng = Random.secure();
    return List.generate(length, (_) => chars[rng.nextInt(chars.length)])
        .join();
  }

  String _sha256(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  Future<void> _signInWithApple() async {
    setState(() => _loadingMethod = 'apple');
    try {
      final rawNonce = _generateNonce();
      final appleCredential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: _sha256(rawNonce),
      );
      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: appleCredential.identityToken,
        rawNonce: rawNonce,
      );
      final uc =
          await FirebaseAuth.instance.signInWithCredential(oauthCredential);
      if (uc.additionalUserInfo?.isNewUser == true) {
        final displayName = [
          appleCredential.givenName,
          appleCredential.familyName
        ].where((s) => s != null && s.isNotEmpty).join(' ');
        final ok = await _handleNewUser(
            suggestedName: displayName.isEmpty ? null : displayName);
        if (!ok) {
          setState(() => _loadingMethod = null);
          return;
        }
      }
      _goToMain();
    } on SignInWithAppleAuthorizationException catch (e) {
      if (mounted && e.code != AuthorizationErrorCode.canceled) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Apple 로그인 오류: ${e.message}')));
      }
      if (mounted) setState(() => _loadingMethod = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Apple 로그인 실패: $e')));
        setState(() => _loadingMethod = null);
      }
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 이메일 로그인 / 회원가입
  // ───────────────────────────────────────────────────────────────────────────
  Future<void> _showEmailAuthSheet() async {
    final emailCtrl = TextEditingController();
    final pwCtrl = TextEditingController();
    bool isRegister = false;
    String? sheetError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> submit() async {
            final email = emailCtrl.text.trim();
            final pw = pwCtrl.text;
            if (email.isEmpty || pw.isEmpty) return;
            if (ctx.mounted) setSheet(() => sheetError = null);
            setState(() => _loadingMethod = 'email');
            try {
              final UserCredential uc;
              if (isRegister) {
                uc = await FirebaseAuth.instance
                    .createUserWithEmailAndPassword(email: email, password: pw);
              } else {
                uc = await FirebaseAuth.instance
                    .signInWithEmailAndPassword(email: email, password: pw);
              }
              if (!mounted) return;
              // guard: user may have swiped the sheet away while Firebase processed
              if (ctx.mounted) Navigator.pop(ctx);
              if (uc.additionalUserInfo?.isNewUser == true) {
                final ok = await _handleNewUser();
                if (!ok) {
                  setState(() => _loadingMethod = null);
                  return;
                }
              }
              _goToMain();
            } on FirebaseAuthException catch (e) {
              // guard: sheet may have been swiped away before the error arrived
              if (ctx.mounted) setSheet(() => sheetError = _emailError(e.code));
              if (mounted) setState(() => _loadingMethod = null);
            } catch (_) {
              if (ctx.mounted) setSheet(() => sheetError = '오류가 발생했습니다.');
              if (mounted) setState(() => _loadingMethod = null);
            }
          }

          return Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
                left: 24,
                right: 24,
                top: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isRegister ? '이메일 회원가입' : '이메일 로그인',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                _sheetField('이메일',
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress),
                const SizedBox(height: 12),
                _sheetField('비밀번호',
                    controller: pwCtrl, obscure: true),
                if (sheetError != null) ...[
                  const SizedBox(height: 8),
                  Text(sheetError!,
                      style: const TextStyle(
                          color: Colors.redAccent, fontSize: 13)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purpleAccent),
                    onPressed:
                        _loadingMethod == 'email' ? null : submit,
                    child: _loadingMethod == 'email'
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text(isRegister ? '가입하기' : '로그인',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      setSheet(() => isRegister = !isRegister),
                  child: Text(
                    isRegister
                        ? '이미 계정이 있어요 → 로그인'
                        : '계정이 없어요 → 회원가입',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
    emailCtrl.dispose();
    pwCtrl.dispose();
  }

  String _emailError(String code) {
    switch (code) {
      case 'user-not-found':
        return '등록된 계정이 없습니다.';
      case 'wrong-password':
      case 'invalid-credential':
        return '이메일 또는 비밀번호가 올바르지 않습니다.';
      case 'email-already-in-use':
        return '이미 사용 중인 이메일입니다.';
      case 'invalid-email':
        return '올바른 이메일 형식이 아닙니다.';
      case 'weak-password':
        return '비밀번호는 6자 이상이어야 합니다.';
      case 'too-many-requests':
        return '잠시 후 다시 시도해 주세요.';
      default:
        return '오류가 발생했습니다. ($code)';
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 전화번호 로그인
  // ───────────────────────────────────────────────────────────────────────────
  Future<void> _showPhoneAuthSheet() async {
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    bool otpSent = false;
    String? sheetError;
    bool sheetLoading = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> sendOtp() async {
            final phone = phoneCtrl.text.trim();
            if (phone.isEmpty) return;
            setSheet(() {
              sheetError = null;
              sheetLoading = true;
            });
            try {
              await FirebaseAuth.instance.verifyPhoneNumber(
                phoneNumber: phone,
                verificationCompleted: (PhoneAuthCredential cred) async {
                  if (ctx.mounted) Navigator.pop(ctx);
                  setState(() => _loadingMethod = 'phone');
                  try {
                    final uc =
                        await FirebaseAuth.instance.signInWithCredential(cred);
                    if (uc.additionalUserInfo?.isNewUser == true) {
                      final ok = await _handleNewUser();
                      if (!ok) {
                        setState(() => _loadingMethod = null);
                        return;
                      }
                      try {
                        await apiClient.verifyPhone(phone);
                      } catch (_) {}
                    }
                    _goToMain();
                  } catch (_) {
                    setState(() => _loadingMethod = null);
                  }
                },
                verificationFailed: (FirebaseAuthException e) {
                  if (ctx.mounted) setSheet(() {
                    sheetError = '인증 실패: ${e.message}';
                    sheetLoading = false;
                  });
                },
                codeSent: (String verificationId, int? resendToken) {
                  _verificationId = verificationId;
                  if (ctx.mounted) setSheet(() {
                    otpSent = true;
                    sheetLoading = false;
                  });
                },
                codeAutoRetrievalTimeout: (String verificationId) {
                  _verificationId = verificationId;
                },
              );
            } catch (_) {
              if (ctx.mounted) setSheet(() {
                sheetError = '인증 요청에 실패했습니다.';
                sheetLoading = false;
              });
            }
          }

          Future<void> confirmOtp() async {
            final otp = otpCtrl.text.trim();
            if (otp.isEmpty || _verificationId == null) return;
            setSheet(() {
              sheetError = null;
              sheetLoading = true;
            });
            try {
              final cred = PhoneAuthProvider.credential(
                  verificationId: _verificationId!, smsCode: otp);
              final uc =
                  await FirebaseAuth.instance.signInWithCredential(cred);
              if (!mounted) return;
              if (ctx.mounted) Navigator.pop(ctx);
              if (uc.additionalUserInfo?.isNewUser == true) {
                setState(() => _loadingMethod = 'phone');
                final ok = await _handleNewUser();
                if (!ok) {
                  setState(() => _loadingMethod = null);
                  return;
                }
                try {
                  await apiClient.verifyPhone(phoneCtrl.text.trim());
                } catch (_) {}
              }
              _goToMain();
            } on FirebaseAuthException catch (e) {
              if (ctx.mounted) setSheet(() {
                sheetError = e.code == 'invalid-verification-code'
                    ? '인증 코드가 올바르지 않습니다.'
                    : '오류: ${e.message}';
                sheetLoading = false;
              });
            } catch (_) {
              if (ctx.mounted) setSheet(() {
                sheetError = '오류가 발생했습니다.';
                sheetLoading = false;
              });
            }
          }

          return Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
                left: 24,
                right: 24,
                top: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('전화번호 로그인',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                if (!otpSent) ...[
                  _sheetField('+821012345678 (E.164 형식)',
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone),
                  const SizedBox(height: 4),
                  const Text(
                    '국가코드 포함 입력 예: +821012345678',
                    style: TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ] else ...[
                  Text('${phoneCtrl.text}으로 인증 코드를 발송했습니다.',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 12),
                  _sheetField('6자리 인증 코드',
                      controller: otpCtrl,
                      keyboardType: TextInputType.number),
                ],
                if (sheetError != null) ...[
                  const SizedBox(height: 8),
                  Text(sheetError!,
                      style: const TextStyle(
                          color: Colors.redAccent, fontSize: 13)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purpleAccent),
                    onPressed:
                        sheetLoading ? null : (otpSent ? confirmOtp : sendOtp),
                    child: sheetLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text(otpSent ? '인증하기' : '인증 코드 받기',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                  ),
                ),
                if (otpSent)
                  TextButton(
                    onPressed: sheetLoading
                        ? null
                        : () => setSheet(() {
                              otpSent = false;
                              otpCtrl.clear();
                            }),
                    child: const Text('번호 다시 입력',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 13)),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
    phoneCtrl.dispose();
    otpCtrl.dispose();
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 익명 로그인 (개발용, kDebugMode only)
  // ───────────────────────────────────────────────────────────────────────────
  Future<void> _signInAnonymously() async {
    setState(() => _loadingMethod = 'anonymous');
    try {
      await FirebaseAuth.instance.signInAnonymously();
      // authStateChanges fires immediately above and calls fetchMe(), but the
      // Firestore profile does not exist yet so GET /auth/me returns 404 and
      // UserState stays empty. Create the profile first, then explicitly
      // refresh state so MainNavigation receives a populated UserState.
      try {
        await apiClient.registerUser('테스터');
        await ref.read(userProvider.notifier).fetchMe();
      } catch (_) {}
      _goToMain();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('익명 로그인 실패: $e')));
      setState(() => _loadingMethod = null);
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 닉네임 다이얼로그
  // ───────────────────────────────────────────────────────────────────────────
  Future<String?> _showNicknameDialog({String? suggested}) {
    _nicknameCtrl.text = suggested ?? '';
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('환영합니다! 🎉',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('사용할 닉네임을 입력해 주세요.',
                style: TextStyle(color: Colors.white70, fontSize: 14)),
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
                    borderSide: BorderSide.none),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child:
                const Text('취소', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent),
            onPressed: () =>
                Navigator.pop(ctx, _nicknameCtrl.text.trim()),
            child: const Text('시작하기',
                style: TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 공통 bottom sheet 텍스트 필드
  // ───────────────────────────────────────────────────────────────────────────
  Widget _sheetField(
    String label, {
    required TextEditingController controller,
    TextInputType? keyboardType,
    bool obscure = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54),
        filled: true,
        fillColor: const Color(0xFF2A2A2A),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // UI
  // ───────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final showApple = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding:
                const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Liv_ay',
                  style: TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.bold,
                      color: Colors.purpleAccent,
                      letterSpacing: 2),
                ),
                const SizedBox(height: 8),
                const Text(
                  'AI와 함께 만들어가는 비주얼 노벨',
                  style: TextStyle(color: Colors.white54, fontSize: 14),
                ),
                const SizedBox(height: 56),

                _buildBtn(
                  method: 'google',
                  label: 'Google로 계속하기',
                  icon: Icons.g_mobiledata_rounded,
                  iconColor: Colors.redAccent,
                  bg: Colors.white,
                  fg: Colors.black,
                  onTap: _signInWithGoogle,
                ),
                if (showApple) ...[
                  const SizedBox(height: 12),
                  _buildBtn(
                    method: 'apple',
                    label: 'Apple로 계속하기',
                    icon: Icons.apple,
                    iconColor: Colors.white,
                    bg: Colors.black,
                    fg: Colors.white,
                    border: Border.all(color: Colors.white24),
                    onTap: _signInWithApple,
                  ),
                ],

                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: Colors.white24)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text('또는',
                            style: TextStyle(color: Colors.white38)),
                      ),
                      Expanded(child: Divider(color: Colors.white24)),
                    ],
                  ),
                ),

                _buildBtn(
                  method: 'email',
                  label: '이메일로 로그인',
                  icon: Icons.email_outlined,
                  iconColor: Colors.purpleAccent,
                  bg: const Color(0xFF1E1E2C),
                  fg: Colors.white,
                  border: Border.all(color: Colors.white12),
                  onTap: _showEmailAuthSheet,
                ),
                const SizedBox(height: 12),

                _buildBtn(
                  method: 'phone',
                  label: '전화번호로 로그인',
                  icon: Icons.phone_android,
                  iconColor: Colors.greenAccent,
                  bg: const Color(0xFF1E1E2C),
                  fg: Colors.white,
                  border: Border.all(color: Colors.white12),
                  onTap: _showPhoneAuthSheet,
                ),

                if (kDebugMode) ...[
                  const SizedBox(height: 24),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.orange),
                      minimumSize: const Size(double.infinity, 46),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isAnyLoading ? null : _signInAnonymously,
                    child: _loadingMethod == 'anonymous'
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                color: Colors.orange, strokeWidth: 2))
                        : const Text('🛠 로컈 테스트 (익명 로그인)',
                            style: TextStyle(
                                color: Colors.orange, fontSize: 14)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '서버: ${ApiClient.baseUrl}',
                    style: const TextStyle(
                        color: Colors.orange,
                        fontSize: 10,
                        fontFamily: 'monospace'),
                  ),
                ],

                const SizedBox(height: 28),
                const Text(
                  '가입 시 서비스 이용약관 및 개인정보 처리방침에 동의하게 됩니다.',
                  style: TextStyle(color: Colors.white30, fontSize: 11),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBtn({
    required String method,
    required String label,
    required IconData icon,
    required Color iconColor,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
    BoxBorder? border,
  }) {
    final loading = _loadingMethod == method;
    return GestureDetector(
      onTap: _isAnyLoading ? null : onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: (_isAnyLoading && !loading) ? 0.45 : 1.0,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: border),
          child: loading
              ? Center(
                  child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          color: fg, strokeWidth: 2)))
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: iconColor, size: 22),
                    const SizedBox(width: 10),
                    Text(label,
                        style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.bold,
                            fontSize: 15)),
                  ],
                ),
        ),
      ),
    );
  }
}

extension on GoogleSignInAuthentication {
  String? get accessToken => null;
}
