import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_gallery_saver/image_gallery_saver.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class MediaFullscreenScreen extends StatefulWidget {
  final String url;
  final String? thumbnailUrl;
  final bool isVideo;

  const MediaFullscreenScreen({
    super.key,
    required this.url,
    this.thumbnailUrl,
    this.isVideo = false,
  });

  @override
  State<MediaFullscreenScreen> createState() => _MediaFullscreenScreenState();
}

class _MediaFullscreenScreenState extends State<MediaFullscreenScreen> {
  bool _downloading = false;

  Future<void> _download() async {
    if (_downloading || widget.url.isEmpty) return;
    setState(() => _downloading = true);

    if (kIsWeb) {
      final uri = Uri.tryParse(widget.url);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (mounted) setState(() => _downloading = false);
      return;
    }

    try {
      final dir = await getTemporaryDirectory();
      final ext = widget.isVideo ? 'mp4' : 'webp';
      final filePath =
          '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await Dio().download(widget.url, filePath);

      final result = await ImageGallerySaver.saveFile(filePath);
      final success =
          result is Map ? result['isSuccess'] == true : result == true;

      try {
        File(filePath).deleteSync();
      } catch (_) {}

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(success ? '갤러리에 저장되었습니다.' : '저장에 실패했습니다.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('다운로드에 실패했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _playVideo() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildContent(),
          if (widget.isVideo)
            Center(
              child: GestureDetector(
                onTap: _playVideo,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow,
                    color: Colors.white,
                    size: 44,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _OverlayIconButton(
                      icon: Icons.arrow_back,
                      onTap: () => Navigator.pop(context),
                    ),
                    _OverlayIconButton(
                      icon: _downloading
                          ? Icons.hourglass_empty
                          : Icons.download,
                      onTap: _downloading ? null : _download,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (widget.isVideo) {
      final thumb = widget.thumbnailUrl ?? '';
      if (thumb.isNotEmpty) {
        return Image.network(
          thumb,
          fit: BoxFit.contain,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : const Center(
                  child:
                      CircularProgressIndicator(color: Colors.white54),
                ),
          errorBuilder: (_, __, ___) => const _VideoPlaceholder(),
        );
      }
      return const _VideoPlaceholder();
    }

    if (widget.url.isEmpty) {
      return const Center(
        child: Icon(Icons.broken_image, color: Colors.white24, size: 80),
      );
    }

    return InteractiveViewer(
      child: Center(
        child: Image.network(
          widget.url,
          fit: BoxFit.contain,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : const Center(
                  child:
                      CircularProgressIndicator(color: Colors.white54),
                ),
          errorBuilder: (_, __, ___) => const Icon(
            Icons.broken_image,
            color: Colors.white24,
            size: 80,
          ),
        ),
      ),
    );
  }
}

class _VideoPlaceholder extends StatelessWidget {
  const _VideoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.videocam, color: Colors.cyanAccent, size: 72),
          SizedBox(height: 12),
          Text(
            '영상이 생성되었습니다.',
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _OverlayIconButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}
