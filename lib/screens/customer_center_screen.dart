import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import 'terms_screen.dart';
import 'notice_list_screen.dart';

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
            icon: Icons.campaign_outlined,
            title: l10n.noticeTitle,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NoticeListScreen()),
            ),
          ),
          Divider(color: context.colors.divider, height: 1),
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
              MaterialPageRoute(builder: (_) => const TermsScreen(type: 'terms')),
            ),
          ),
          Divider(color: context.colors.divider, height: 1),
          _tile(
            context,
            icon: Icons.privacy_tip_outlined,
            title: l10n.privacyPolicyTitle,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TermsScreen(type: 'privacy')),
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

  /// 유형별 세부 카테고리 (code, 표시 라벨) 목록.
  List<MapEntry<String, String>> _categories(AppLocalizations l10n, bool isReport) {
    if (isReport) {
      return [
        MapEntry('adult', l10n.reportReasonAdult),
        MapEntry('hate', l10n.reportReasonHate),
        MapEntry('spam', l10n.reportReasonSpam),
        MapEntry('copyright', l10n.reportReasonCopyright),
        MapEntry('privacy', l10n.reportReasonPrivacy),
        MapEntry('other', l10n.reportReasonOther),
      ];
    }
    return [
      MapEntry('payment', l10n.inquiryCategoryPayment),
      MapEntry('bug', l10n.inquiryCategoryBug),
      MapEntry('account', l10n.inquiryCategoryAccount),
      MapEntry('content', l10n.inquiryCategoryContent),
      MapEntry('other', l10n.inquiryCategoryOther),
    ];
  }

  Future<void> _showInquiryForm(BuildContext context, String type) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    final isReport = type == 'report';
    final categories = _categories(l10n, isReport);
    String? selectedCategory;
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: context.colors.cardBg,
          title: Text(isReport ? l10n.supportReport : l10n.supportInquiry,
              style: TextStyle(color: context.colors.textPrimary)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.supportCategoryLabel,
                    style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...categories.map((c) => RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        title: Text(c.value,
                            style: TextStyle(
                                color: context.colors.textPrimary,
                                fontSize: 14)),
                        value: c.key,
                        groupValue: selectedCategory,
                        activeColor: context.colors.accent,
                        onChanged: (v) =>
                            setDialogState(() => selectedCategory = v),
                      )),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    maxLength: 500,
                    maxLines: 4,
                    style: TextStyle(color: context.colors.textPrimary),
                    decoration: InputDecoration(
                      hintText: isReport
                          ? l10n.supportReportHint
                          : l10n.supportInquiryHint,
                      hintStyle: TextStyle(
                          color: context.colors.textDisabled, fontSize: 13),
                      filled: true,
                      fillColor: context.colors.inputBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () {
                if (selectedCategory == null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(l10n.supportCategoryRequired)),
                  );
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(l10n.supportSubmit),
            ),
          ],
        ),
      ),
    );
    if (submitted != true || !context.mounted) return;
    final text = controller.text.trim();
    if (text.length < 5 || selectedCategory == null) return;
    try {
      await apiClient.createSupportInquiry(type, selectedCategory!, text);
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
