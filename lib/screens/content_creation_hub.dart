import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import 'ugc_creation_screen.dart';

class ContentCreationHubScreen extends StatefulWidget {
  const ContentCreationHubScreen({super.key});

  @override
  State<ContentCreationHubScreen> createState() => _ContentCreationHubScreenState();
}

class _ContentCreationHubScreenState extends State<ContentCreationHubScreen> {
  List<Map<String, dynamic>> _myWorks = [];
  bool _isLoading = false;
  String? _localDraftTitle;  // SharedPreferences 로컬 임시저장 제목 (backend 미업로드)

  @override
  void initState() {
    super.initState();
    _loadMyWorks();
  }

  Future<void> _loadMyWorks() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        apiClient.getMyContents(),
        SharedPreferences.getInstance(),
      ]);
      final res = results[0] as Map<String, dynamic>;
      final prefs = results[1] as SharedPreferences;

      final items = List<Map<String, dynamic>>.from(res['items'] ?? []);
      items.sort((a, b) {
        final at = a['updated_at']?.toString() ?? a['created_at']?.toString() ?? '';
        final bt = b['updated_at']?.toString() ?? b['created_at']?.toString() ?? '';
        return bt.compareTo(at);
      });

      // 백엔드에 올라가지 않은 순수 로컬 임시저장만 표시
      // (content_id 또는 save_slot_id가 있으면 이미 목록에 포함됨)
      final draftTitle = prefs.getString('ugc_draft_title') ?? '';
      final draftContentId = prefs.getString('ugc_draft_content_id') ?? '';
      final draftSlotId = prefs.getString('ugc_draft_save_slot_id') ?? '';
      final localDraft = draftTitle.isNotEmpty && draftContentId.isEmpty && draftSlotId.isEmpty
          ? draftTitle
          : null;

      if (mounted) setState(() {
        _myWorks = items;
        _localDraftTitle = localDraft;
      });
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

  Future<void> _deleteLocalDraft() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('임시저장 삭제', style: TextStyle(color: Colors.white)),
        content: Text('"$_localDraftTitle" 임시저장을 삭제하시겠습니까?',
            style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final prefs = await SharedPreferences.getInstance();
    for (final key in [
      'ugc_draft_title', 'ugc_draft_synopsis', 'ugc_draft_context',
      'ugc_draft_content_id', 'ugc_draft_characters', 'ugc_draft_relationships',
      'ugc_draft_events', 'ugc_draft_save_slot_id',
    ]) {
      await prefs.remove(key);
    }
    if (mounted) setState(() => _localDraftTitle = null);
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
                  : (_myWorks.isEmpty && _localDraftTitle == null)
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
                          itemCount: _myWorks.length + (_localDraftTitle != null ? 1 : 0),
                          separatorBuilder: (_, __) =>
                              const Divider(color: Colors.white12),
                          itemBuilder: (ctx, i) {
                            // 로컬 임시저장 항목 (최상단)
                            if (_localDraftTitle != null && i == 0) {
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: Colors.amberAccent.withValues(alpha: 0.4)),
                                  ),
                                  child: const Icon(Icons.drive_file_rename_outline,
                                      color: Colors.amberAccent),
                                ),
                                title: Text(_localDraftTitle!,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold)),
                                subtitle: const Text('기기 임시저장',
                                    style: TextStyle(
                                        color: Colors.amberAccent, fontSize: 12)),
                                trailing: IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent),
                                  onPressed: _deleteLocalDraft,
                                ),
                                onTap: () => Navigator.push(
                                  ctx,
                                  MaterialPageRoute(
                                      builder: (_) => const UGCCreationScreen()),
                                ).then((_) => _loadMyWorks()),
                              );
                            }

                            final idx = _localDraftTitle != null ? i - 1 : i;
                            final item = _myWorks[idx];
                            final itemType = item['item_type'] as String? ?? 'content';
                            final id = item['id'] as String? ??
                                item['content_id'] as String? ?? '';
                            final title = item['title'] as String? ?? id;
                            final isPublished = item['is_published'] as bool? ?? false;
                            final evalScore = item['eval_score'] as int? ?? 0;
                            final isDraftSlot = itemType == 'draft_slot';

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: isDraftSlot
                                      ? Colors.amber.withValues(alpha: 0.12)
                                      : const Color(0xFF2A2A3E),
                                  borderRadius: BorderRadius.circular(8),
                                  border: isDraftSlot
                                      ? Border.all(
                                          color: Colors.amberAccent
                                              .withValues(alpha: 0.35))
                                      : null,
                                ),
                                child: Icon(
                                  isDraftSlot
                                      ? Icons.drive_file_rename_outline
                                      : isPublished
                                          ? Icons.check_circle_outline
                                          : Icons.edit_outlined,
                                  color: isDraftSlot
                                      ? Colors.amberAccent
                                      : isPublished
                                          ? Colors.greenAccent
                                          : Colors.white38,
                                ),
                              ),
                              title: Text(title,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                isDraftSlot
                                    ? '임시저장'
                                    : isPublished
                                        ? '게시됨 • 평가 $evalScore점'
                                        : '초안',
                                style: TextStyle(
                                  color: isDraftSlot
                                      ? Colors.amberAccent
                                      : isPublished
                                          ? Colors.greenAccent
                                          : Colors.orangeAccent,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.redAccent),
                                onPressed: () => isDraftSlot
                                    ? _confirmDeleteSlot(ctx, id, title)
                                    : _confirmDelete(ctx, id, title),
                              ),
                              onTap: () => Navigator.push(
                                ctx,
                                MaterialPageRoute(
                                  builder: (_) => isDraftSlot
                                      ? UGCCreationScreen(saveSlotId: id)
                                      : UGCCreationScreen(contentId: id),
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

  void _confirmDeleteSlot(
      BuildContext context, String id, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('임시저장 삭제',
            style: TextStyle(color: Colors.white)),
        content: Text('"$title" 임시저장을 삭제하시겠습니까?',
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
      await apiClient.deleteDraftSlot(id);
      if (mounted) {
        setState(() => _myWorks.removeWhere((w) => w['id'] == id));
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
}
