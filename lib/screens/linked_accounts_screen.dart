import 'dart:convert';
import 'dart:math';
import 'dart:ui' show PlatformDispatcher;
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import 'package:google_sign_in/google_sign_in.dart'
    show GoogleSignIn, GoogleSignInException, GoogleSignInExceptionCode;
import 'package:google_sign_in/src/token_types.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../core/phone_utils.dart';
import '../l10n/app_localizations.dart';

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
    return List.generate(
      length,
      (_) => chars[rng.nextInt(chars.length)],
    ).join();
  }

  String _sha256(String input) => sha256.convert(utf8.encode(input)).toString();

  // ── Refresh Firebase cache ─────────────────────────────────────────────────

  Future<void> _reload() async {
    try {
      await _auth.currentUser?.reload();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  // ── Unlink ─────────────────────────────────────────────────────────────────

  Future<void> _unlink(String providerId, String label) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(
          l10n.linkedUnlinkTitle(label),
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          l10n.linkedUnlinkContent(label),
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              l10n.cancel,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.linkedUnlinkButton,
              style: TextStyle(color: context.colors.error),
            ),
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
          SnackBar(content: Text(l10n.linkedUnlinkSuccess(label))),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_linkError(e.code)),
          backgroundColor: Colors.red,
        ),
      );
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
          SnackBar(
            content: Text(AppLocalizations.of(context).linkedGoogleSuccess),
          ),
        );
      }
    } on GoogleSignInException catch (e) {
      if (mounted &&
          e.code != GoogleSignInExceptionCode.canceled &&
          e.code != GoogleSignInExceptionCode.interrupted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(
                context,
              ).linkedGoogleError(e.description ?? e.code.name),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_linkError(e.code)),
            backgroundColor: Colors.red,
          ),
        );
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
      final oauthCredential = OAuthProvider(
        'apple.com',
      ).credential(idToken: apple.identityToken, rawNonce: rawNonce);
      final user = _auth.currentUser;
      if (user == null) return;
      await user.linkWithCredential(oauthCredential);
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).linkedAppleSuccess),
          ),
        );
      }
    } on SignInWithAppleAuthorizationException catch (e) {
      if (mounted && e.code != AuthorizationErrorCode.canceled) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).linkedAppleError(e.message),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_linkError(e.code)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Link: Email/Password ───────────────────────────────────────────────────

  Future<void> _showEmailLinkSheet() async {
    final l10n = AppLocalizations.of(context);
    final emailCtrl = TextEditingController();
    final pwCtrl = TextEditingController();
    String? sheetError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.dialogBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> submit() async {
            final email = emailCtrl.text.trim();
            final pw = pwCtrl.text;
            if (email.isEmpty || pw.isEmpty) return;
            setSheet(() => sheetError = null);
            setState(() => _loading = true);
            try {
              final credential = EmailAuthProvider.credential(
                email: email,
                password: pw,
              );
              final user = _auth.currentUser;
              if (user == null) return;
              await user.linkWithCredential(credential);
              if (ctx.mounted) Navigator.pop(ctx);
              await _reload();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.linkedEmailSuccess)),
                );
              }
            } on FirebaseAuthException catch (e) {
              if (ctx.mounted) {
                setSheet(() => sheetError = _emailError(e.code));
              }
              if (mounted) setState(() => _loading = false);
            } catch (_) {
              if (ctx.mounted) {
                setSheet(() => sheetError = l10n.retry);
              }
              if (mounted) setState(() => _loading = false);
            }
          }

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
                Text(
                  l10n.linkedEmailTitle,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                _field(
                  l10n.linkedEmailField,
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                _field(
                  l10n.linkedPasswordField,
                  controller: pwCtrl,
                  obscure: true,
                ),
                if (sheetError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    sheetError!,
                    style: TextStyle(
                      color: context.colors.error,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.colors.accent,
                    ),
                    onPressed: _loading ? null : submit,
                    child: _loading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: context.colors.textPrimary,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            l10n.linkedLinkButton,
                            style: TextStyle(
                              color: context.colors.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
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

  Future<void> _showPhoneLinkSheet() async {
    final l10n = AppLocalizations.of(context);
    final phoneCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    bool otpSent = false;
    String? sheetError;
    bool sheetLoading = false;
    final locale = PlatformDispatcher.instance.locale;
    String dialCode = defaultDialCode(locale.languageCode);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.dialogBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> sendOtp() async {
            final rawDigits =
                phoneCtrl.text.replaceAll(RegExp(r'[^\d]'), '');
            if (rawDigits.isEmpty) return;
            final phone = toE164(dialCode, rawDigits);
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
                    await _auth.currentUser?.getIdToken(true);
                    try {
                      final res = await apiClient.verifyPhone();
                      if (mounted && res['reward_granted'] == true) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              l10n.linkedPhoneRewardGranted(
                                res['gem_balance'].toString(),
                              ),
                            ),
                          ),
                        );
                      }
                    } on DioException catch (e) {
                      final code = e.response?.statusCode;
                      if (mounted) {
                        final msg = code == 409
                            ? l10n.linkedPhoneVerifyErrorDuplicate
                            : l10n.linkedPhoneVerifyErrorGeneric;
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(msg)));
                      }
                    } catch (_) {}
                    await _reload();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.linkedPhoneSuccess)),
                      );
                    }
                  } on FirebaseAuthException catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(_linkError(e.code)),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _loading = false);
                  }
                },
                verificationFailed: (FirebaseAuthException e) {
                  if (ctx.mounted)
                    setSheet(() {
                      sheetError = e.message;
                      sheetLoading = false;
                    });
                },
                codeSent: (String verificationId, int? resendToken) {
                  _verificationId = verificationId;
                  if (ctx.mounted)
                    setSheet(() {
                      otpSent = true;
                      sheetLoading = false;
                    });
                },
                codeAutoRetrievalTimeout: (String verificationId) {
                  _verificationId = verificationId;
                },
              );
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  sheetError = l10n.retry;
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
                verificationId: _verificationId!,
                smsCode: otp,
              );
              final user = _auth.currentUser;
              if (user == null) return;
              await user.linkWithCredential(cred);
              await _auth.currentUser?.getIdToken(true);
              try {
                final res = await apiClient.verifyPhone();
                if (mounted && res['reward_granted'] == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        l10n.linkedPhoneRewardGranted(
                          res['gem_balance'].toString(),
                        ),
                      ),
                    ),
                  );
                }
              } on DioException catch (e) {
                final code = e.response?.statusCode;
                if (ctx.mounted) {
                  setSheet(() {
                    sheetError = code == 409
                        ? l10n.linkedPhoneVerifyErrorDuplicate
                        : l10n.linkedPhoneVerifyErrorGeneric;
                    sheetLoading = false;
                  });
                }
                return;
              } catch (_) {}
              if (ctx.mounted) Navigator.pop(ctx);
              await _reload();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.linkedPhoneVerified)),
                );
              }
            } on FirebaseAuthException catch (e) {
              if (ctx.mounted)
                setSheet(() {
                  sheetError = e.code == 'invalid-verification-code'
                      ? l10n.linkedInvalidCode
                      : _linkError(e.code);
                  sheetLoading = false;
                });
            } catch (_) {
              if (ctx.mounted)
                setSheet(() {
                  sheetError = l10n.retry;
                  sheetLoading = false;
                });
            }
          }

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
                Text(
                  l10n.linkedPhoneTitle,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                if (!otpSent) ...[
                  _buildPhoneInput(
                    controller: phoneCtrl,
                    selectedDialCode: dialCode,
                    onDialCodeChanged: (v) {
                      phoneCtrl.clear();
                      setSheet(() => dialCode = v);
                    },
                  ),
                ] else ...[
                  Text(
                    l10n.linkedPhoneVerifCodeSent(phoneCtrl.text),
                    style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  _field(
                    l10n.linkedCodeField,
                    controller: otpCtrl,
                    keyboardType: TextInputType.number,
                  ),
                ],
                if (sheetError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    sheetError!,
                    style: TextStyle(
                      color: context.colors.error,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.colors.accent,
                    ),
                    onPressed: sheetLoading
                        ? null
                        : (otpSent ? confirmOtp : sendOtp),
                    child: sheetLoading
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: context.colors.textPrimary,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            otpSent
                                ? l10n.linkedVerifyButton
                                : l10n.linkedSendCodeButton,
                            style: TextStyle(
                              color: context.colors.textPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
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
                    child: Text(
                      l10n.linkedReenterPhone,
                      style: TextStyle(
                        color: context.colors.textTertiary,
                        fontSize: 13,
                      ),
                    ),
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
    final l10n = AppLocalizations.of(context);
    switch (code) {
      case 'provider-already-linked':
        return l10n.linkedAlreadyLinked;
      case 'credential-already-in-use':
        return l10n.linkedCredentialTaken;
      default:
        return code;
    }
  }

  String _emailError(String code) {
    return _linkError(code);
  }

  // ── Shared field widget ────────────────────────────────────────────────────

  Widget _field(
    String label, {
    required TextEditingController controller,
    TextInputType? keyboardType,
    bool obscure = false,
  }) => TextField(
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
        borderSide: BorderSide.none,
      ),
    ),
  );

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final showApple =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS);

    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.linkedAppbarTitle),
        backgroundColor: context.colors.appBarBg,
        actions: [
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: context.colors.textPrimary,
                    strokeWidth: 2,
                  ),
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
              color: context.colors.accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: context.colors.accent.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  color: context.colors.accent,
                  size: 16,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.linkedInfoText,
                    style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!kIsWeb) ...[
            _buildProviderCard(
              providerId: 'google.com',
              label: 'Google',
              icon: Icons.g_mobiledata_rounded,
              iconColor: context.colors.error,
              onLink: _linkGoogle,
            ),
            const SizedBox(height: 10),
          ],
          if (showApple) ...[
            _buildProviderCard(
              providerId: 'apple.com',
              label: 'Apple',
              icon: Icons.apple,
              iconColor: context.colors.textPrimary,
              onLink: _linkApple,
            ),
            const SizedBox(height: 10),
          ],
          _buildProviderCard(
            providerId: 'password',
            label: l10n.linkedEmailProviderLabel,
            icon: Icons.email_outlined,
            iconColor: context.colors.accent,
            onLink: _showEmailLinkSheet,
          ),
          const SizedBox(height: 10),
          _buildProviderCard(
            providerId: 'phone',
            label: l10n.linkedPhoneProviderLabel,
            icon: Icons.phone_android,
            iconColor: context.colors.success,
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
    final detail = info?.email ?? info?.phoneNumber ?? info?.displayName ?? '';
    final canUnlink = linked && !_isOnlyProvider;

    return Card(
      color: context.colors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: linked
            ? BorderSide(color: context.colors.accent.withValues(alpha: 0.4))
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        title: Text(
          label,
          style: TextStyle(
            color: context.colors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: linked
            ? Text(
                detail.isNotEmpty
                    ? detail
                    : AppLocalizations.of(context).linkedStatusLinked,
                style: TextStyle(color: context.colors.success, fontSize: 12),
              )
            : Text(
                AppLocalizations.of(context).linkedStatusNotLinked,
                style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
              ),
        trailing: linked
            ? canUnlink
                  ? TextButton(
                      onPressed: _loading
                          ? null
                          : () => _unlink(providerId, label),
                      child: Text(
                        AppLocalizations.of(context).linkedUnlinkButton,
                        style: TextStyle(
                          color: context.colors.error,
                          fontSize: 13,
                        ),
                      ),
                    )
                  : Tooltip(
                      message: AppLocalizations.of(
                        context,
                      ).linkedLastProviderTooltip,
                      child: Icon(
                        Icons.lock_outline,
                        color: context.colors.textDisabled,
                        size: 20,
                      ),
                    )
            : TextButton(
                onPressed: _loading ? null : onLink,
                child: Text(
                  AppLocalizations.of(context).linkedLinkButton,
                  style: TextStyle(
                    color: context.colors.accent,
                    fontSize: 13,
                  ),
                ),
              ),
      ),
    );
  }
}

extension on GoogleSignInAuthentication {
  String? get accessToken => null;
}
