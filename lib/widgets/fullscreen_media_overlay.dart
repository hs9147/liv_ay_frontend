import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../services/media_export.dart';
import '../services/stamped_video.dart';
import '../services/web_media_export.dart';
import 'inline_video_player.dart';

/// Fullscreen overlay shown after image or video generation completes.
///
/// Returns `true` when the user taps Apply (UGC only), `null` on close.
class FullscreenMediaOverlayResult {
  final bool? applied;
  final bool sharedToParty;
  const FullscreenMediaOverlayResult({this.applied, this.sharedToParty = false});
}

class FullscreenMediaOverlay extends StatefulWidget {
  final String url;
  final String thumbnailUrl;
  final bool isVideo;
  final bool showApply;
  final bool showPartyShare;

  /// 영상 표식본을 요청할 때 쓴다. 없으면 표식을 못 받으므로 **다운로드를 막는다** —
  /// 표식 없는 파일을 조용히 저장하는 쪽이 더 나쁘다.
  final String? mediaId;

  const FullscreenMediaOverlay({
    super.key,
    required this.url,
    this.thumbnailUrl = '',
    required this.isVideo,
    this.showApply = false,
    this.showPartyShare = false,
    this.mediaId,
  });

  /// Displays the overlay and returns the user's choice.
  static Future<FullscreenMediaOverlayResult?> show({
    required BuildContext context,
    required String url,
    String thumbnailUrl = '',
    required bool isVideo,
    bool showApply = false,
    bool showPartyShare = false,
    String? mediaId,
  }) {
    return showGeneralDialog<FullscreenMediaOverlayResult>(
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
        showPartyShare: showPartyShare,
        mediaId: mediaId,
      ),
    );
  }

  @override
  State<FullscreenMediaOverlay> createState() => _FullscreenMediaOverlayState();
}

class _FullscreenMediaOverlayState extends State<FullscreenMediaOverlay> {
  bool _isDownloading = false;
  bool _shareToParty = false;

  String get _previewUrl =>
      widget.isVideo ? widget.thumbnailUrl : widget.url;

  Future<void> _download() async {
    if (_isDownloading) return;
    // 영상은 표식본이 있어야 나간다. id가 없으면 요청할 수가 없으니 저장하지 않는다 —
    // 원본을 대신 저장하면 표식 없는 파일이 나가고 사람은 성공했다고 믿는다.
    //
    // 지금 영상 호출부 둘은 생성 응답의 `media_id`를 넘기므로 여기 걸릴 일은 없다.
    // 안 걸리는 대신 **`!`로 터지는 것보다 뜻이 분명하다** — 다음에 id 없이 부르는
    // 자리가 생겨도 원본이 조용히 나가지는 않는다.
    if (widget.isVideo && (widget.mediaId ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).mediaDownloadFailed)),
      );
      return;
    }
    setState(() => _isDownloading = true);
    try {
      // 영상은 서버 워커가 구운 사본을 받는다. 준비될 때까지 기다린다.
      final source = widget.isVideo
          ? await stampedVideoUrl(widget.mediaId!)
          : widget.url;

      if (kIsWeb) {
        // 영상은 서버가 이미 새긴 사본이라 주소를 그대로 열면 된다.
        // **이미지는 여기서 새긴다** — 주소를 열면 표식 없는 원본이 나간다.
        if (widget.isVideo) {
          final uri = Uri.tryParse(source);
          if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        } else {
          await downloadStampedImage(source);
        }
        return;
      }

      final dir = await getTemporaryDirectory();
      final ext = widget.isVideo ? 'mp4' : 'webp';
      final filePath =
          '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await Dio().download(source, filePath);

      await saveToGallery(filePath, isVideo: widget.isVideo);

      try {
        File(filePath).deleteSync();
      } catch (_) {}

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).mediaSavedToGallery)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).mediaDownloadFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(
            FullscreenMediaOverlayResult(sharedToParty: _shareToParty),
          );
        }
      },
      child: Material(
        color: context.colors.scaffoldBg,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: widget.isVideo
                    ? InlineVideoPlayer(url: widget.url)
                    : _previewUrl.isNotEmpty
                    ? InteractiveViewer(
                        child: Center(
                          child: CachedNetworkImage(
                            imageUrl: _previewUrl,
                            fit: BoxFit.contain,
                            placeholder: (_, __) => Center(
                              child: CircularProgressIndicator(
                                  color: context.colors.accent),
                            ),
                            errorWidget: (_, __, ___) => Center(
                              child: Icon(Icons.broken_image,
                                  size: 64, color: context.colors.textDisabled),
                            ),
                          ),
                        ),
                      )
                        : Center(
                            child: Icon(
                              Icons.image,
                              size: 80,
                              color: context.colors.textDisabled,
                            ),
                          ),
              ),

              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  icon: Icon(Icons.close, color: context.colors.textPrimary, size: 26),
                  style: IconButton.styleFrom(
                    backgroundColor: context.colors.scaffoldBg.withValues(alpha: 0.54),
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(8),
                  ),
                  onPressed: () => Navigator.of(context).pop(
                    FullscreenMediaOverlayResult(sharedToParty: _shareToParty),
                  ),
                ),
              ),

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
                        context.colors.scaffoldBg.withValues(alpha: 0.85),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.access_time,
                              size: 13, color: context.colors.warning),
                          const SizedBox(width: 4),
                          Text(
                            AppLocalizations.of(context).mediaAvailability24h,
                            style: TextStyle(
                              color: context.colors.warning,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      if (widget.showPartyShare) ...[
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => setState(() => _shareToParty = !_shareToParty),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: Checkbox(
                                  value: _shareToParty,
                                  onChanged: (v) => setState(() => _shareToParty = v ?? false),
                                  activeColor: context.colors.accent,
                                  side: BorderSide(color: context.colors.textTertiary),
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                AppLocalizations.of(context).mediaPartyShare,
                                style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: _isDownloading
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: context.colors.textSecondary),
                                )
                              : const Icon(Icons.download_outlined, size: 18),
                          label: Text(downloadLabel(
                            AppLocalizations.of(context),
                            downloading: _isDownloading,
                            isVideo: widget.isVideo,
                          )),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: context.colors.textPrimary,
                            side: BorderSide(color: context.colors.textDisabled),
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
                            label: Text(AppLocalizations.of(context).mediaApplyButton),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: context.colors.accent,
                              foregroundColor: context.colors.textPrimary,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: () => Navigator.of(context).pop(
                              FullscreenMediaOverlayResult(
                                applied: true,
                                sharedToParty: _shareToParty,
                              ),
                            ),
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

/// 다운로드 버튼 글자.
///
/// 영상은 워커가 구울 때까지 기다린다(수십 초). 도는 동그라미만 두면 멈춘 줄 알고
/// 다시 누르거나 나가 버리므로, **왜 기다리는지 글자로 말한다.** 이미지는 기기에서
/// 바로 새기니 기다릴 것이 없다.
String downloadLabel(
  AppLocalizations l10n, {
  required bool downloading,
  required bool isVideo,
}) =>
    downloading && isVideo ? l10n.mediaStampPreparing : l10n.mediaDownloadButton;
