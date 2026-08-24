import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../core/app_colors.dart';

/// 영상을 **앱·웹 안에서** 재생한다 (총괄 확정 2026-08).
///
/// 전에는 스토리지 URL을 외부 앱에 넘겼다(`launchUrl`). 그러면 거기서 바로 저장할 수
/// 있어 **다운로드 경로를 아예 안 거치고**, 표식본을 받을 기회가 사라진다. 미리보기가
/// 안에 있어야 "다운로드할 때 도장"이 성립한다.
///
/// 미리보기는 **원본을 그대로 보여 준다.** 표식은 밖으로 나가는 사본에만 붙는다.
class InlineVideoPlayer extends StatefulWidget {
  const InlineVideoPlayer({super.key, required this.url});

  final String url;

  @override
  State<InlineVideoPlayer> createState() => _InlineVideoPlayerState();
}

class _InlineVideoPlayerState extends State<InlineVideoPlayer> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final uri = Uri.tryParse(widget.url);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      setState(() => _failed = true);
      return;
    }
    final controller = VideoPlayerController.networkUrl(uri);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
      await controller.play();
    } catch (_) {
      await controller.dispose();
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      // 밖으로 넘기지 않는다 — 못 트는 것과 다른 앱에 넘기는 것은 다르다.
      return Center(
        child: Icon(Icons.videocam_off,
            size: 64, color: context.colors.textDisabled),
      );
    }
    final controller = _controller;
    if (controller == null) {
      return Center(child: CircularProgressIndicator(color: context.colors.accent));
    }

    return GestureDetector(
      onTap: () => setState(() {
        controller.value.isPlaying ? controller.pause() : controller.play();
      }),
      child: Center(
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: Stack(
            alignment: Alignment.center,
            children: [
              VideoPlayer(controller),
              if (!controller.value.isPlaying)
                Icon(Icons.play_arrow,
                    size: 64, color: context.colors.textPrimary),
            ],
          ),
        ),
      ),
    );
  }
}
