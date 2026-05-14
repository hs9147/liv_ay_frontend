import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../core/api_client.dart';
import 'ugc_creation_screen.dart';

class ContentCreationHubScreen extends StatelessWidget {
  const ContentCreationHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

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
                ),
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
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('contents_public')
                  .where('author_uid', isEqualTo: uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator(
                          color: Colors.purpleAccent));
                }
                if (snapshot.hasError) {
                  return const Center(
                      child: Text('오류가 발생했습니다.',
                          style: TextStyle(color: Colors.white70)));
                }
                final docs = List.of(snapshot.data?.docs ?? []);
                // Client-side sort by created_at descending
                docs.sort((a, b) {
                  final at = (a.data() as Map)['created_at'];
                  final bt = (b.data() as Map)['created_at'];
                  if (at == null && bt == null) return 0;
                  if (at == null) return 1;
                  if (bt == null) return -1;
                  return (bt as Timestamp).compareTo(at as Timestamp);
                });

                if (docs.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.cyan.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.cyanAccent),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.stars, color: Colors.cyanAccent),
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

                          const Icon(
                            Icons.create,
                            size: 64,
                            color: Colors.white24,
                          ),

                          const SizedBox(height: 12),

                          const Text(
                            '아직 작성한 작품이 없습니다.',
                            style: TextStyle(color: Colors.white54),
                          ),

                          const SizedBox(height: 4),

                          const Text(
                            '새로 작성하기로 첫 번째 작품을 만들어 보세요!',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) =>
                      const Divider(color: Colors.white12),
                  itemBuilder: (ctx, i) {
                    final data =
                        docs[i].data() as Map<String, dynamic>;
                    final id = docs[i].id;
                    final title = data['title'] as String? ?? id;
                    final isPublished =
                        data['is_published'] as bool? ?? false;
                    final evalScore =
                        data['eval_score'] as int? ?? 0;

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
                            : '초안',
                        style: TextStyle(
                          color: isPublished
                              ? Colors.greenAccent
                              : Colors.orangeAccent,
                          fontSize: 12,
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.redAccent),
                        onPressed: () =>
                            _confirmDelete(ctx, id, title),
                      ),
                      onTap: () => Navigator.push(
                        ctx,
                        MaterialPageRoute(
                          builder: (_) =>
                              UGCCreationScreen(contentId: id),
                        ),
                      ),
                    );
                  },
                );
              },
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
      if (context.mounted) {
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
}
