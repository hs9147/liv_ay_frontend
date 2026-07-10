import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

class NoticeDetailScreen extends StatelessWidget {
  final Map<String, dynamic> notice;

  const NoticeDetailScreen({super.key, required this.notice});

  @override
  Widget build(BuildContext context) {
    final title = notice['title'] as String? ?? '';
    final content = notice['content'] as String? ?? '';
    final createdAtStr = notice['created_at'] as String? ?? '';
    final isPinned = notice['is_pinned'] as bool? ?? false;

    // YYYY-MM-DD 형식으로 변환
    String dateLabel = '';
    if (createdAtStr.isNotEmpty) {
      try {
        final parsed = DateTime.parse(createdAtStr);
        dateLabel = '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
      } catch (_) {
        dateLabel = createdAtStr;
      }
    }

    return Scaffold(
      backgroundColor: context.colors.scaffoldBg,
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).noticeTitle),
        backgroundColor: context.colors.appBarBg,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isPinned)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: context.colors.error.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: context.colors.error),
                ),
                child: Text(
                  AppLocalizations.of(context).noticeImportantNotice,
                  style: TextStyle(
                    color: context.colors.error,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: context.colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              dateLabel,
              style: TextStyle(
                fontSize: 12,
                color: context.colors.textDisabled,
              ),
            ),
            const Divider(height: 32, thickness: 1),
            ..._parseHtmlToWidgets(content, context),
          ],
        ),
      ),
    );
  }

  List<Widget> _parseHtmlToWidgets(String html, BuildContext context) {
    final List<Widget> widgets = [];
    final regExp = RegExp(r'''<img[^>]+src=["']([^"']+)["'][^>]*>''');

    int lastIndex = 0;
    for (final match in regExp.allMatches(html)) {
      final beforeText = html.substring(lastIndex, match.start);
      if (beforeText.trim().isNotEmpty) {
        final cleaned = _cleanHtmlTags(beforeText);
        if (cleaned.isNotEmpty) {
          widgets.add(Text(
            cleaned,
            style: TextStyle(
              fontSize: 14,
              color: context.colors.textPrimary,
              height: 1.6,
            ),
          ));
        }
      }

      final imgUrl = match.group(1);
      if (imgUrl != null) {
        widgets.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 12.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              imgUrl,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Container(
                  height: 200,
                  color: context.colors.cardBg,
                  child: const Center(child: CircularProgressIndicator()),
                );
              },
              errorBuilder: (context, error, stackTrace) => Container(
                height: 120,
                color: context.colors.cardBg,
                child: const Center(
                  child: Icon(Icons.broken_image, size: 40, color: Colors.grey),
                ),
              ),
            ),
          ),
        ));
      }
      lastIndex = match.end;
    }

    if (lastIndex < html.length) {
      final remainingText = html.substring(lastIndex);
      final cleaned = _cleanHtmlTags(remainingText);
      if (cleaned.isNotEmpty) {
        widgets.add(Text(
          cleaned,
          style: TextStyle(
            fontSize: 14,
            color: context.colors.textPrimary,
            height: 1.6,
          ),
        ));
      }
    }

    return widgets;
  }

  String _cleanHtmlTags(String html) {
    // HTML 줄바꿈 태그 변환 및 특수기호 복원 후 잔여 태그 일괄 제거
    String text = html
        .replaceAll(RegExp(r'</?(p|br|div|span|h[1-6])[^>]*>'), '\n')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
    
    // 남은 모든 태그(<...>) 제거
    text = text.replaceAll(RegExp(r'<[^>]*>'), '');
    
    // 다중 줄바꿈 정리
    text = text.replaceAll(RegExp(r'\n\s*\n+'), '\n\n');
    return text.trim();
  }
}
