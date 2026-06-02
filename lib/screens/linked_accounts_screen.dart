import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignIn, GoogleSignInException, GoogleSignInExceptionCode;
import 'package:google_sign_in/src/token_types.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';

class LinkedAccountsScreen extends StatefulWidget {
  const LinkedAccountsScreen({super.key});

  @override
  State<LinkedAccountsScreen> createState() => _LinkedAccountsScreenState();
}

class _LinkedAccountsScreenState extends State<LinkedAccountsScreen> {
  bool _loading = false;
  String? _verificationId;

  final _auth = FirebaseAuth.instance;

  List<UserInfo> get _providerData =>
      _auth.currentUser?.providerData ?? const [];

  bool get _isOnlyProvider => _providerData.length <= 1;

  bool _isLinked(String id) => _providerData.any((p) => p.providerId == id);

  UserInfo? _infoFor(String id) =>
      _providerData.where((p) => p.providerId == id).firstOrNull;

  // ── Nonce helpers (Apple) ──────────────────────────────────────────────────

  String _nonce([int length = 32]) {
    const chars =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
    final rng = Random.secure();
    return List.generate(length, (_) => chars[rng.nextInt(chars.length)])
        .join();
  }

  String _sha256(String input) =>
      sha256.convert(utf8.encode(input)).toString();

  // ── Refresh Firebase cache ─────────────────────────────────────────────────

  Future<void> _reload() async {
    try {
      await _auth.currentUser?.reload();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  // ── Unlink ─────────────────────────────────────────────────────────────────

  Future<void> _unlink(String providerId, String label) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text('$label 연동 해제',
            style: const TextStyle(color: Colors.white)),
        content: Text(
          '$label 계정 연동을 해제하시겠습니까?\n해제 후에는 해당 계정으로 로그인할 수 없습니다.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('해제',
                style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _loading = true);
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await user.unlink(providerId);
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label 연동이 해제되었습니다.')),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(_linkError(e.code)),
          backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Link: Google ───────────────────────────────────────────────────────────

  Future<void> _linkGoogle() async {
    setState(() => _loading = true);
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final credential = GoogleAuthProvider.credential(
        idToken: account.authentication.idToken,
        accessToken: account.authentication.accessToken,
      );
      final user = _auth.currentUser;
      if (user == null) return;
      await user.linkWithCredential(credential);
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Google 계정이 연동되었습니다.')),
        );
      }
    } on GoogleSignInException catch (e) {
      if (mounted &&
          e.code != GoogleSignInExceptionCode.canceled &&
          e.code != GoogleSignInExceptionCode.interrupted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Google 오류: ${e.description ?? e.code.name}'),
            backgroundColor: Colors.red));
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_linkError(e.code)),
            backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Link: Apple ────────────────────────────────────────────────────────────

  Future<void> _linkApple() async {
    setState(() => _loading = true);
    try {
      final rawNonce = _nonce();
      final apple = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email],
        nonce: _sha256(rawNonce),
      );
      final oauthCredential = OAuthProvider('apple.com').credential(
        idToken: apple.identityToken,
        rawNonce: rawNonce,
      );
      final user = _auth.currentUser;
      if (user == null) return;
      await user.linkWithCredential(oauthCredential);
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Apple 계정이 연동되었습니다.')),
        );
      }
    } on SignInWithAppleAuthorizationException catch (e) {
      if (mounted && e.code != AuthorizationErrorCode.canceled) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Apple 오류: ${e.message}'),
            backgroundColor: Colors.red));
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_linkError(e.code)),
            backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Link: Email/Password ───────────────────────────────────────────────────

  Future<void> _showEmailLinkSheet() async {
    final emailCtrl = TextEditingController();
    final pwCtrl = TextEditingController();
    String? sheetError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> submit() async {
            final email = emailCtrl.text.trim();
            final pw = pwCtrl.text;
            if (email.isEmpty || pw.isEmpty) return;
            setSheet(() => sheetError = null);
            setState(() => _loading = true);
            try {
              final credential =
                  EmailAuthProvider.credential(email: email, password: pw);
              final user = _auth.currentUser;
              if (user == null) return;
              await user.linkWithCredential(credential);
              if (ctx.mounted) Navigator.pop(ctx);
              await _reload();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('이메일 계정이 연동되었습니다.')),
                );
              }
            } on FirebaseAuthException catch (e) {
              if (ctx.mounted) {
                setSheet(() => sheetError = _emailError(e.code));
              }
              if (mounted) setState(() => _loading = false);
            } catch (_) {
              if (ctx.mounted) {
                setSheet(() => sheetError = '오류가 발생했습니다.');
              }
              if (mounted) setState(() => _loading = false);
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
                const Text('이메일/비밀번호 연동',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                _field('이메일',
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress),
                const SizedBox(height: 12),
                _field('비밀번호 (6자 이상)',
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
                    onPressed: _loading ? null : submit,
                    child: _loading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Text('연동하기',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
    emailCtrl.dispose();
    pwCtrl.dispose();
  }

  // ── Link: Phone ────────────────────────────────────────────────────────────

  Future<void> _showPhoneLinkSheet() async {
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
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(20))),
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
                  setState(() => _loading = true);
                  try {
                    final user = _auth.currentUser;
                    if (user == null) return;
                    await user.linkWithCredential(cred);
                    // 토큰 강제 갱신: phone_number claim 포함
                    await _auth.currentUser?.getIdToken(true);
                    try {
                      final res = await apiClient.verifyPhone();
                      if (mounted && res['reward_granted'] == true) {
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
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(msg)));
                      }
                    } catch (_) {}
                    await _reload();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('전화번호가 연동되었습니다.')),
                      );
                    }
                  } on FirebaseAuthException catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(_linkError(e.code)),
                          backgroundColor: Colors.red));
                    }
                  } finally {
                    if (mounted) setState(() => _loading = false);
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
              final user = _auth.currentUser;
              if (user == null) return;
              await user.linkWithCredential(cred);
              // 토큰 강제 갱신: phone_number claim 포함
              await _auth.currentUser?.getIdToken(true);
              try {
                final res = await apiClient.verifyPhone();
                if (mounted && res['reward_granted'] == true) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(
                        '50코인이 지급되었습니다! 잔액: ${res['coin_balance']}'),
                  ));
                }
              } on DioException catch (e) {
                final code = e.response?.statusCode;
                if (ctx.mounted) {
                  setSheet(() {
                    sheetError = code == 409
                        ? '인증할 수 없는 번호입니다. 다른 번호를 사용해 주세요.'
                        : '전화번호 인증을 다시 시도해 주세요.';
                    sheetLoading = false;
                  });
                }
                return;
              } catch (_) {}
              if (ctx.mounted) Navigator.pop(ctx);
              await _reload();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('전화번호가 연동되었습니다.')),
                );
              }
            } on FirebaseAuthException catch (e) {
              if (ctx.mounted) setSheet(() {
                sheetError = e.code == 'invalid-verification-code'
                    ? '인증 코드가 올바르지 않습니다.'
                    : e.code == 'credential-already-in-use'
                        ? '이미 다른 계정에 연동된 번호입니다.'
                        : _linkError(e.code);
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
                const Text('전화번호 연동',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),
                if (!otpSent) ...[
                  _field('+821012345678 (E.164 형식)',
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone),
                  const SizedBox(height: 4),
                  const Text('국가코드 포함 입력 예: +821012345678',
                      style: TextStyle(
                          color: Colors.white38, fontSize: 11)),
                ] else ...[
                  Text('${phoneCtrl.text}으로 인증 코드를 발송했습니다.',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 12),
                  _field('6자리 인증 코드',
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
                    onPressed: sheetLoading
                        ? null
                        : (otpSent ? confirmOtp : sendOtp),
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
                        style: TextStyle(
                            color: Colors.white54, fontSize: 13)),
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

  // ── Error helpers ──────────────────────────────────────────────────────────

  String _linkError(String code) {
    switch (code) {
      case 'provider-already-linked':
        return '이미 연동된 계정입니다.';
      case 'credential-already-in-use':
        return '이미 다른 계정에 연동된 자격증명입니다.';
      case 'email-already-in-use':
        return '이미 사용 중인 이메일입니다.';
      case 'no-such-provider':
        return '연동된 계정이 없습니다.';
      case 'invalid-credential':
        return '유효하지 않은 자격증명입니다.';
      case 'requires-recent-login':
        return '보안을 위해 재로그인이 필요합니다. 로그아웃 후 다시 로그인해 주세요.';
      default:
        return '오류가 발생했습니다. ($code)';
    }
  }

  String _emailError(String code) {
    switch (code) {
      case 'invalid-email':
        return '올바른 이메일 형식이 아닙니다.';
      case 'weak-password':
        return '비밀번호는 6자 이상이어야 합니다.';
      default:
        return _linkError(code);
    }
  }

  // ── Shared field widget ────────────────────────────────────────────────────

  Widget _field(
    String label, {
    required TextEditingController controller,
    TextInputType? keyboardType,
    bool obscure = false,
  }) =>
      TextField(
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

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final showApple = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);

    return Scaffold(
      appBar: AppBar(
        title: const Text('연동 계정 관리'),
        backgroundColor: Colors.black,
        actions: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.purpleAccent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: Colors.purpleAccent.withValues(alpha: 0.3)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline,
                    color: Colors.purpleAccent, size: 16),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '연동된 계정으로 로그인할 수 있습니다.\n'
                    '마지막 남은 연동 계정은 해제할 수 없습니다.',
                    style:
                        TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildProviderCard(
            providerId: 'google.com',
            label: 'Google',
            icon: Icons.g_mobiledata_rounded,
            iconColor: Colors.redAccent,
            onLink: _linkGoogle,
          ),
          const SizedBox(height: 10),
          if (showApple) ...[
            _buildProviderCard(
              providerId: 'apple.com',
              label: 'Apple',
              icon: Icons.apple,
              iconColor: Colors.white,
              onLink: _linkApple,
            ),
            const SizedBox(height: 10),
          ],
          _buildProviderCard(
            providerId: 'password',
            label: '이메일/비밀번호',
            icon: Icons.email_outlined,
            iconColor: Colors.purpleAccent,
            onLink: _showEmailLinkSheet,
          ),
          const SizedBox(height: 10),
          _buildProviderCard(
            providerId: 'phone',
            label: '전화번호',
            icon: Icons.phone_android,
            iconColor: Colors.greenAccent,
            onLink: _showPhoneLinkSheet,
          ),
        ],
      ),
    );
  }

  Widget _buildProviderCard({
    required String providerId,
    required String label,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onLink,
  }) {
    final linked = _isLinked(providerId);
    final info = _infoFor(providerId);
    final detail =
        info?.email ?? info?.phoneNumber ?? info?.displayName ?? '';
    final canUnlink = linked && !_isOnlyProvider;

    return Card(
      color: const Color(0xFF1E1E2C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: linked
            ? BorderSide(
                color: Colors.purpleAccent.withValues(alpha: 0.4))
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        title: Text(label,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: linked
            ? Text(
                detail.isNotEmpty ? detail : '연동됨',
                style: const TextStyle(
                    color: Colors.greenAccent, fontSize: 12),
              )
            : const Text('연동되지 않음',
                style: TextStyle(color: Colors.white38, fontSize: 12)),
        trailing: linked
            ? canUnlink
                ? TextButton(
                    onPressed:
                        _loading ? null : () => _unlink(providerId, label),
                    child: const Text('해제',
                        style: TextStyle(
                            color: Colors.redAccent, fontSize: 13)),
                  )
                : Tooltip(
                    message: '마지막 연동 계정은 해제할 수 없습니다',
                    child: Icon(Icons.lock_outline,
                        color: Colors.white38, size: 20),
                  )
            : TextButton(
                onPressed: _loading ? null : onLink,
                child: const Text('연동',
                    style: TextStyle(
                        color: Colors.purpleAccent, fontSize: 13)),
              ),
      ),
    );
  }
}

extension on GoogleSignInAuthentication {
  String? get accessToken => null;
}
