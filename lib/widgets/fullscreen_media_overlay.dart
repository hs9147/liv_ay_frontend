import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Fullscreen overlay shown after image or video generation completes.
///
/// Returns `true` when the user taps Apply (UGC only), `null` on close.
class FullscreenMediaOverlay extends StatefulWidget {
  final String url;
  final String thumbnailUrl;
  final bool isVideo;
  final bool showApply;

  const FullscreenMediaOverlay({
    super.key,
    required this.url,
    this.thumbnailUrl = '',
    required this.isVideo,
    this.showApply = false,
  });

  /// Displays the overlay and returns the user's choice.
  static Future<bool?> show({
    required BuildContext context,
    required String url,
    String thumbnailUrl = '',
    required bool isVideo,
    bool showApply = false,
  }) {
    return showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (ctx, anim, _, child) =>
          FadeTransition(opacity: anim, child: child),
      pageBuilder: (ctx, _, __) => FullscreenMediaOverlay(
        url: url,
        thumbnailUrl: thumbnailUrl,
        isVideo: isVideo,
        showApply: showApply,
      ),
    );
  }

  @override
  State<FullscreenMediaOverlay> createState() => _FullscreenMediaOverlayState();
}

class _FullscreenMediaOverlayState extends State<FullscreenMediaOverlay> {
  bool _isDownloading = false;

  String get _previewUrl =>
      widget.isVideo ? widget.thumbnailUrl : widget.url;

  Future<void> _download() async {
    if (_isDownloading) return;
    setState(() => _isDownloading = true);
    try {
      if (kIsWeb) {
        final uri = Uri.tryParse(widget.url);
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        return;
      }

      final dir = await getTemporaryDirectory();
      final ext = widget.isVideo ? 'mp4' : 'webp';
      final filePath =
          '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await Dio().download(widget.url, filePath);

      if (widget.isVideo) {
        await Gal.putVideo(filePath, album: 'Liv_ay');
      } else {
        await Gal.putImage(filePath, album: 'Liv_ay');
      }

      try {
        File(filePath).deleteSync();
      } catch (_) {}

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('갤러리에 저장되었습니다.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('다운로드에 실패했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  Future<void> _openVideo() async {
    final uri = Uri.tryParse(widget.url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(null);
      },
      child: Material(
        color: Colors.black,
        child: SafeArea(
          child: Stack(
            children: [
              // Full-screen media preview
              Positioned.fill(
                child: _previewUrl.isNotEmpty
                    ? InteractiveViewer(
                        child: Center(
                          child: CachedNetworkImage(
                            imageUrl: _previewUrl,
                            fit: BoxFit.contain,
                            placeholder: (_, __) => const Center(
                              child: CircularProgressIndicator(
                                  color: Colors.purpleAccent),
                            ),
                            errorWidget: (_, __, ___) => const Center(
                              child: Icon(Icons.broken_image,
                                  size: 64, color: Colors.white24),
                            ),
                          ),
                        ),
                      )
                    : Center(
                        child: Icon(
                          widget.isVideo ? Icons.videocam : Icons.image,
                          size: 80,
                          color: Colors.white24,
                        ),
                      ),
              ),

              // Video: centered play button
              if (widget.isVideo)
                Center(
                  child: GestureDetector(
                    onTap: _openVideo,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white54, width: 2),
                      ),
                      child: const Icon(Icons.play_arrow,
                          color: Colors.white, size: 48),
                    ),
                  ),
                ),

              // Close button — top-right
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 26),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(8),
                  ),
                  onPressed: () => Navigator.of(context).pop(null),
                ),
              ),

              // Bottom action buttons
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.85),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.access_time,
                              size: 13, color: Colors.amberAccent),
                          SizedBox(width: 4),
                          Text(
                            '생성 후 24시간 이내 다운로드 및 조회 가능',
                            style: TextStyle(
                              color: Colors.amberAccent,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: _isDownloading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white70),
                                )
                              : const Icon(Icons.download_outlined, size: 18),
                          label: const Text('다운로드'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white38),
                            padding:
                                const EdgeInsets.symmetric(vertical: 13),
                          ),
                          onPressed: _isDownloading ? null : _download,
                        ),
                      ),
                      if (widget.showApply) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('적용'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.purpleAccent,
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: () =>
                                Navigator.of(context).pop(true),
                          ),
                        ),
                      ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
