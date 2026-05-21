import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';
import 'ugc_creation_screen.dart';

class ContentCreationHubScreen extends ConsumerStatefulWidget {
  const ContentCreationHubScreen({super.key});

  @override
  ConsumerState<ContentCreationHubScreen> createState() => _ContentCreationHubScreenState();
}

class _ContentCreationHubScreenState extends ConsumerState<ContentCreationHubScreen> {
  List<Map<String, dynamic>> _myWorks = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadMyWorks();
  }

  Future<void> _loadMyWorks() async {
    setState(() => _isLoading = true);
    try {
      final res = await apiClient.getMyContents();
      final items = List<Map<String, dynamic>>.from(res['items'] ?? []);
      items.sort((a, b) {
        final at = a['created_at']?.toString() ?? '';
        final bt = b['created_at']?.toString() ?? '';
        return bt.compareTo(at);
      });
      if (mounted) setState(() => _myWorks = items);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('작품 목록을 불러오지 못했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('창작 스튜디오'),
        backgroundColor: Colors.black,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text('새로 작성하기',
                    style: TextStyle(color: Colors.white, fontSize: 16)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purpleAccent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const UGCCreationScreen()),
                ).then((_) => _loadMyWorks()),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('나의 작품',
                  style: TextStyle(
                      color: Colors.white54,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: Colors.purpleAccent,
              backgroundColor: const Color(0xFF1E1E1E),
              onRefresh: _loadMyWorks,
              child: _isLoading && _myWorks.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: Colors.purpleAccent))
                  : _myWorks.isEmpty
                      ? ListView(
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.cyan.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                      border:
                                          Border.all(color: Colors.cyanAccent),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.stars,
                                            color: Colors.cyanAccent),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '첫 콘텐츠 게시 시 100코인,\n90점 달성 시 추가 200코인을 지급합니다.',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  const Icon(Icons.create,
                                      size: 64, color: Colors.white24),
                                  const SizedBox(height: 12),
                                  const Text('아직 작성한 작품이 없습니다.',
                                      style:
                                          TextStyle(color: Colors.white54)),
                                  const SizedBox(height: 4),
                                  const Text(
                                      '새로 작성하기로 첫 번째 작품을 만들어 보세요!',
                                      style: TextStyle(
                                        color: Colors.white38,
                                        fontSize: 12,
                                      )),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          itemCount: _myWorks.length,
                          separatorBuilder: (_, __) =>
                              const Divider(color: Colors.white12),
                          itemBuilder: (ctx, i) {
                            final item = _myWorks[i];
                            final id = item['content_id'] as String? ??
                                item['id'] as String? ??
                                '';
                            final title =
                                item['title'] as String? ?? id;
                            final isPublished =
                                item['is_published'] as bool? ?? false;
                            final isLinkShareable =
                                item['is_link_shareable'] as bool? ?? false;
                            final evalScore =
                                item['eval_score'] as int? ?? 0;
                            final isCreator =
                                ref.read(userProvider).isCreator;

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2A2A3E),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  isPublished
                                      ? Icons.check_circle_outline
                                      : Icons.edit_outlined,
                                  color: isPublished
                                      ? Colors.greenAccent
                                      : Colors.white38,
                                ),
                              ),
                              title: Text(title,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                isPublished
                                    ? '게시됨 • 평가 $evalScore점'
                                    : isLinkShareable
                                        ? '비공개 • 평가 $evalScore점'
                                        : '초안',
                                style: TextStyle(
                                  color: isPublished
                                      ? Colors.greenAccent
                                      : isLinkShareable
                                          ? Colors.white54
                                          : Colors.orangeAccent,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert,
                                    color: Colors.white54),
                                color: const Color(0xFF2A2A3E),
                                onSelected: (action) {
                                  if (action == 'unpublish') {
                                    _confirmUnpublish(context, id, title);
                                  } else if (action == 'publish') {
                                    _confirmPublish(context, id, title);
                                  } else if (action == 'copy') {
                                    _copyLink(context, id);
                                  } else if (action == 'delete') {
                                    _confirmDelete(context, id, title);
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (isPublished)
                                    const PopupMenuItem(
                                      value: 'unpublish',
                                      child: Text('비공개하기',
                                          style: TextStyle(
                                              color: Colors.white)),
                                    ),
                                  if (!isPublished && isCreator)
                                    const PopupMenuItem(
                                      value: 'publish',
                                      child: Text('공개하기',
                                          style: TextStyle(
                                              color: Colors.white)),
                                    ),
                                  const PopupMenuItem(
                                    value: 'copy',
                                    child: Text('링크 복사',
                                        style: TextStyle(
                                            color: Colors.white)),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('삭제하기',
                                        style: TextStyle(
                                            color: Colors.redAccent)),
                                  ),
                                ],
                              ),
                              onTap: () => Navigator.push(
                                ctx,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      UGCCreationScreen(contentId: id),
                                ),
                              ).then((_) => _loadMyWorks()),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(
      BuildContext context, String id, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('작품 삭제',
            style: TextStyle(color: Colors.white)),
        content: Text('"$title"을 삭제하시겠습니까?',
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제',
                style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await apiClient.deleteContent(id);
      if (mounted) {
        setState(() => _myWorks
            .removeWhere((w) => (w['content_id'] ?? w['id']) == id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('삭제되었습니다.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('삭제에 실패했습니다.')),
        );
      }
    }
  }

  Future<void> _confirmPublish(
      BuildContext context, String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('공개하기', style: TextStyle(color: Colors.white)),
        content: Text('"$title"을 공개하시겠습니까?',
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('공개',
                style: TextStyle(color: Colors.purpleAccent)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await apiClient.publishContent(id);
      if (mounted) {
        setState(() {
          final idx =
              _myWorks.indexWhere((w) => (w['content_id'] ?? w['id']) == id);
          if (idx != -1) _myWorks[idx]['is_published'] = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('공개되었습니다.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('공개에 실패했습니다.')),
        );
      }
    }
  }

  Future<void> _confirmUnpublish(
      BuildContext context, String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('비공개하기', style: TextStyle(color: Colors.white)),
        content: Text('"$title"을 비공개로 전환하시겠습니까?',
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child:
                const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('비공개',
                style: TextStyle(color: Colors.orangeAccent)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await apiClient.unpublishContent(id);
      if (mounted) {
        setState(() {
          final idx =
              _myWorks.indexWhere((w) => (w['content_id'] ?? w['id']) == id);
          if (idx != -1) _myWorks[idx]['is_published'] = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('비공개로 전환되었습니다.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('비공개 전환에 실패했습니다.')),
        );
      }
    }
  }

  void _copyLink(BuildContext context, String id) {
    Clipboard.setData(ClipboardData(text: 'https://liv-ay.com/play/$id'));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('복사되었습니다.')),
    );
  }
}
