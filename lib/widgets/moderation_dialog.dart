import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

/// 모더레이션 차단 사유 카테고리를 사용자에게 안내하는 팝업.
Future<void> showModerationBlockedDialog(
  BuildContext context,
  List<dynamic> categories,
) {
  final l10n = AppLocalizations.of(context);
  final labels = categories
      .map((c) => moderationCategoryLabel(l10n, c.toString()))
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList();

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: ctx.colors.cardBg,
      title: Text(
        l10n.moderationBlockedTitle,
        style: TextStyle(color: ctx.colors.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.moderationBlockedDesc,
            style: TextStyle(color: ctx.colors.textSecondary, fontSize: 13),
          ),
          if (labels.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...labels.map(
              (label) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(Icons.error_outline,
                        size: 16, color: ctx.colors.error),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        color: ctx.colors.error,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.confirm,
              style: TextStyle(color: ctx.colors.accent)),
        ),
      ],
    ),
  );
}

String moderationCategoryLabel(AppLocalizations l10n, String category) {
  switch (category) {
    case 'profanity':
      return l10n.moderationCategoryProfanity;
    case 'personal_info':
      return l10n.moderationCategoryPersonalInfo;
    case 'copyright':
      return l10n.moderationCategoryCopyright;
    case 'sexual':
    case 'sexual_minors':
      return l10n.moderationCategorySexual;
    case 'violence':
      return l10n.moderationCategoryViolence;
    case 'politics':
      return l10n.moderationCategoryPolitics;
    case 'hate_harassment':
      return l10n.moderationCategoryHate;
    case 'self_harm':
      return l10n.moderationCategorySelfHarm;
    case 'crime':
      return l10n.moderationCategoryCrime;
    default:
      return '';
  }
}
