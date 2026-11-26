import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/chapter_label.dart';
import '../l10n/app_localizations.dart';

/// 시작 시점을 소제목 목록에서 고른다. 고르지 않고 닫으면 null.
Future<int?> pickChapter(BuildContext context, {required int current, required int chapters, required List<String> titles}) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.colors.cardBg,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.playStartChapter,
                style: TextStyle(color: ctx.colors.textPrimary, fontSize: 17, fontWeight: FontWeight.bold)),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: chapters,
              // 지금 고른 회가 보이게 그 근처부터
              controller: ScrollController(initialScrollOffset: ((current - 3).clamp(0, chapters) * 48).toDouble()),
              itemExtent: 48,
              itemBuilder: (_, i) => ListTile(
                dense: true,
                selected: i + 1 == current,
                selectedColor: ctx.colors.accent,
                title: Text(chapterLabel(l10n, i + 1, chapters, titles), maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: i + 1 == current ? const Icon(Icons.check, size: 18) : null,
                onTap: () => Navigator.pop(ctx, i + 1),
              ),
            ),
          ),
        ]),
      ),
    ),
  );
}
