import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../core/app_colors.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';

class ReportScreen extends StatefulWidget {
  final String contentId;
  final String contentTitle;

  const ReportScreen({
    super.key,
    required this.contentId,
    this.contentTitle = '',
  });

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  String? _selectedReason;
  final TextEditingController _descriptionCtrl = TextEditingController();
  bool _isSubmitting = false;

  List<String> _reasons(AppLocalizations l10n) => [
    l10n.reportReasonAdult,
    l10n.reportReasonHate,
    l10n.reportReasonSpam,
    l10n.reportReasonCopyright,
    l10n.reportReasonPrivacy,
    l10n.reportReasonOther,
  ];

  @override
  void dispose() {
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_selectedReason == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.reportSelectReason)),
      );
      return;
    }
    final description = _descriptionCtrl.text.trim();
    if (description.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.reportMinLength)),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      await apiClient.reportContent(widget.contentId, _selectedReason!, description);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.reportSuccessWithNote)),
      );
      Navigator.pop(context);
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.reportFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reasons = _reasons(l10n);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reportAppbarTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.contentTitle.isNotEmpty) ...[              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.colors.inputBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '"${widget.contentTitle}"',
                  style: TextStyle(color: context.colors.textSecondary, fontSize: 14),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 20),
            ],
            Text(
              l10n.reportSelectReason,
              style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...reasons.map((reason) => RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  title: Text(reason,
                      style: TextStyle(color: context.colors.textPrimary, fontSize: 14)),
                  value: reason,
                  groupValue: _selectedReason,
                  activeColor: context.colors.accent,
                  onChanged: (v) => setState(() => _selectedReason = v),
                )),
            const SizedBox(height: 20),
            Text(
              l10n.reportDetailTitle,
              style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descriptionCtrl,
              enabled: !_isSubmitting,
              maxLength: 500,
              maxLines: 4,
              style: TextStyle(color: context.colors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.reportDetailPlaceholder,
                hintStyle: TextStyle(color: context.colors.textDisabled, fontSize: 13),
                filled: true,
                fillColor: context.colors.inputBg,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                counterStyle: TextStyle(color: context.colors.textDisabled),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.reportFalseWarning,
              style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  disabledBackgroundColor: Colors.grey.shade800,
                ),
                child: _isSubmitting
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: context.colors.textPrimary, strokeWidth: 2),
                      )
                    : Text(l10n.reportSubmitLabel,
                        style: TextStyle(
                            color: context.colors.textPrimary, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
