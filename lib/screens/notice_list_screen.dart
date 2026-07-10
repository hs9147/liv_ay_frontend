import 'package:flutter/material.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import 'notice_detail_screen.dart';

class NoticeListScreen extends StatefulWidget {
  const NoticeListScreen({super.key});

  @override
  State<NoticeListScreen> createState() => _NoticeListScreenState();
}

class _NoticeListScreenState extends State<NoticeListScreen> {
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  final int _limit = 100;

  @override
  void initState() {
    super.initState();
    _loadNotices();
  }

  Future<void> _loadNotices() async {
    setState(() => _loading = true);

    try {
      final res = await apiClient.getNotices(limit: _limit, offset: 0);
      final List<dynamic> items = res['items'] ?? [];
      
      setState(() {
        _items.addAll(items.cast<Map<String, dynamic>>());
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).noticeLoadError)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.scaffoldBg,
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).noticeListTitle),
        backgroundColor: context.colors.appBarBg,
      ),
      body: _items.isEmpty && !_loading
          ? Center(
              child: Text(
                AppLocalizations.of(context).noticeEmpty,
                style: TextStyle(color: context.colors.textDisabled),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16.0),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                final title = item['title'] as String? ?? '';
                final isPinned = item['is_pinned'] as bool? ?? false;
                final createdAtStr = item['created_at'] as String? ?? '';
                final thumbnailUrl = item['thumbnail_url'] as String?;

                String dateLabel = '';
                if (createdAtStr.isNotEmpty) {
                  try {
                    final parsed = DateTime.parse(createdAtStr);
                    dateLabel = '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}-${parsed.day.toString().padLeft(2, '0')}';
                  } catch (_) {}
                }

                return Card(
                  color: context.colors.cardBg,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: isPinned
                          ? context.colors.error.withValues(alpha: 0.5)
                          : context.colors.divider,
                      width: isPinned ? 1.5 : 1.0,
                    ),
                  ),
                  margin: const EdgeInsets.only(bottom: 12.0),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    title: Row(
                      children: [
                        if (isPinned) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: context.colors.error.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: context.colors.error),
                            ),
                            child: Text(
                              AppLocalizations.of(context).noticeImportantBadge,
                              style: TextStyle(
                                color: context.colors.error,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: context.colors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        dateLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.colors.textDisabled,
                        ),
                      ),
                    ),
                    trailing: thumbnailUrl != null && thumbnailUrl.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              thumbnailUrl,
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                            ),
                          )
                        : Icon(
                            Icons.arrow_forward_ios,
                            size: 14,
                            color: context.colors.textDisabled,
                          ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => NoticeDetailScreen(notice: item),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}
