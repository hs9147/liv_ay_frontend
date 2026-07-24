import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

/// 모더레이션 차단 사유 카테고리를 사용자에게 안내하는 팝업.
/// categories는 [{"key": "sexual", "confidence": 85}, ...] 또는 레거시 ["sexual", ...] 형식.
Future<void> showModerationBlockedDialog(
  BuildContext context,
  List<dynamic> categories,
) {
  final l10n = AppLocalizations.of(context);
  final items = _parseCategoryItems(categories);
  final seen = <String>{};
  final unique = items.where((e) {
    final label = moderationCategoryLabel(l10n, e.key);
    if (label.isEmpty || seen.contains(label)) return false;
    seen.add(label);
    return true;
  }).toList();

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
          if (unique.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...unique.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(Icons.error_outline,
                        size: 16, color: ctx.colors.error),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${moderationCategoryLabel(l10n, item.key)} ${item.confidence}%',
                        style: TextStyle(
                          color: ctx.colors.error,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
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

class _CategoryItem {
  final String key;
  final int confidence;
  const _CategoryItem(this.key, this.confidence);
}

List<_CategoryItem> _parseCategoryItems(List<dynamic> categories) {
  return categories.map((c) {
    if (c is Map) {
      return _CategoryItem(
        (c['key'] ?? '').toString(),
        (c['confidence'] as num?)?.toInt() ?? 100,
      );
    }
    return _CategoryItem(c.toString(), 100);
  }).where((e) => e.key.isNotEmpty).toList();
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
