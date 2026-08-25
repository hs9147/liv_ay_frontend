import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../services/media_export.dart';
import '../services/stamped_video.dart';
import '../services/web_media_export.dart';
import '../widgets/inline_video_player.dart';

class MediaLibraryScreen extends StatefulWidget {
  const MediaLibraryScreen({super.key});

  @override
  State<MediaLibraryScreen> createState() => _MediaLibraryScreenState();
}

class _MediaLibraryScreenState extends State<MediaLibraryScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _items = [];
  // 캐릭터 전신 이미지(id) → 짝지어진 클로즈업 미디어 항목.
  Map<String, Map<String, dynamic>> _closeupPairs = {};
  bool _isLoading = true;
  // 표식을 기다리는 동안 어느 카드가 도는 중인지. 영상은 수십 초 걸린다.
  final Set<String> _downloading = {};
  late final TabController _tabController;

  static const _tabTypes = ['', 'image', 'video', 'character', 'cover'];

  List<({String label, String type})> _tabsFor(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      (label: l10n.mediaTabAll, type: ''),
      (label: l10n.mediaTabImage, type: 'image'),
      (label: l10n.mediaTabVideo, type: 'video'),
      (label: l10n.mediaTabCharacter, type: 'character'),
      (label: l10n.mediaTabCover, type: 'cover'),
    ];
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabTypes.length, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) _loadMedia();
    });
    _loadMedia();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String get _selectedType => _tabTypes[_tabController.index];

  Future<void> _loadMedia() async {
    setState(() => _isLoading = true);
    try {
      final selectedType = _selectedType;
      final res = await apiClient.getMediaLibrary(
        type: selectedType.isEmpty ? null : selectedType,
      );
      var allItems = List<Map<String, dynamic>>.from(
          (res['items'] as List?) ?? []);
      // 캐릭터 탭에서는 클로즈업(버스트샷)도 함께 불러와 전신 이미지와 짝지어 표시한다.
      if (selectedType == 'character') {
        final closeupRes = await apiClient.getMediaLibrary(type: 'character_closeup');
        allItems = [
          ...allItems,
          ...List<Map<String, dynamic>>.from(
              (closeupRes['items'] as List?) ?? []),
        ];
      }
      final now = DateTime.now().toUtc();
      final filtered = allItems.where((item) {
        final url = item['url'] as String? ?? '';
        if (url.isEmpty) return false;
        final expiresAtStr = item['expires_at'] as String? ?? '';
        if (expiresAtStr.isEmpty) return true;
        try {
          return DateTime.parse(expiresAtStr).isAfter(now);
        } catch (_) {
          return true;
        }
      }).toList();

      // 클로즈업을 짝이 되는 전신 이미지에 붙이고, 짝지어진 클로즈업은 별도
      // 카드로 표시하지 않는다 (전신 카드의 대표 이미지로 사용).
      final fullBodyIds =
          filtered.where((it) => it['type'] == 'character').map((it) => it['id'] as String).toSet();
      final closeupPairs = <String, Map<String, dynamic>>{};
      for (final item in filtered) {
        if (item['type'] == 'character_closeup') {
          final pairedId = item['paired_media_id'] as String?;
          if (pairedId != null && fullBodyIds.contains(pairedId)) {
            closeupPairs[pairedId] = item;
          }
        }
      }
      final display = filtered.where((item) {
        if (item['type'] != 'character_closeup') return true;
        final pairedId = item['paired_media_id'] as String?;
        return pairedId == null || !closeupPairs.containsKey(pairedId);
      }).toList();

      setState(() {
        _items = display;
        _closeupPairs = closeupPairs;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).mediaLoadFailed)),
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
      final l10n = AppLocalizations.of(context);
      if (diff.isNegative) return l10n.mediaExpiryExpired;
      if (diff.inHours > 0) return '${diff.inHours}${l10n.mediaExpiryHoursLeft}';
      return '${diff.inMinutes}${l10n.mediaExpiryMinutesLeft}';
    } catch (_) {
      return '';
    }
  }

  Future<void> _downloadMedia(Map<String, dynamic> item) async {
    final url = item['url'] as String? ?? '';
    if (url.isEmpty) return;
    final isVideo = item['type'] == 'video';
    final id = item['id'] as String;
    if (_downloading.contains(id)) return;

    setState(() => _downloading.add(id));
    final messenger = ScaffoldMessenger.of(context);
    if (isVideo) {
      // 왜 기다리는지 말해 준다. 끝나면 아래에서 걷는다.
      messenger.showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).mediaStampPreparing),
        duration: const Duration(minutes: 3),
      ));
    }

    try {
      // 영상은 서버 워커가 구운 사본을 받는다. 준비될 때까지 기다린다 — 원본을
      // 대신 저장하면 표식 없는 파일이 나가고 사람은 성공했다고 믿는다.
      final source = isVideo
          ? await stampedVideoUrl(item['id'] as String)
          : url;

      if (kIsWeb) {
        // 영상은 서버가 이미 새긴 사본이라 주소를 그대로 열면 된다.
        // **이미지는 여기서 새긴다** — 주소를 열면 표식 없는 원본이 나간다.
        if (isVideo) {
          final uri = Uri.tryParse(source);
          if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        } else {
          await downloadStampedImage(source);
        }
        if (mounted) {
          messenger.hideCurrentSnackBar();
        }
        return;
      }

      final dir = await getTemporaryDirectory();
      final ext = isVideo ? 'mp4' : 'webp';
      final filePath = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await Dio().download(source, filePath);

      await saveToGallery(filePath, isVideo: isVideo);

      if (mounted) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).mediaSavedToGallery)),
        );
      }
      try {
        File(filePath).deleteSync();
      } catch (_) {}
    } catch (_) {
      if (mounted) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).mediaDownloadFailed)),
        );
      }
    } finally {
      // 기다림 안내를 남겨 두면 끝난 뒤에도 도는 것처럼 보인다.
      if (mounted) {
        setState(() => _downloading.remove(id));
      } else {
        _downloading.remove(id);
      }
    }
  }

  Future<void> _deleteMedia(Map<String, dynamic> item) async {
    final id = item['id'] as String? ?? '';
    final isVideo = item['type'] == 'video';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(AppLocalizations.of(context).mediaDeleteConfirmTitle,
            style: TextStyle(color: context.colors.textPrimary)),
        content: Text(
          isVideo ? AppLocalizations.of(context).mediaDeleteConfirmVideo : AppLocalizations.of(context).mediaDeleteConfirmImage,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(context).cancel,
                style: TextStyle(color: context.colors.textTertiary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context).delete,
                style: TextStyle(color: context.colors.error)),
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
                  res['message'] as String? ?? AppLocalizations.of(context).mediaDeleteSuccess)),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).mediaDeleteFailed;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _applyMedia(Map<String, dynamic> item) async {
    final id = item['id'] as String? ?? '';
    final type = item['type'] as String? ?? '';
    final typeLabel = type == 'cover' ? AppLocalizations.of(context).mediaApplyCover : AppLocalizations.of(context).mediaApplyCharacter;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(AppLocalizations.of(context).mediaApplyConfirm(typeLabel),
            style: TextStyle(color: context.colors.textPrimary)),
        content: Text(
          AppLocalizations.of(context).mediaApplyConfirm(typeLabel),
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(context).cancel,
                style: TextStyle(color: context.colors.textTertiary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context).mediaApplyButton),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await apiClient.applyMedia(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).mediaApplySuccess(typeLabel))),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).mediaApplyFailed;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  void _showMediaDetail(Map<String, dynamic> item) {
    final url = item['url'] as String? ?? '';
    final isVideo = item['type'] == 'video';
    final type = item['type'] as String? ?? '';
    final canApply = type == 'cover' || type == 'character';
    final pairedCloseup = type == 'character' ? _closeupPairs[item['id']] : null;
    final pairedUrl = pairedCloseup?['url'] as String? ?? '';

    Widget imageBox(String imgUrl, String? cacheKey) => CachedNetworkImage(
          imageUrl: imgUrl,
          cacheKey: cacheKey,
          height: 260,
          fit: BoxFit.contain,
          placeholder: (_, __) => SizedBox(
            height: 260,
            child: Center(
              child: CircularProgressIndicator(color: context.colors.textDisabled),
            ),
          ),
          errorWidget: (_, __, ___) => Icon(
              Icons.broken_image,
              size: 64,
              color: context.colors.textHint),
        );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        contentPadding: const EdgeInsets.all(12),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isVideo && url.isNotEmpty)
              pairedUrl.isNotEmpty
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Expanded(child: imageBox(url, item['id'] as String?)),
                        const SizedBox(width: 6),
                        Expanded(child: imageBox(pairedUrl, pairedCloseup!['id'] as String?)),
                      ],
                    )
                  : imageBox(url, item['id'] as String?)
            else if (isVideo && url.isNotEmpty)
              SizedBox(height: 220, child: InlineVideoPlayer(url: url))
            else
              Container(
                height: 200,
                color: context.colors.cardBgElevated,
                child: Center(
                  child: Icon(
                    isVideo ? Icons.videocam : Icons.image,
                    color: context.colors.info,
                    size: 64,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              children: [
                if (canApply)
                  TextButton.icon(
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: Text(AppLocalizations.of(context).mediaApplyButton),
                    style: TextButton.styleFrom(
                        foregroundColor: context.colors.accent),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _applyMedia(item);
                    },
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(AppLocalizations.of(context).mediaDetailCopyUrl),
                  style: TextButton.styleFrom(
                      foregroundColor: context.colors.info),
                  onPressed: () async {
                    await Clipboard.setData(
                        ClipboardData(text: url));
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(AppLocalizations.of(context).mediaUrlCopied)),
                      );
                    }
                  },
                ),
                TextButton.icon(
                  icon: const Icon(Icons.download, size: 16),
                  label: Text(AppLocalizations.of(context).mediaDetailDownload),
                  style: TextButton.styleFrom(
                      foregroundColor: context.colors.success),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _downloadMedia(item);
                  },
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(AppLocalizations.of(context).close,
                      style: TextStyle(color: context.colors.textTertiary)),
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
        title: Text(AppLocalizations.of(context).mediaAppbarTitle),
        backgroundColor: context.colors.appBarBg,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadMedia,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: context.colors.accent,
          labelColor: context.colors.textPrimary,
          unselectedLabelColor: context.colors.textDisabled,
          tabs: _tabsFor(context)
              .map((t) => Tab(text: t.label))
              .toList(),
        ),
      ),
      body: Stack(
        children: [
          _items.isEmpty && !_isLoading
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.photo_library_outlined,
                          size: 64, color: context.colors.textHint),
                      const SizedBox(height: 12),
                      Text(AppLocalizations.of(context).mediaEmptyStateTitle,
                          style: TextStyle(color: context.colors.textTertiary)),
                      const SizedBox(height: 4),
                      Text(AppLocalizations.of(context).mediaEmptyStateSubtitle,
                          style: TextStyle(
                              color: context.colors.textDisabled, fontSize: 12)),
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
          // 전체화면 로딩은 화면 중앙 원이 아니라 상단 로딩바로 통일한다.
          if (_isLoading)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: LinearProgressIndicator(
                  color: context.colors.accent,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMediaCard(Map<String, dynamic> item) {
    final url = item['url'] as String? ?? '';
    final isVideo = item['type'] == 'video';
    final type = item['type'] as String? ?? '';
    final canApply = type == 'cover' || type == 'character';
    final expiry = _formatExpiry(item);
    // 클로즈업이 있으면 대표(썸네일) 이미지로 사용, 없으면 전신 이미지 사용.
    final pairedCloseup = type == 'character' ? _closeupPairs[item['id']] : null;
    final thumbnailUrl = (pairedCloseup?['url'] as String?)?.isNotEmpty == true
        ? pairedCloseup!['url'] as String
        : url;
    final typeEmoji = switch (type) {
      'video' => '🎥',
      'character' => '👤',
      'cover' => '📖',
      _ => '🖼️',
    };

    return GestureDetector(
      onTap: () => _showMediaDetail(item),
      child: Container(
        decoration: BoxDecoration(
          color: context.colors.cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.colors.divider),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: isVideo
                  ? Container(
                      color: context.colors.cardBgElevated,
                      child: Icon(Icons.play_circle_outline,
                          color: context.colors.info, size: 48),
                    )
                  : CachedNetworkImage(
                      imageUrl: thumbnailUrl,
                      cacheKey: pairedCloseup != null
                          ? pairedCloseup['id'] as String?
                          : item['id'] as String?,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Center(
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: context.colors.textHint),
                      ),
                      errorWidget: (_, __, ___) => Icon(
                          Icons.broken_image,
                          color: context.colors.textHint,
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
                  typeEmoji,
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
                  if (canApply)
                    GestureDetector(
                      onTap: () => _applyMedia(item),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Icon(Icons.check_circle_outline,
                            color: context.colors.accent, size: 16),
                      ),
                    ),
                  if (canApply) const SizedBox(width: 4),
                  GestureDetector(
                    onTap: () => _downloadMedia(item),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: _downloading.contains(item['id'])
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: context.colors.success),
                            )
                          : Icon(Icons.download,
                              color: context.colors.success, size: 16),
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
                      child: Icon(Icons.delete_outline,
                          color: context.colors.error, size: 16),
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
