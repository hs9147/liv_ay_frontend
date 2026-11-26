import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

/// 보석이 드는 그림·영상 생성 전에 소요 보석을 보여 주고 확인받는다.
/// 취소하거나 바깥을 누르면 false.
Future<bool> confirmMediaGen(
  BuildContext context, {
  required String cost,
  required String title,
}) async {
  final l10n = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.colors.dialogBg,
          title: Text(title, style: TextStyle(color: context.colors.textPrimary)),
          content: Text(
            l10n.gameMediaGenConfirmContent(cost),
            style: TextStyle(color: context.colors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel, style: TextStyle(color: context.colors.textTertiary)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.confirm),
            ),
          ],
        ),
      ) ??
      false;
}
