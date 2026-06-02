import 'dart:convert';
import 'dart:math';
import 'dart:ui' show PlatformDispatcher;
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
  AuthCredential? _pendingCredential;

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
    if (_pendingCredential != null) {
      _linkPendingAndGoMain();
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainNavigation()),
      );
    }
  }

  Future<void> _linkPendingAndGoMain() async {
    final cred = _pendingCredential;
    _pendingCredential = null;
    if (cred != null) {
      try {
        await FirebaseAuth.instance.currentUser?.linkWithCredential(cred);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('소셜 계정이 연결되었습니다.')),
          );
        }
      } on FirebaseAuthException catch (_) {}
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigation()),
    );
  }

  // 소셜 계정이 기존 이메일/전화번호와 중복인 경우 기존 방식 로그인 후 연결
  Future<void> _handleDuplicateAccount({
    required AuthCredential pendingCredential,
    String? email,
  }) async {
    setState(() {
      _pendingCredential = pendingCredential;
      _loadingMethod = null;
    });
    if (!mounted) return;

    final emailStr = email != null ? '\n($email)' : '';
    final goLink = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('이미 가입된 계정',
            style: TextStyle(color: Colors.white)),
        content: Text(
          '이 소셜 계정$emailStr은 이미 다른 방식으로 가입되어 있습니다.\n\n'
          '기존 방식으로 로그인하면 소셜 계정이 자동으로 연결됩니다.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('이메일로 로그인',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (goLink != true || !mounted) {
      setState(() => _pendingCredential = null);
      return;
    }
    await _showEmailAuthSheet();
    if (mounted) setState(() => _pendingCredential = null);
  }

  // 최초 가입 시 전화번호·성인 인증 온보딩 시트
  Future<void> _showOnboardingSheet() async {
    final hasPhone = FirebaseAuth.instance.currentUser?.providerData
            .any((p) => p.providerId == 'phone') ??
        false;

    String? _obVerifyId;
    bool _obPhoneDone = hasPhone;
    bool _obAdultDone = false;
    bool _obLoading = false;
    String? _obError;
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> sendOtp() async {
            final phone = phoneCtrl.text.trim();
            if (phone.isEmpty) return;
            if (ctx.mounted)
              setSheet(() {
                _obLoading = true;
                _obError = null;
              });
            try {
              await FirebaseAuth.instance.verifyPhoneNumber(
                phoneNumber: phone,
                verificationCompleted: (PhoneAuthCredential cred) async {
                  try {
                    await FirebaseAuth.instance.currentUser
                        ?.linkWithCredential(cred);
                    // 토큰 강제 갱신: phone_number claim 포함
                    await FirebaseAuth.instance.currentUser?.getIdToken(true);
                    try {
                      final res = await apiClient.verifyPhone();
                      if (res['reward_granted'] == true && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(
                              '50코인이 지급되었습니다! 잔액: ${res['coin_balance']}'),
                        ));
                      }
                    } on DioException catch (e) {
                      final code = e.response?.statusCode;
                      if (mounted) {
                        final msg = code == 409
                            ? '인증할 수 없는 번호입니다. 다른 번호를 사용해 주세요.'
                            : '전화번호 인증을 다시 시도해 주세요.';
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(msg)));
                      }
                    } catch (_) {}
                    if (ctx.mounted)
                      setSheet(() {
                        _obPhoneDone = true;
                        _obLoading = false;
                      });
                  } catch (_) {
                    if (ctx.mounted) setSheet(() => _obLoading = false);
                  }
                },
                verificationFailed: (FirebaseAuthException e) {
                  if (ctx.mounted)
                    setSheet(() {
                      _obError = '인증 실패: ${e.message}';
                      _obLoading = false;
                    });
                },
                codeSent: (String verificationId, int? resendToken) {
                  _obVerifyId = verificationId;
                  if (ctx.mounted) setSheet(() => _obLoading = false);
                },
                codeAutoRetrievalTimeout: (String verificationId) {
                  _obVerifyId = verificationId;
                },
              );
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  _obError = '인증 요청에 실패했습니다.';
                  _obLoading = false;
                });
            }
          }

          Future<void> confirmOtp() async {
            final otp = otpCtrl.text.trim();
            if (otp.isEmpty || _obVerifyId == null) return;
            if (ctx.mounted)
              setSheet(() {
                _obLoading = true;
                _obError = null;
              });
            try {
              final cred = PhoneAuthProvider.credential(
                  verificationId: _obVerifyId!, smsCode: otp);
              await FirebaseAuth.instance.currentUser
                  ?.linkWithCredential(cred);
              // 토큰 강제 갱신: phone_number claim 포함
              await FirebaseAuth.instance.currentUser?.getIdToken(true);
              try {
                final res = await apiClient.verifyPhone();
                if (res['reward_granted'] == true && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                        '50코인이 지급되었습니다! 잔액: ${res['coin_balance']}'),
                  ));
                }
              } on DioException catch (e) {
                final code = e.response?.statusCode;
                if (ctx.mounted) {
                  setSheet(() {
                    _obError = code == 409
                        ? '인증할 수 없는 번호입니다. 다른 번호를 사용해 주세요.'
                        : '전화번호 인증을 다시 시도해 주세요.';
                    _obLoading = false;
                  });
                }
                return;
              } catch (_) {}
              if (ctx.mounted)
                setSheet(() {
                  _obPhoneDone = true;
                  _obLoading = false;
                });
            } on FirebaseAuthException catch (e) {
              if (ctx.mounted)
                setSheet(() {
                  _obError = e.code == 'invalid-verification-code'
                      ? '인증 코드가 올바르지 않습니다.'
                      : e.code == 'credential-already-in-use'
                          ? '이미 다른 계정에 연동된 번호입니다.'
                          : '오류: ${e.message}';
                  _obLoading = false;
                });
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  _obError = '오류가 발생했습니다.';
                  _obLoading = false;
                });
            }
          }

          Future<void> verifyAdult() async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (dialogCtx) => AlertDialog(
                backgroundColor: const Color(0xFF1E1E1E),
                title: const Text('성인 인증',
                    style: TextStyle(color: Colors.white)),
                content: const Text(
                  '만 19세 이상이며 성인 콘텐츠 이용에 동의합니까?',
                  style: TextStyle(color: Colors.white70),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogCtx, false),
                    child: const Text('아니오',
                        style: TextStyle(color: Colors.grey)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(dialogCtx, true),
                    child: const Text('동의',
                        style: TextStyle(color: Colors.purpleAccent)),
                  ),
                ],
              ),
            );
            if (ok == true && ctx.mounted) {
              setSheet(() => _obLoading = true);
              try {
                await apiClient.adultVerify();
                if (ctx.mounted)
                  setSheet(() {
                    _obAdultDone = true;
                    _obLoading = false;
                  });
              } catch (_) {
                if (ctx.mounted) setSheet(() => _obLoading = false);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('성인 인증에 실패했습니다. 다시 시도해 주세요.')));
                }
              }
            }
          }

          final otpSent = _obVerifyId != null && !_obPhoneDone;

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
              left: 24,
              right: 24,
              top: 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      '인증 설정',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('나중에 하기',
                          style: TextStyle(color: Colors.white54)),
                    ),
                  ],
                ),
                const Text(
                  '마이페이지에서 언제든지 완료할 수 있습니다.',
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
                const SizedBox(height: 20),
                // ── 전화번호 인증 ────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A3E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: _obPhoneDone
                            ? Colors.greenAccent
                            : Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.phone_android,
                              color: _obPhoneDone
                                  ? Colors.greenAccent
                                  : Colors.white70,
                              size: 20),
                          const SizedBox(width: 8),
                          const Text('전화번호 인증',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                          const Spacer(),
                          if (_obPhoneDone)
                            const Icon(Icons.check_circle,
                                color: Colors.greenAccent, size: 20),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text('상점 결제에 필요합니다',
                          style: TextStyle(
                              color: Colors.white38, fontSize: 12)),
                      if (!_obPhoneDone) ...[
                        const SizedBox(height: 12),
                        _sheetField(
                          '+821012345678 (E.164 형식)',
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                        ),
                        if (otpSent) ...[
                          const SizedBox(height: 8),
                          _sheetField(
                            '6자리 인증 코드',
                            controller: otpCtrl,
                            keyboardType: TextInputType.number,
                          ),
                        ],
                        if (_obError != null) ...[
                          const SizedBox(height: 6),
                          Text(_obError!,
                              style: const TextStyle(
                                  color: Colors.redAccent, fontSize: 12)),
                        ],
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.purpleAccent),
                            onPressed: _obLoading
                                ? null
                                : (otpSent ? confirmOtp : sendOtp),
                            child: _obLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        color: Colors.white, strokeWidth: 2))
                                : Text(
                                    otpSent ? '인증하기' : '인증 코드 받기',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold),
                                  ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // ── 성인 인증 ────────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A3E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: _obAdultDone
                            ? Colors.greenAccent
                            : Colors.white12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_user,
                          color: _obAdultDone
                              ? Colors.greenAccent
                              : Colors.white70,
                          size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('성인 인증',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)),
                            Text('성인 콘텐츠 접근에 필요합니다',
                                style: TextStyle(
                                    color: Colors.white38, fontSize: 12)),
                          ],
                        ),
                      ),
                      if (_obAdultDone)
                        const Icon(Icons.check_circle,
                            color: Colors.greenAccent, size: 20)
                      else
                        TextButton(
                          onPressed: _obLoading ? null : verifyAdult,
                          child: const Text('인증하기',
                              style:
                                  TextStyle(color: Colors.purpleAccent)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purpleAccent),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('완료',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 12),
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
      final locale = PlatformDispatcher.instance.locale;
      await apiClient.registerUser(
        nickname.isEmpty ? (suggestedName ?? '뉴비') : nickname,
        deviceLocale: locale.languageCode,
      );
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
      final UserCredential uc;
      try {
        uc = await FirebaseAuth.instance.signInWithCredential(credential);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'account-exists-with-different-credential' &&
            e.credential != null) {
          await _handleDuplicateAccount(
              pendingCredential: e.credential!, email: e.email);
          return;
        }
        rethrow;
      }
      if (uc.additionalUserInfo?.isNewUser == true) {
        final name = account.displayName?.split(' ').first;
        final ok = await _handleNewUser(suggestedName: name);
        if (!ok) {
          setState(() => _loadingMethod = null);
          return;
        }
        await _showOnboardingSheet();
      } else {
        // 재로그인: /register는 멱등이므로 안전하게 호출
        try {
          final locale = PlatformDispatcher.instance.locale;
          await apiClient.registerUser(
            uc.user?.displayName ?? '유저',
            deviceLocale: locale.languageCode,
          );
        } catch (_) {}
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
      final UserCredential uc;
      try {
        uc = await FirebaseAuth.instance.signInWithCredential(oauthCredential);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'account-exists-with-different-credential' &&
            e.credential != null) {
          await _handleDuplicateAccount(
              pendingCredential: e.credential!, email: e.email);
          return;
        }
        rethrow;
      }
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
        await _showOnboardingSheet();
      } else {
        // 재로그인: /register는 멱등이므로 안전하게 호출
        // Apple은 최초 로그인 후 재로그인 시 displayName이 null일 수 있음
        try {
          final locale = PlatformDispatcher.instance.locale;
          await apiClient.registerUser(
            uc.user?.displayName ?? '유저',
            deviceLocale: locale.languageCode,
          );
        } catch (_) {}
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
                await _showOnboardingSheet();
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
                        final res = await apiClient.verifyPhone();
                        if (res['reward_granted'] == true && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(
                                '50코인이 지급되었습니다! 잔액: ${res['coin_balance']}'),
                          ));
                        }
                      } catch (_) {}
                      await _showOnboardingSheet();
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
                  final res = await apiClient.verifyPhone();
                  if (res['reward_granted'] == true && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(
                          '50코인이 지급되었습니다! 잔액: ${res['coin_balance']}'),
                    ));
                  }
                } catch (_) {}
                await _showOnboardingSheet();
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
                        : const Text('🛠 로컬 테스트 (익명 로그인)',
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
