import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

/// 약관 조회 — 이용약관 및 개인정보 처리방침 표시.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.termsTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Text(
          l10n.authTermsText,
          style: TextStyle(
            color: context.colors.textSecondary,
            fontSize: 14,
            height: 1.6,
          ),
        ),
      ),
    );
  }
}
