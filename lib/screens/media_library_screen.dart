import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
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
      final now = DateTime.now().toUtc();
      final allItems = List<Map<String, dynamic>>.from(
          (res['items'] as List?) ?? []);
      setState(() {
        _items = allItems.where((item) {
          final expiresAtStr = item['expires_at'] as String? ?? '';
          if (expiresAtStr.isEmpty) return true;
          try {
            return DateTime.parse(expiresAtStr).isAfter(now);
          } catch (_) {
            return true;
          }
        }).toList();
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('미디어를 불러오지 못했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatExpiry(Map<String, dynamic> item) {
    final expiresAtStr = item['expires_at'] as String? ?? '';
    if (expiresAtStr.isEmpty) return '';
    try {
      final expiresAt = DateTime.parse(expiresAtStr);
      final diff = expiresAt.difference(DateTime.now().toUtc());
      if (diff.isNegative) return '만료됨';
      if (diff.inHours > 0) return '${diff.inHours}h 남음';
      return '${diff.inMinutes}m 남음';
    } catch (_) {
      return '';
    }
  }

  Future<void> _downloadMedia(Map<String, dynamic> item) async {
    final url = item['url'] as String? ?? '';
    if (url.isEmpty) return;
    final isVideo = item['type'] == 'video';

    if (kIsWeb) {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    try {
      final dir = await getTemporaryDirectory();
      final ext = isVideo ? 'mp4' : 'webp';
      final filePath = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await Dio().download(url, filePath);

      final result = await ImageGallerySaver.saveFile(filePath);
      final success = result is Map
          ? result['isSuccess'] == true
          : result == true;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(success ? '갤러리에 저장되었습니다.' : '저장에 실패했습니다.')),
        );
      }
      try {
        File(filePath).deleteSync();
      } catch (_) {}
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('다운로드에 실패했습니다.')),
        );
      }
    }
  }

  Future<void> _deleteMedia(Map<String, dynamic> item) async {
    final id = item['id'] as String? ?? '';
    final isVideo = item['type'] == 'video';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('미디어 삭제',
            style: TextStyle(color: Colors.white)),
        content: Text(
          '이 ${isVideo ? '영상' : '이미지'}를 삭제하시겠습니까?',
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
            child: const Text('삭제',
                style: TextStyle(color: Colors.redAccent)),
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
              CachedNetworkImage(
                imageUrl: url,
                cacheKey: item['id'] as String?,
                height: 300,
                fit: BoxFit.contain,
                placeholder: (_, __) => const SizedBox(
                  height: 300,
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white38),
                  ),
                ),
                errorWidget: (_, __, ___) => const Icon(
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
                TextButton.icon(
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text('저장'),
                  style: TextButton.styleFrom(
                      foregroundColor: Colors.greenAccent),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _downloadMedia(item);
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
    final expiry = _formatExpiry(item);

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
                  : CachedNetworkImage(
                      imageUrl: url,
                      cacheKey: item['id'] as String?,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => const Center(
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white24),
                      ),
                      errorWidget: (_, __, ___) => const Icon(
                          Icons.broken_image,
                          color: Colors.white24,
                          size: 48),
                    ),
            ),
            Positioned(
              top: 6,
              left: 6,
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
            if (expiry.isNotEmpty)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    expiry,
                    style: const TextStyle(
                        color: Colors.amber, fontSize: 9),
                  ),
                ),
              ),
            Positioned(
              bottom: 6,
              right: 6,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => _downloadMedia(item),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(Icons.download,
                          color: Colors.greenAccent, size: 16),
                    ),
                  ),
                  const SizedBox(width: 4),
                  GestureDetector(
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
