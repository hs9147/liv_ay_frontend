import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignIn, GoogleSignInException, GoogleSignInExceptionCode;
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../core/phone_utils.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import 'main_navigation.dart';
import 'terms_screen.dart';

class AuthScreen extends ConsumerStatefulWidget {
  // true면 게스트 브라우징 중 로그인이 필요한 시점에 띄운 화면으로 취급해,
  // 닫기 버튼을 보여주고 로그인 성공 시 이전 화면으로 pop한다(홈으로 이동하지 않음).
  final bool canDismiss;
  const AuthScreen({super.key, this.canDismiss = false});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  static const _kAutoLoginPrefKey = 'auto_login_enabled';

  String? _loadingMethod;
  String? _verificationId;
  AuthCredential? _pendingCredential;
  StreamSubscription<User?>? _authSub;
  bool _autoLogin = true;

  final _nicknameCtrl = TextEditingController();

  bool get _isAnyLoading => _loadingMethod != null;

  @override
  void initState() {
    super.initState();
    // 1. GoogleSignIn 초기화 (서버/웹 클라이언트 ID 등록)
    // 웹은 구글 로그인 버튼이 없고, 웹 플러그인은 serverClientId가 아니라 clientId를 요구해
    // 초기화하면 시작하자마자 예외가 난다. 그래서 모바일에서만 초기화한다.
    if (!kIsWeb) {
      GoogleSignIn.instance.initialize(
        serverClientId: '131608923919-nfdlbepodrudilem48ohtkmk8psiumrf.apps.googleusercontent.com', // Firebase / GCP 웹 클라이언트 ID
      );
    }
    _initAutoLogin();
  }

  // 자동 로그인이 꺼져 있으면 이전에 로그인된 세션이 있어도 로그인 화면에 머문다.
  Future<void> _initAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final autoLogin = prefs.getBool(_kAutoLoginPrefKey) ?? true;
    if (!autoLogin && FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance.signOut();
    }
    if (!mounted) return;
    setState(() => _autoLogin = autoLogin);
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null && mounted && _loadingMethod == null) _goToMain();
    });
  }

  Future<void> _setAutoLogin(bool value) async {
    setState(() => _autoLogin = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoLoginPrefKey, value);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _nicknameCtrl.dispose();
    super.dispose();
  }

  void _goToMain() {
    if (!mounted) return;
    if (_pendingCredential != null) {
      _linkPendingAndGoMain();
    } else if (widget.canDismiss) {
      Navigator.of(context).pop(true);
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
            SnackBar(content: Text(AppLocalizations.of(context).authSocialLinked)),
          );
        }
      } on FirebaseAuthException catch (_) {}
    }
    if (!mounted) return;
    if (widget.canDismiss) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainNavigation()),
      );
    }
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
        backgroundColor: ctx.colors.dialogBg,
        title: Text(AppLocalizations.of(context).authDuplicateAccountTitle,
            style: TextStyle(color: ctx.colors.textPrimary)),
        content: Text(
          AppLocalizations.of(context).authDuplicateAccountContent(emailStr),
          style: TextStyle(color: ctx.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(context).cancel, style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: ctx.colors.accent, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context).authDuplicateLinkButton),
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
    final l10n = AppLocalizations.of(context);
    final hasPhone = FirebaseAuth.instance.currentUser?.providerData
            .any((p) => p.providerId == 'phone') ??
        false;

    String? _obVerifyId;
    bool _obPhoneDone = hasPhone;
    bool _obAdultDone = false;
    String? _obAdultMethod;
    // 인증 세션 id. 확정 호출에 그대로 넘겨 서버가 세션 소유자를 대조한다.
    String? _obAdultVerifyId;
    bool _obLoading = false;
    final locale = PlatformDispatcher.instance.locale;
    String _obDialCode = defaultDialCode(locale.languageCode);
    String? _obError;
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: context.colors.dialogBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> sendOtp() async {
            final rawDigits =
                phoneCtrl.text.replaceAll(RegExp(r'[^\d]'), '');
            if (rawDigits.isEmpty) return;
            final phone = toE164(_obDialCode, rawDigits);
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
                              l10n.linkedPhoneRewardGranted(res['gem_balance'].toString())),
                        ));
                      }
                    } on DioException catch (e) {
                      final code = e.response?.statusCode;
                      if (mounted) {
                        final msg = code == 409
                            ? l10n.linkedPhoneVerifyErrorDuplicate
                            : l10n.linkedPhoneVerifyErrorGeneric;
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
                      _obError = l10n.authVerificationFailed(e.message ?? '');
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
                  _obError = l10n.authVerificationRequestFailed;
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
                        l10n.linkedPhoneRewardGranted(res['gem_balance'].toString())),
                  ));
                }
              } on DioException catch (e) {
                final code = e.response?.statusCode;
                if (ctx.mounted) {
                  setSheet(() {
                    _obError = code == 409
                        ? l10n.linkedPhoneVerifyErrorDuplicate
                        : l10n.linkedPhoneVerifyErrorGeneric;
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
                      ? l10n.authInvalidVerificationCode
                      : e.code == 'credential-already-in-use'
                          ? l10n.authCredentialAlreadyLinked
                          : l10n.authErrorWithMessage(e.message ?? '');
                  _obLoading = false;
                });
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  _obError = l10n.authGenericError;
                  _obLoading = false;
                });
            }
          }

          Future<void> verifyAdult() async {
            final method = await showDialog<String>(
              context: context,
              builder: (dialogCtx) => AlertDialog(
                backgroundColor: dialogCtx.colors.dialogBg,
                title: Text(
                    AppLocalizations.of(context).authAdultVerifyMethodTitle,
                    style: TextStyle(color: dialogCtx.colors.textPrimary)),
                content: Text(
                  AppLocalizations.of(context).authAdultVerifyContent,
                  style: TextStyle(color: dialogCtx.colors.textSecondary),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogCtx, null),
                    child: Text(AppLocalizations.of(context).authAdultVerifyNo,
                        style: TextStyle(color: Colors.grey)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(dialogCtx, 'pass'),
                    child: Text(
                        AppLocalizations.of(context).authAdultVerifyPassButton,
                        style: TextStyle(color: dialogCtx.colors.accent)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(dialogCtx, 'card'),
                    child: Text(
                        AppLocalizations.of(context).authAdultVerifyCardButton,
                        style: TextStyle(color: dialogCtx.colors.accent)),
                  ),
                ],
              ),
            );
            if (method == null || !ctx.mounted) return;
            setSheet(() => _obLoading = true);
            try {
              final res = await apiClient.startAdultVerify(method);
              final verifyId = res['verification_id'] as String?;
              final url = res['verification_url'] as String?;
              if (url != null) {
                final uri = Uri.tryParse(url);
                if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
                  await launchUrl(uri,
                      mode: LaunchMode.externalApplication);
                }
              }
              if (ctx.mounted)
                setSheet(() {
                  _obAdultMethod = method;
                  _obAdultVerifyId = verifyId;
                  _obLoading = false;
                });
            } catch (_) {
              if (ctx.mounted) setSheet(() => _obLoading = false);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                        AppLocalizations.of(context).authAdultVerifyFailed)));
              }
            }
          }

          Future<void> confirmAdultVerify() async {
            final verifyId = _obAdultVerifyId;
            final method = _obAdultMethod;
            if (verifyId == null || method == null) {
              // 인증 세션이 없으면 확정할 것도 없다. 예전에는 세션 없이도
              // 호출만 하면 통과됐다.
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(
                      AppLocalizations.of(context).authAdultVerifyFailed)));
              return;
            }
            setSheet(() => _obLoading = true);
            try {
              await apiClient.adultVerify(
                  verificationId: verifyId, method: method);
              if (ctx.mounted)
                setSheet(() {
                  _obAdultDone = true;
                  _obLoading = false;
                });
            } catch (_) {
              if (ctx.mounted) setSheet(() => _obLoading = false);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                        AppLocalizations.of(context).authAdultVerifyFailed)));
              }
            }
          }

          final otpSent = _obVerifyId != null && !_obPhoneDone;

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom +
                  MediaQuery.of(ctx).padding.bottom,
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
                    Text(
                      AppLocalizations.of(context).authOnboardingTitle,
                      style: TextStyle(
                          color: ctx.colors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(AppLocalizations.of(context).authOnboardingLater,
                          style: TextStyle(color: ctx.colors.textTertiary)),
                    ),
                  ],
                ),
                Text(
                  AppLocalizations.of(context).authOnboardingSubtitle,
                  style: TextStyle(color: ctx.colors.textDisabled, fontSize: 12),
                ),
                const SizedBox(height: 20),
                // ── 전화번호 인증 ────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: ctx.colors.cardBgElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: _obPhoneDone
                            ? ctx.colors.success
                            : ctx.colors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.phone_android,
                              color: _obPhoneDone
                                  ? ctx.colors.success
                                  : ctx.colors.textSecondary,
                              size: 20),
                          const SizedBox(width: 8),
                          Text(AppLocalizations.of(context).authOnboardingPhoneTitle,
                              style: TextStyle(
                                  color: ctx.colors.textPrimary,
                                  fontWeight: FontWeight.bold)),
                          const Spacer(),
                          if (_obPhoneDone)
                            Icon(Icons.check_circle,
                                color: ctx.colors.success, size: 20),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(AppLocalizations.of(context).authOnboardingPhoneSubtitle,
                          style: TextStyle(
                              color: ctx.colors.textDisabled, fontSize: 12)),
                      if (!_obPhoneDone) ...[
                        const SizedBox(height: 12),
                        _buildPhoneInput(
                          controller: phoneCtrl,
                          selectedDialCode: _obDialCode,
                          onDialCodeChanged: (v) {
                            phoneCtrl.clear();
                            setSheet(() => _obDialCode = v);
                          },
                        ),
                        if (otpSent) ...[
                          const SizedBox(height: 8),
                          _sheetField(
                            AppLocalizations.of(context).authOtpLabel,
                            controller: otpCtrl,
                            keyboardType: TextInputType.number,
                          ),
                        ],
                        if (_obError != null) ...[
                          const SizedBox(height: 6),
                          Text(_obError!,
                              style: TextStyle(
                                  color: ctx.colors.error, fontSize: 12)),
                        ],
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                                backgroundColor: ctx.colors.accent, foregroundColor: Colors.white),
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
                                    otpSent ? l10n.authVerifyButton : l10n.authSendCodeButton,
                                    style: const TextStyle(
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
                    color: ctx.colors.cardBgElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: _obAdultDone
                            ? ctx.colors.success
                            : ctx.colors.divider),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.verified_user,
                          color: _obAdultDone
                              ? ctx.colors.success
                              : ctx.colors.textSecondary,
                          size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(AppLocalizations.of(context).authOnboardingAdultTitle,
                                style: TextStyle(
                                    color: ctx.colors.textPrimary,
                                    fontWeight: FontWeight.bold)),
                            Text(
                                _obAdultMethod != null && !_obAdultDone
                                    ? AppLocalizations.of(context)
                                        .authAdultVerifyPendingSubtitle
                                    : AppLocalizations.of(context)
                                        .authOnboardingAdultSubtitle,
                                style: TextStyle(
                                    color: ctx.colors.textDisabled, fontSize: 12)),
                          ],
                        ),
                      ),
                      if (_obAdultDone)
                        Icon(Icons.check_circle,
                            color: ctx.colors.success, size: 20)
                      else if (_obAdultMethod != null)
                        TextButton(
                          onPressed: _obLoading ? null : confirmAdultVerify,
                          child: Text(
                              AppLocalizations.of(context)
                                  .authAdultVerifyConfirmButton,
                              style:
                                  TextStyle(color: ctx.colors.accent)),
                        )
                      else
                        TextButton(
                          onPressed: _obLoading ? null : verifyAdult,
                          child: Text(AppLocalizations.of(context).authOtpConfirmButton,
                              style:
                                  TextStyle(color: ctx.colors.accent)),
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
                        backgroundColor: ctx.colors.accent, foregroundColor: Colors.white),
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(AppLocalizations.of(context).complete,
                        style: const TextStyle(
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
    final signup = await _showSignupDialog(suggested: suggestedName);
    if (!mounted) return false;
    if (signup == null) {
      await FirebaseAuth.instance.signOut();
      return false;
    }
    final l10n = AppLocalizations.of(context);
    try {
      final locale = PlatformDispatcher.instance.locale;
      await apiClient.registerUser(
        signup.nickname.isEmpty
            ? (suggestedName ?? l10n.authDefaultNickname)
            : signup.nickname,
        deviceLocale: locale.languageCode,
        birthDate: _formatDate(signup.birthDate),
      );
      if (signup.notificationAgreed) {
        try {
          await apiClient.patchNotifications(true);
        } catch (_) {}
      }
    } on DioException catch (e) {
      if (!mounted) return false;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.authSignupServerError;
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
        await _showLinkEmailPasswordSheet();
        await _showOnboardingSheet();
      } else {
        // 재로그인: /register는 멱등이므로 안전하게 호출
        try {
          final locale = PlatformDispatcher.instance.locale;
          await apiClient.registerUser(
            uc.user?.displayName ?? AppLocalizations.of(context).authDefaultUserName,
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
            content: Text(AppLocalizations.of(context)
                .authGoogleError(e.description ?? e.code.name))));
      }
      if (mounted) setState(() => _loadingMethod = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context).authSignInFailed('$e'))));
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
        await _showLinkEmailPasswordSheet();
        await _showOnboardingSheet();
      } else {
        // 재로그인: /register는 멱등이므로 안전하게 호출
        // Apple은 최초 로그인 후 재로그인 시 displayName이 null일 수 있음
        try {
          final locale = PlatformDispatcher.instance.locale;
          await apiClient.registerUser(
            uc.user?.displayName ?? AppLocalizations.of(context).authDefaultUserName,
            deviceLocale: locale.languageCode,
          );
        } catch (_) {}
      }
      _goToMain();
    } on SignInWithAppleAuthorizationException catch (e) {
      if (mounted && e.code != AuthorizationErrorCode.canceled) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                AppLocalizations.of(context).authAppleError('${e.message}'))));
      }
      if (mounted) setState(() => _loadingMethod = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(AppLocalizations.of(context).authAppleSignInFailed('$e'))));
        setState(() => _loadingMethod = null);
      }
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 소셜 가입 후 이메일 비밀번호 연동 (선택)
  // ───────────────────────────────────────────────────────────────────────────
  Future<void> _showLinkEmailPasswordSheet() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null || !mounted) return;

    final alreadyLinked = FirebaseAuth.instance.currentUser!.providerData
        .any((p) => p.providerId == 'password');
    if (alreadyLinked) return;

    final pwCtrl = TextEditingController();
    final pwConfirmCtrl = TextEditingController();
    String? sheetError;
    bool loading = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: context.colors.dialogBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> submit() async {
            final pw = pwCtrl.text;
            final pwConfirm = pwConfirmCtrl.text;
            final l10n = AppLocalizations.of(context);
            if (pw.length < 6) {
              setSheet(() => sheetError = l10n.authWeakPassword);
              return;
            }
            if (pw != pwConfirm) {
              setSheet(() => sheetError = l10n.authPasswordMismatch);
              return;
            }
            setSheet(() {
              loading = true;
              sheetError = null;
            });
            try {
              final credential =
                  EmailAuthProvider.credential(email: email, password: pw);
              await FirebaseAuth.instance.currentUser
                  ?.linkWithCredential(credential);
              if (ctx.mounted) Navigator.pop(ctx);
            } on FirebaseAuthException catch (e) {
              if (ctx.mounted)
                setSheet(() {
                  loading = false;
                  sheetError = e.code == 'weak-password'
                      ? l10n.authWeakPassword
                      : e.code == 'email-already-in-use'
                          ? l10n.authEmailAlreadyInUse
                          : '${l10n.authGenericError} (${e.code})';
                });
            } catch (_) {
              if (ctx.mounted) setSheet(() => loading = false);
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom +
                  MediaQuery.of(ctx).padding.bottom,
              left: 24,
              right: 24,
              top: 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).authLinkEmailTitle,
                  style: TextStyle(
                      color: ctx.colors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.of(context).authLinkEmailSubtitle(email),
                  style: TextStyle(color: ctx.colors.textTertiary, fontSize: 13),
                ),
                const SizedBox(height: 20),
                _sheetField(
                  AppLocalizations.of(context).authPasswordLabel,
                  controller: pwCtrl,
                  obscure: true,
                ),
                const SizedBox(height: 12),
                _sheetField(
                  AppLocalizations.of(context).authPasswordConfirmLabel,
                  controller: pwConfirmCtrl,
                  obscure: true,
                ),
                if (sheetError != null) ...[
                  const SizedBox(height: 8),
                  Text(sheetError!,
                      style: TextStyle(
                          color: ctx.colors.error, fontSize: 13)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: ctx.colors.accent, foregroundColor: Colors.white),
                    onPressed: loading ? null : submit,
                    child: loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text(
                            AppLocalizations.of(context).authLinkEmailSetButton,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold)),
                  ),
                ),
                TextButton(
                  onPressed:
                      loading ? null : () => Navigator.pop(ctx),
                  child: Text(
                    AppLocalizations.of(context).authOnboardingLater,
                    style: TextStyle(color: ctx.colors.textDisabled),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );

    pwCtrl.dispose();
    pwConfirmCtrl.dispose();
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 이메일 로그인 / 회원가입
  // ───────────────────────────────────────────────────────────────────────────
  Future<void> _showEmailAuthSheet() async {
    final emailCtrl = TextEditingController();
    final pwCtrl = TextEditingController();
    final pwConfirmCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    bool isRegister = false;
    bool codeSent = false;
    bool sheetLoading = false;
    String? sheetError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.dialogBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> sendCode() async {
            final email = emailCtrl.text.trim();
            final pw = pwCtrl.text;
            if (email.isEmpty || pw.isEmpty || (isRegister && pwConfirmCtrl.text.isEmpty)) return;
            if (pw.length < 6) {
              setSheet(() => sheetError =
                  AppLocalizations.of(context).authWeakPassword);
              return;
            }
            if (isRegister && pw != pwConfirmCtrl.text) {
              setSheet(() => sheetError =
                  AppLocalizations.of(ctx).authPasswordMismatch);
              return;
            }
            setSheet(() {
              sheetError = null;
              sheetLoading = true;
            });
            try {
              await apiClient.sendEmailCode(email);
              if (ctx.mounted)
                setSheet(() {
                  codeSent = true;
                  sheetLoading = false;
                });
            } on DioException catch (e) {
              if (!ctx.mounted) return;
              final msg = (e.error is ApiException)
                  ? (e.error as ApiException).localizedMessage(ctx)
                  : AppLocalizations.of(ctx).authGenericError;
              if (ctx.mounted)
                setSheet(() {
                  sheetError = msg;
                  sheetLoading = false;
                });
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  sheetError = AppLocalizations.of(ctx).authGenericError;
                  sheetLoading = false;
                });
            }
          }

          Future<void> verifyAndRegister() async {
            final email = emailCtrl.text.trim();
            final pw = pwCtrl.text;
            final code = codeCtrl.text.trim();
            if (code.isEmpty) return;
            if (pw != pwConfirmCtrl.text) {
              setSheet(() => sheetError =
                  AppLocalizations.of(ctx).authPasswordMismatch);
              return;
            }
            setSheet(() {
              sheetError = null;
              sheetLoading = true;
            });
            try {
              await apiClient.verifyEmailCode(email, code);
            } on DioException catch (e) {
              final status = e.response?.statusCode;
              if (ctx.mounted)
                setSheet(() {
                  sheetError = (status == 400 || status == 422)
                      ? AppLocalizations.of(ctx).authEmailCodeInvalid
                      : AppLocalizations.of(ctx).authGenericError;
                  sheetLoading = false;
                });
              return;
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  sheetError = AppLocalizations.of(ctx).authGenericError;
                  sheetLoading = false;
                });
              return;
            }
            setState(() => _loadingMethod = 'email');
            try {
              final uc = await FirebaseAuth.instance
                  .createUserWithEmailAndPassword(email: email, password: pw);
              if (!mounted) return;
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
              if (ctx.mounted)
                setSheet(() {
                  sheetError = _emailError(e.code, AppLocalizations.of(ctx));
                  sheetLoading = false;
                });
              if (mounted) setState(() => _loadingMethod = null);
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  sheetError = AppLocalizations.of(ctx).authGenericError;
                  sheetLoading = false;
                });
              if (mounted) setState(() => _loadingMethod = null);
            }
          }

          Future<void> signIn() async {
            final email = emailCtrl.text.trim();
            final pw = pwCtrl.text;
            if (email.isEmpty || pw.isEmpty) return;
            setSheet(() {
              sheetError = null;
              sheetLoading = true;
            });
            setState(() => _loadingMethod = 'email');
            try {
              final uc = await FirebaseAuth.instance
                  .signInWithEmailAndPassword(email: email, password: pw);
              if (!mounted) return;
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
              if (ctx.mounted)
                setSheet(() {
                  sheetError = _emailError(e.code, AppLocalizations.of(ctx));
                  sheetLoading = false;
                });
              if (mounted) setState(() => _loadingMethod = null);
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  sheetError = AppLocalizations.of(ctx).authGenericError;
                  sheetLoading = false;
                });
              if (mounted) setState(() => _loadingMethod = null);
            }
          }

          return Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom +
                    MediaQuery.of(ctx).padding.bottom,
                left: 24,
                right: 24,
                top: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    isRegister
                        ? AppLocalizations.of(context).authEmailSignupTitle
                        : AppLocalizations.of(context).authEmailLoginTitle,
                    style: TextStyle(
                        color: ctx.colors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                if (!codeSent) ...[
                  _sheetField(AppLocalizations.of(context).authEmailLabel,
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress),
                  const SizedBox(height: 12),
                  _sheetField(AppLocalizations.of(context).authPasswordLabel,
                      controller: pwCtrl, obscure: true),
                  if (isRegister) ...[
                    const SizedBox(height: 12),
                    _sheetField(AppLocalizations.of(context).authPasswordConfirmLabel,
                        controller: pwConfirmCtrl, obscure: true),
                  ],
                ] else ...[
                  Text(
                    AppLocalizations.of(context)
                        .authEmailCodeSent(emailCtrl.text.trim()),
                    style:
                        TextStyle(color: ctx.colors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AppLocalizations.of(context).emailSpamCheckNotice,
                    style:
                        TextStyle(color: ctx.colors.textTertiary, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  _sheetField(AppLocalizations.of(context).authOtpLabel,
                      controller: codeCtrl,
                      keyboardType: TextInputType.number),
                ],
                if (sheetError != null) ...[
                  const SizedBox(height: 8),
                  Text(sheetError!,
                      style: TextStyle(
                          color: ctx.colors.error, fontSize: 13)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: ctx.colors.accent, foregroundColor: Colors.white),
                    onPressed: sheetLoading
                        ? null
                        : isRegister
                            ? (codeSent ? verifyAndRegister : sendCode)
                            : signIn,
                    child: sheetLoading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text(
                            isRegister
                                ? (codeSent
                                    ? AppLocalizations.of(context)
                                        .authOtpConfirmButton
                                    : AppLocalizations.of(context)
                                        .authSignupButton)
                                : AppLocalizations.of(context).authSigninButton,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold)),
                  ),
                ),
                if (codeSent)
                  TextButton(
                    onPressed: sheetLoading ? null : sendCode,
                    child: Text(
                      AppLocalizations.of(context).authEmailCodeResend,
                      style:
                          TextStyle(color: ctx.colors.textTertiary, fontSize: 13),
                    ),
                  )
                else
                  TextButton(
                    onPressed: sheetLoading
                        ? null
                        : () => setSheet(() {
                              isRegister = !isRegister;
                              codeSent = false;
                              codeCtrl.clear();
                              pwConfirmCtrl.clear();
                              sheetError = null;
                            }),
                    child: Text(
                      isRegister
                          ? AppLocalizations.of(context).authSwitchToSignin
                          : AppLocalizations.of(context).authSwitchToSignup,
                      style:
                          TextStyle(color: ctx.colors.textTertiary, fontSize: 13),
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
    pwConfirmCtrl.dispose();
    codeCtrl.dispose();
  }

  String _emailError(String code, AppLocalizations l10n) {
    switch (code) {
      case 'user-not-found':
        return l10n.authEmailNotFound;
      case 'wrong-password':
      case 'invalid-credential':
        return l10n.authWrongPassword;
      case 'email-already-in-use':
        return l10n.authEmailAlreadyInUse;
      case 'invalid-email':
        return l10n.authInvalidEmail;
      case 'weak-password':
        return l10n.authWeakPassword;
      case 'too-many-requests':
        return l10n.authTooManyRequests;
      default:
        return '${l10n.authGenericError} ($code)';
    }
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 전화번호 로그인
  // ───────────────────────────────────────────────────────────────────────────
  Future<void> _showPhoneAuthSheet() async {
    final l10n = AppLocalizations.of(context);
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    bool otpSent = false;
    String? sheetError;
    bool sheetLoading = false;
    final locale = PlatformDispatcher.instance.locale;
    String selectedDialCode = defaultDialCode(locale.languageCode);
    String sentDisplay = '';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.dialogBg,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> sendOtp() async {
            final rawDigits =
                phoneCtrl.text.replaceAll(RegExp(r'[^\d]'), '');
            if (rawDigits.isEmpty) return;
            final phone = toE164(selectedDialCode, rawDigits);
            sentDisplay = '$selectedDialCode ${phoneCtrl.text}';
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
                                l10n.linkedPhoneRewardGranted(res['gem_balance'].toString())),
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
                    sheetError = l10n.authVerificationFailed(e.message ?? '');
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
                sheetError = l10n.authVerificationRequestFailed;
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
                          l10n.linkedPhoneRewardGranted(res['gem_balance'].toString())),
                    ));
                  }
                } catch (_) {}
                await _showOnboardingSheet();
              }
              _goToMain();
            } on FirebaseAuthException catch (e) {
              if (ctx.mounted) setSheet(() {
                sheetError = e.code == 'invalid-verification-code'
                    ? l10n.authInvalidVerificationCode
                    : l10n.authErrorWithMessage(e.message ?? '');
                sheetLoading = false;
              });
            } catch (_) {
              if (ctx.mounted) setSheet(() {
                sheetError = l10n.authGenericError;
                sheetLoading = false;
              });
            }
          }

          return Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom +
                    MediaQuery.of(ctx).padding.bottom,
                left: 24,
                right: 24,
                top: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppLocalizations.of(context).authPhoneLoginTitle,
                    style: TextStyle(
                        color: ctx.colors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                if (!otpSent) ...[
                  _buildPhoneInput(
                    controller: phoneCtrl,
                    selectedDialCode: selectedDialCode,
                    onDialCodeChanged: (v) {
                      phoneCtrl.clear();
                      setSheet(() => selectedDialCode = v);
                    },
                  ),
                ] else ...[
                  Text(AppLocalizations.of(context).authPhoneOtpSent(sentDisplay),
                      style: TextStyle(
                          color: ctx.colors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 12),
                  _sheetField(AppLocalizations.of(context).authOtpLabel,
                      controller: otpCtrl,
                      keyboardType: TextInputType.number),
                ],
                if (sheetError != null) ...[
                  const SizedBox(height: 8),
                  Text(sheetError!,
                      style: TextStyle(
                          color: ctx.colors.error, fontSize: 13)),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: ctx.colors.accent, foregroundColor: Colors.white),
                    onPressed:
                        sheetLoading ? null : (otpSent ? confirmOtp : sendOtp),
                    child: sheetLoading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text(otpSent ? AppLocalizations.of(context).authOtpConfirmButton : AppLocalizations.of(context).authOtpSendButton,
                            style: const TextStyle(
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
                    child: Text(AppLocalizations.of(context).authPhoneRetry,
                        style:
                            TextStyle(color: ctx.colors.textTertiary, fontSize: 13)),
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
  // 가입 정보 다이얼로그 (닉네임 + 생년월일 + 이용약관 동의)
  // ───────────────────────────────────────────────────────────────────────────
  Future<_SignupInfo?> _showSignupDialog({String? suggested}) {
    _nicknameCtrl.text = suggested ?? '';
    DateTime? birthDate;
    bool termsAgreed = false;
    bool privacyAgreed = false;
    bool notificationAgreed = false;
    String? errorText;

    return showDialog<_SignupInfo>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          Future<void> pickBirthDate() async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: ctx,
              initialDate: DateTime(now.year - 14, now.month, now.day),
              firstDate: DateTime(now.year - 100, now.month, now.day),
              lastDate: now,
            );
            if (picked != null) setDialog(() => birthDate = picked);
          }

          void submit() {
            if (birthDate == null) {
              setDialog(() => errorText =
                  AppLocalizations.of(context).authBirthDateRequired);
              return;
            }
            if (!_isAtLeast14(birthDate!)) {
              setDialog(() => errorText =
                  AppLocalizations.of(context).authBirthDateUnder14);
              return;
            }
            if (!termsAgreed) {
              setDialog(() => errorText =
                  AppLocalizations.of(context).authTermsRequiredError);
              return;
            }
            if (!privacyAgreed) {
              setDialog(() => errorText = '개인정보 처리방침에 동의하셔야 합니다.');
              return;
            }
            Navigator.pop(
              ctx,
              _SignupInfo(
                  nickname: _nicknameCtrl.text.trim(),
                  birthDate: birthDate!,
                  notificationAgreed: notificationAgreed),
            );
          }

          return AlertDialog(
            backgroundColor: ctx.colors.dialogBg,
            title: Text(AppLocalizations.of(context).authNicknameTitle,
                style: TextStyle(color: ctx.colors.textPrimary)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(AppLocalizations.of(context).authNicknameContent,
                      style: TextStyle(color: ctx.colors.textSecondary, fontSize: 14)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _nicknameCtrl,
                    autofocus: true,
                    maxLength: 12,
                    style: TextStyle(color: ctx.colors.textPrimary),
                    decoration: InputDecoration(
                      hintText:
                          AppLocalizations.of(context).authNicknamePlaceholder,
                      hintStyle: TextStyle(color: ctx.colors.textDisabled),
                      counterStyle: TextStyle(color: ctx.colors.textDisabled),
                      filled: true,
                      fillColor: ctx.colors.inputBg,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(AppLocalizations.of(context).authBirthDateLabel,
                      style: TextStyle(color: ctx.colors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: pickBirthDate,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                          color: ctx.colors.inputBg,
                          borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today,
                              color: ctx.colors.textDisabled, size: 18),
                          const SizedBox(width: 10),
                          Text(
                            birthDate == null
                                ? AppLocalizations.of(context)
                                    .authBirthDateHint
                                : _formatDate(birthDate!),
                            style: TextStyle(
                                color: birthDate == null
                                    ? ctx.colors.textDisabled
                                    : ctx.colors.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // 이용약관 팝업 후 동의
                  InkWell(
                    onTap: () async {
                      final agreed = await showTermsPopupDialog(ctx, type: 'terms');
                      if (agreed != null) {
                        setDialog(() => termsAgreed = agreed);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: ctx.colors.inputBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: termsAgreed ? ctx.colors.accent : ctx.colors.divider,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            termsAgreed ? Icons.check_circle : Icons.article_outlined,
                            color: termsAgreed ? ctx.colors.accent : ctx.colors.textDisabled,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppLocalizations.of(context).authTermsLabel,
                              style: TextStyle(
                                color: ctx.colors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: termsAgreed
                                  ? ctx.colors.accent.withValues(alpha: 0.15)
                                  : ctx.colors.cardBgElevated,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              termsAgreed ? '동의 완료' : '팝업 후 동의',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: termsAgreed ? ctx.colors.accent : ctx.colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // 개인정보 처리방침 팝업 후 동의
                  InkWell(
                    onTap: () async {
                      final agreed = await showTermsPopupDialog(ctx, type: 'privacy');
                      if (agreed != null) {
                        setDialog(() => privacyAgreed = agreed);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: ctx.colors.inputBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: privacyAgreed ? ctx.colors.accent : ctx.colors.divider,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            privacyAgreed ? Icons.check_circle : Icons.privacy_tip_outlined,
                            color: privacyAgreed ? ctx.colors.accent : ctx.colors.textDisabled,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppLocalizations.of(context).privacyPolicyTitle,
                              style: TextStyle(
                                color: ctx.colors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: privacyAgreed
                                  ? ctx.colors.accent.withValues(alpha: 0.15)
                                  : ctx.colors.cardBgElevated,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              privacyAgreed ? '동의 완료' : '팝업 후 동의',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: privacyAgreed ? ctx.colors.accent : ctx.colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () =>
                        setDialog(() => notificationAgreed = !notificationAgreed),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: notificationAgreed,
                          activeColor: ctx.colors.accent,
                          onChanged: (v) =>
                              setDialog(() => notificationAgreed = v ?? false),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Text(
                              AppLocalizations.of(context)
                                  .authNotificationConsentLabel,
                              style: TextStyle(
                                  color: ctx.colors.textSecondary, fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 4),
                    Text(errorText!,
                        style: TextStyle(
                            color: ctx.colors.error, fontSize: 12)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, null),
                child: Text(AppLocalizations.of(context).cancel,
                    style: const TextStyle(color: Colors.grey))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: ctx.colors.accent, foregroundColor: Colors.white),
                onPressed: submit,
                child: Text(AppLocalizations.of(context).authNicknameStartButton)),
            ],
          );
        },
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
      style: TextStyle(color: context.colors.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: context.colors.textTertiary),
        filled: true,
        fillColor: context.colors.inputBg,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none),
      ),
    );
  }

  Widget _buildPhoneInput({
    required TextEditingController controller,
    required String selectedDialCode,
    required ValueChanged<String> onDialCodeChanged,
  }) {
    final cc = countryCodes.firstWhere(
      (c) => c.dialCode == selectedDialCode,
      orElse: () => countryCodes.first,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: context.colors.inputBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedDialCode,
              dropdownColor: context.colors.inputBg,
              style: TextStyle(color: context.colors.textPrimary, fontSize: 14),
              icon: Icon(Icons.arrow_drop_down,
                  color: context.colors.textTertiary, size: 20),
              items: countryCodes
                  .map((c) => DropdownMenuItem(
                        value: c.dialCode,
                        child: Text('${c.flag} ${c.dialCode}'),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) onDialCodeChanged(v);
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.phone,
            inputFormatters: [PhoneFormatter(selectedDialCode, cc.maxDigits)],
            style: TextStyle(color: context.colors.textPrimary),
            decoration: InputDecoration(
              hintText: cc.example,
              hintStyle: TextStyle(color: context.colors.textDisabled),
              filled: true,
              fillColor: context.colors.inputBg,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            ),
          ),
        ),
      ],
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
      appBar: widget.canDismiss
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: Icon(Icons.close, color: context.colors.textPrimary),
                onPressed: () => Navigator.of(context).pop(false),
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding:
                const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Liv_ay',
                  style: TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.bold,
                      color: context.colors.accent,
                      letterSpacing: 2),
                ),
                const SizedBox(height: 8),
                Text(
                  AppLocalizations.of(context).authTagline,
                  style: TextStyle(color: context.colors.textTertiary, fontSize: 14),
                ),
                const SizedBox(height: 56),

                if (!kIsWeb) ...[
                  _buildBtn(
                    method: 'google',
                    label: AppLocalizations.of(context).authGoogleButton,
                    icon: Icons.g_mobiledata_rounded,
                    iconColor: context.colors.error,
                    bg: context.colors.textPrimary,
                    fg: context.colors.scaffoldBg,
                    onTap: _signInWithGoogle,
                  ),
                ],
                if (showApple) ...[
                  const SizedBox(height: 12),
                  _buildBtn(
                    method: 'apple',
                    label: AppLocalizations.of(context).authAppleButton,
                    icon: Icons.apple,
                    iconColor: context.colors.textPrimary,
                    bg: context.colors.appBarBg,
                    fg: context.colors.textPrimary,
                    border: Border.all(color: context.colors.border),
                    onTap: _signInWithApple,
                  ),
                ],

                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: context.colors.border)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(AppLocalizations.of(context).authDividerText,
                            style: TextStyle(color: context.colors.textDisabled)),
                      ),
                      Expanded(child: Divider(color: context.colors.border)),
                    ],
                  ),
                ),

                _buildBtn(
                  method: 'email',
                  label: AppLocalizations.of(context).authEmailButton,
                  icon: Icons.email_outlined,
                  iconColor: context.colors.accent,
                  bg: context.colors.cardBg,
                  fg: context.colors.textPrimary,
                  border: Border.all(color: context.colors.divider),
                  onTap: _showEmailAuthSheet,
                ),
                const SizedBox(height: 12),

                _buildBtn(
                  method: 'phone',
                  label: AppLocalizations.of(context).authPhoneButton,
                  icon: Icons.phone_android,
                  iconColor: context.colors.success,
                  bg: context.colors.cardBg,
                  fg: context.colors.textPrimary,
                  border: Border.all(color: context.colors.divider),
                  onTap: _showPhoneAuthSheet,
                ),

                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: InkWell(
                    onTap: () => _setAutoLogin(!_autoLogin),
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 22,
                          height: 22,
                          child: Checkbox(
                            value: _autoLogin,
                            onChanged: (v) => _setAutoLogin(v ?? true),
                            activeColor: context.colors.accent,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppLocalizations.of(context).authAutoLoginLabel,
                          style: TextStyle(
                            color: context.colors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (kDebugMode || kIsWeb) ...[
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
                        : Text(AppLocalizations.of(context).authAnonymousButton,
                            style: TextStyle(
                                color: Colors.orange, fontSize: 14)),
                  ),
                  // const SizedBox(height: 6),
                  // Text(
                  //   '서버: ${ApiClient.baseUrl}',
                  //   style: const TextStyle(
                  //       color: Colors.orange,
                  //       fontSize: 10,
                  //       fontFamily: 'monospace'),
                  // ),
                ],

                const SizedBox(height: 28),
                Text(
                  AppLocalizations.of(context).authTermsText,
                  style: TextStyle(color: context.colors.textDisabled, fontSize: 11),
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

/// 가입 다이얼로그에서 입력받은 닉네임 + 생년월일
class _SignupInfo {
  final String nickname;
  final DateTime birthDate;
  final bool notificationAgreed;
  _SignupInfo({required this.nickname, required this.birthDate, this.notificationAgreed = false});
}

String _formatDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// 만 14세 이상인지 확인
bool _isAtLeast14(DateTime birthDate) {
  final now = DateTime.now();
  var age = now.year - birthDate.year;
  if (now.month < birthDate.month ||
      (now.month == birthDate.month && now.day < birthDate.day)) {
    age--;
  }
  return age >= 14;
}
