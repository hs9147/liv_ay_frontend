import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import 'terms_screen.dart';

/// 고객센터 — 문의하기 / 신고하기 / 약관 조회.
class CustomerCenterScreen extends StatelessWidget {
  const CustomerCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.supportCenterTitle)),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _tile(
            context,
            icon: Icons.mail_outline,
            title: l10n.supportInquiry,
            onTap: () => _showInquiryForm(context, 'inquiry'),
          ),
          Divider(color: context.colors.divider, height: 1),
          _tile(
            context,
            icon: Icons.flag_outlined,
            title: l10n.supportReport,
            onTap: () => _showInquiryForm(context, 'report'),
          ),
          Divider(color: context.colors.divider, height: 1),
          _tile(
            context,
            icon: Icons.description_outlined,
            title: l10n.supportTerms,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TermsScreen()),
            ),
          ),
          Divider(color: context.colors.divider, height: 1),
        ],
      ),
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: context.colors.accent),
      title: Text(title, style: TextStyle(color: context.colors.textPrimary)),
      trailing: Icon(Icons.chevron_right, color: context.colors.textDisabled),
      onTap: onTap,
    );
  }

  Future<void> _showInquiryForm(BuildContext context, String type) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final isReport = type == 'report';
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(isReport ? l10n.supportReport : l10n.supportInquiry,
            style: TextStyle(color: context.colors.textPrimary)),
        content: TextField(
          controller: controller,
          maxLength: 500,
          maxLines: 5,
          style: TextStyle(color: context.colors.textPrimary),
          decoration: InputDecoration(
            hintText: isReport ? l10n.supportReportHint : l10n.supportInquiryHint,
            hintStyle: TextStyle(color: context.colors.textDisabled, fontSize: 13),
            filled: true,
            fillColor: context.colors.inputBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.supportSubmit),
          ),
        ],
      ),
    );
    if (submitted != true || !context.mounted) return;
    final text = controller.text.trim();
    if (text.length < 5) return;
    try {
      await apiClient.createSupportInquiry(type, text);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.supportSubmitted)),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.reportFailed)),
        );
      }
    }
  }
}
