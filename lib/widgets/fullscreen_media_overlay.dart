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

  const FullscreenMediaOverlay({
    super.key,
    required this.url,
    this.thumbnailUrl = '',
    required this.isVideo,
    this.showApply = false,
    this.showPartyShare = false,
  });

  /// Displays the overlay and returns the user's choice.
  static Future<FullscreenMediaOverlayResult?> show({
    required BuildContext context,
    required String url,
    String thumbnailUrl = '',
    required bool isVideo,
    bool showApply = false,
    bool showPartyShare = false,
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
    // UI 언어를 따르는 문구를 await 전에 꺼낸다 — 비동기 뒤에 context를
    // 다시 만지지 않기 위해.
    final notice = AppLocalizations.of(context).aiNoticeStamp;
    setState(() => _isDownloading = true);
    try {
      if (kIsWeb) {
        final uri = Uri.tryParse(widget.url);
        if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        return;
      }

      final dir = await getTemporaryDirectory();
      final ext = widget.isVideo ? 'mp4' : 'webp';
      final filePath =
          '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await Dio().download(widget.url, filePath);

      await saveToGallery(filePath, isVideo: widget.isVideo, notice: notice);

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

  Future<void> _openVideo() async {
    final uri = Uri.tryParse(widget.url);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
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
                child: _previewUrl.isNotEmpty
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
                          widget.isVideo ? Icons.videocam : Icons.image,
                          size: 80,
                          color: context.colors.textDisabled,
                        ),
                      ),
              ),

              if (widget.isVideo)
                Center(
                  child: GestureDetector(
                    onTap: _openVideo,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: context.colors.scaffoldBg.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: context.colors.textTertiary, width: 2),
                      ),
                      child: Icon(Icons.play_arrow,
                          color: context.colors.textPrimary, size: 48),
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
                          label: Text(AppLocalizations.of(context).mediaDownloadButton),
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
