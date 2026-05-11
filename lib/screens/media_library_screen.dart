import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';

class MediaLibraryScreen extends StatefulWidget {
  const MediaLibraryScreen({super.key});

  @override
  State<MediaLibraryScreen> createState() => _MediaLibraryScreenState();
}

class _MediaLibraryScreenState extends State<MediaLibraryScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMedia();
  }

  Future<void> _loadMedia() async {
    setState(() => _isLoading = true);
    try {
      final res = await apiClient.getMediaLibrary();
      setState(() {
        _items = List<Map<String, dynamic>>.from(
            (res['items'] as List?) ?? []);
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('미디어를 불러오지 못했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteMedia(Map<String, dynamic> item) async {
    final id = item['id'] as String? ?? '';
    final isVideo = item['type'] == 'video';
    final refundGems = isVideo ? 2 : 1;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('미디어 삭제',
            style: TextStyle(color: Colors.white)),
        content: Text(
          '이 ${isVideo ? '영상' : '이미지'}를 삭제하시겠습니까?\n$refundGems보석이 환불됩니다.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소',
                style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('삭제 (+${refundGems}💎)',
                style: const TextStyle(color: Colors.cyanAccent)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final res = await apiClient.deleteMedia(id);
      setState(() => _items.removeWhere((i) => i['id'] == id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  res['message'] as String? ?? '삭제되었습니다.')),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '삭제에 실패했습니다.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  void _showMediaDetail(Map<String, dynamic> item) {
    final url = item['url'] as String? ?? '';
    final isVideo = item['type'] == 'video';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        contentPadding: const EdgeInsets.all(12),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isVideo && url.isNotEmpty)
              Image.network(
                url,
                height: 300,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image,
                    size: 64,
                    color: Colors.white24),
              )
            else
              Container(
                height: 200,
                color: const Color(0xFF2A2A3E),
                child: Center(
                  child: Icon(
                    isVideo ? Icons.videocam : Icons.image,
                    color: Colors.cyanAccent,
                    size: 64,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('URL 복사'),
                  style: TextButton.styleFrom(
                      foregroundColor: Colors.cyanAccent),
                  onPressed: () async {
                    await Clipboard.setData(
                        ClipboardData(text: url));
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('URL이 복사되었습니다.')),
                      );
                    }
                  },
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('닫기',
                      style: TextStyle(color: Colors.white54)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('미디어 보관함'),
        backgroundColor: Colors.black,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadMedia,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                  color: Colors.purpleAccent))
          : _items.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.photo_library_outlined,
                          size: 64, color: Colors.white24),
                      SizedBox(height: 12),
                      Text('생성된 미디어가 없습니다.',
                          style: TextStyle(color: Colors.white54)),
                      SizedBox(height: 4),
                      Text('게임 플레이 중 이미지/영상을 생성해 보세요.',
                          style: TextStyle(
                              color: Colors.white38, fontSize: 12)),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: _items.length,
                  itemBuilder: (ctx, i) =>
                      _buildMediaCard(_items[i]),
                ),
    );
  }

  Widget _buildMediaCard(Map<String, dynamic> item) {
    final url = item['url'] as String? ?? '';
    final isVideo = item['type'] == 'video';

    return GestureDetector(
      onTap: () => _showMediaDetail(item),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E2C),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: isVideo
                  ? Container(
                      color: const Color(0xFF2A2A3E),
                      child: const Icon(Icons.play_circle_outline,
                          color: Colors.cyanAccent, size: 48),
                    )
                  : Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image,
                          color: Colors.white24,
                          size: 48),
                    ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isVideo ? '🎥' : '🖼️',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
            Positioned(
              bottom: 6,
              right: 6,
              child: GestureDetector(
                onTap: () => _deleteMedia(item),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(Icons.delete_outline,
                      color: Colors.redAccent, size: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
