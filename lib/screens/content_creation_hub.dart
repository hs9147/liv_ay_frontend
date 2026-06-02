import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';
import '../widgets/common_app_bar_actions.dart';
import 'media_library_screen.dart';
import 'ugc_creation_screen.dart';

class ContentCreationHubScreen extends ConsumerStatefulWidget {
  const ContentCreationHubScreen({super.key});

  @override
  ConsumerState<ContentCreationHubScreen> createState() => _ContentCreationHubScreenState();
}

class _ContentCreationHubScreenState extends ConsumerState<ContentCreationHubScreen> {
  List<Map<String, dynamic>> _myWorks = [];
  bool _isLoading = false;
  bool _canCreateNew = true;
  int _slotUsed = 0;
  int _slotMax = 3;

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
        final at = a['updated_at']?.toString() ?? a['created_at']?.toString() ?? '';
        final bt = b['updated_at']?.toString() ?? b['created_at']?.toString() ?? '';
        return bt.compareTo(at);
      });

      final slotLimits = res['slot_limits'] as Map<String, dynamic>?;
      final canCreateNew = slotLimits?['can_create_new'] as bool? ?? true;
      final slotUsed = slotLimits?['used'] as int? ?? 0;
      final slotMax = slotLimits?['max'] as int? ?? 3;

      if (mounted) {
        setState(() {
          _myWorks = items;
          _canCreateNew = canCreateNew;
          _slotUsed = slotUsed;
          _slotMax = slotMax;
        });
      }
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

Future<void> _onNewContent() async {
    // 1. 작성 가능한 슬롯이 가득 찼는지 검사
    if (_slotUsed >= _slotMax) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E2C),
          title: const Text('작성 제한', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: const Text(
            '가능한 작성 슬롯이 가득 찼습니다.\n새로운 콘텐츠를 작성하려면 기존 콘텐츠를 삭제해주세요.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('확인', style: TextStyle(color: Colors.purpleAccent)),
            ),
          ],
        ),
      );
      return; // 슬롯이 꽉 찼으므로 진입 차단
    }

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UGCCreationScreen()),
    ).then((_) => _loadMyWorks());
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final isCreator = user.isCreator;

    return Scaffold(
      appBar: AppBar(
        title: const Text('창작 스튜디오'),
        backgroundColor: Colors.black,
        leadingWidth: 48,
        leading: Visibility(
          visible: false,
          child: IconButton(
            icon: const Icon(Icons.photo_library_outlined),
            tooltip: '미디어 보관함',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const MediaLibraryScreen())),
          ),
        ),
        actions: const [CommonAppBarActions()],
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
                onPressed: _canCreateNew ? _onNewContent : null,
              ),
            ),
          ),
          if (!_canCreateNew)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '작성 가능 콘텐츠 $_slotUsed/$_slotMax개 사용 중. 기존 콘텐츠를 삭제하면 새로 작성할 수 있습니다.',
                style: const TextStyle(color: Colors.white38, fontSize: 11),
                textAlign: TextAlign.center,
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
                          separatorBuilder: (context, index) =>
                              const Divider(color: Colors.white12),
                          itemBuilder: (ctx, i) {
                            final item = _myWorks[i];
                            final id = item['content_id'] as String? ??
                                item['id'] as String? ?? '';
                            final title = item['title'] as String? ?? id;
                            final isPublished = item['is_published'] as bool? ?? false;
                            final isRegistered = item['is_registered'] as bool? ?? false;
                            final evalScore = item['eval_score'] as int? ?? 0;
                            final status = item['status'] as String? ??
                                (isPublished ? 'published' : isRegistered ? 'registered' : 'saved');

                            final statusLabel = switch (status) {
                              'draft' => '임시저장',
                              'saved' => '저장됨',
                              'registered' => '작품등록',
                              'published' => '공개중',
                              _ => '확인필요',
                            };
                            final subtitleText = status == 'draft'
                                ? statusLabel
                                : '$statusLabel • 평가 $evalScore점';
                            final subtitleColor = switch (status) {
                              'draft' => Colors.amberAccent,
                              'saved' => Colors.white54,
                              'registered' => Colors.cyanAccent,
                              'published' => Colors.greenAccent,
                              _ => Colors.white54,
                            };

                            final leadingIcon = switch (status) {
                              'draft' => Icons.drive_file_rename_outline,
                              'registered' => Icons.lock_outline,
                              'published' => Icons.public,
                              _ => Icons.save_outlined,
                            };
                            final leadingColor = subtitleColor;

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: status == 'draft'
                                      ? Colors.amber.withValues(alpha: 0.12)
                                      : const Color(0xFF2A2A3E),
                                  borderRadius: BorderRadius.circular(8),
                                  border: status == 'draft'
                                      ? Border.all(
                                          color: Colors.amberAccent
                                              .withValues(alpha: 0.35))
                                      : null,
                                ),
                                child: Icon(leadingIcon, color: leadingColor),
                              ),
                              title: Text(title,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                subtitleText,
                                style: TextStyle(
                                  color: subtitleColor,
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
                                  } else if (action == 'duplicate') {
                                    _duplicateContent(context, id: id, title: title);
                                  } else if (action == 'delete') {
                                    _confirmAndDelete(context, id: id, title: title);
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (status == 'published')
                                    const PopupMenuItem(
                                      value: 'unpublish',
                                      child: Text('비공개 전환',
                                          style: TextStyle(
                                              color: Colors.white)),
                                    ),
                                  if (status == 'registered' && isCreator)
                                    const PopupMenuItem(
                                      value: 'publish',
                                      child: Text('공개하기',
                                          style: TextStyle(
                                              color: Colors.white)),
                                    ),
                                  if (status == 'registered')
                                    const PopupMenuItem(
                                      value: 'copy',
                                      child: Text('링크 복사',
                                          style: TextStyle(
                                              color: Colors.white)),
                                    ),
                                  const PopupMenuItem(
                                    value: 'duplicate',
                                    child: Text('복제하기',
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
                                  builder: (_) => UGCCreationScreen(contentId: id),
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

  Future<void> _duplicateContent(
    BuildContext context, {
    required String id,
    required String title,
  }) async {
    if (_slotUsed >= _slotMax) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E2C),
          title: const Text('복제 불가', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: Text(
            '슬롯이 가득 찼습니다. ($_slotUsed/$_slotMax)\n기존 콘텐츠를 삭제한 후 복제할 수 있습니다.',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('확인', style: TextStyle(color: Colors.purpleAccent)),
            ),
          ],
        ),
      );
      return;
    }

    try {
      await apiClient.duplicateContent(id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"$title" 복제가 완료되었습니다.')),
      );
      _loadMyWorks();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('복제에 실패했습니다.')),
        );
      }
    }
  }

void _confirmAndDelete(
    BuildContext context, {
    required String id,
    required String title,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('작품 삭제', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('"$title"을 삭제하시겠습니까?',
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            const Text(
              '⚠️ 이 콘텐츠에서 생성한 표지 이미지 및 캐릭터 이미지는 재사용이 불가하며, 보존 기한 이후 자동 삭제됩니다.',
              style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
            ),
          ],
        ),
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
    
    try {
      await apiClient.deleteContent(id);
      if (!context.mounted) return;
      
      // 1. 목록에서 즉시 제거하여 UI 갱신
      setState(() => _myWorks.removeWhere((w) => (w['content_id'] ?? w['id']) == id));
      
      if (mounted) {
        // 2. 화면 이동 없이 스낵바 알림만 표시
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('삭제되었습니다.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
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
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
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
      if (!context.mounted) return;
      if (mounted) {
        setState(() {
          final idx =
              _myWorks.indexWhere((w) => (w['content_id'] ?? w['id']) == id);
          if (idx != -1) {
            _myWorks[idx]['is_published'] = true;
            _myWorks[idx]['status'] = 'published';
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('공개되었습니다.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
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
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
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
      if (!context.mounted) return;
      if (mounted) {
        setState(() {
          final idx =
              _myWorks.indexWhere((w) => (w['content_id'] ?? w['id']) == id);
          if (idx != -1) {
            _myWorks[idx]['is_published'] = false;
            _myWorks[idx]['status'] = 'registered';
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('비공개로 전환되었습니다.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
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
