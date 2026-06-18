import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

class MediaLibraryScreen extends StatefulWidget {
  const MediaLibraryScreen({super.key});

  @override
  State<MediaLibraryScreen> createState() => _MediaLibraryScreenState();
}

class _MediaLibraryScreenState extends State<MediaLibraryScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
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
      final res = await apiClient.getMediaLibrary(
        type: _selectedType.isEmpty ? null : _selectedType,
      );
      final now = DateTime.now().toUtc();
      final allItems = List<Map<String, dynamic>>.from(
          (res['items'] as List?) ?? []);
      setState(() {
        _items = allItems.where((item) {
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

      if (isVideo) {
        await Gal.putVideo(filePath, album: 'Liv_ay');
      } else {
        await Gal.putImage(filePath, album: 'Liv_ay');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).mediaSavedToGallery)),
        );
      }
      try {
        File(filePath).deleteSync();
      } catch (_) {}
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).mediaDownloadFailed)),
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
                  res['message'] as String? ?? AppLocalizations.of(context).mediaDeleteSuccess)),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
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
          ? (e.error as ApiException).message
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

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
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
                    child: CircularProgressIndicator(color: context.colors.textDisabled),
                  ),
                ),
                errorWidget: (_, __, ___) => Icon(
                    Icons.broken_image,
                    size: 64,
                    color: context.colors.textHint),
              )
            else
              Container(
                height: 200,
                color: context.colors.cardBgElevated,
                child: Center(
                  child: Icon(
                    isVideo ? Icons.videocam : Icons.image,
                    color: Colors.cyanAccent,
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
                if (isVideo)
                  TextButton.icon(
                    icon: const Icon(Icons.play_arrow, size: 16),
                    label: Text(AppLocalizations.of(context).mediaDetailOpenVideo),
                    style: TextButton.styleFrom(
                        foregroundColor: Colors.cyanAccent),
                    onPressed: () async {
                      final uri = Uri.tryParse(url);
                      if (uri != null) {
                        await launchUrl(uri,
                            mode: LaunchMode.externalApplication);
                      }
                    },
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: Text(AppLocalizations.of(context).mediaDetailCopyUrl),
                  style: TextButton.styleFrom(
                      foregroundColor: Colors.cyanAccent),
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
                      foregroundColor: Colors.greenAccent),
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
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                  color: context.colors.accent))
          : _items.isEmpty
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
    );
  }

  Widget _buildMediaCard(Map<String, dynamic> item) {
    final url = item['url'] as String? ?? '';
    final isVideo = item['type'] == 'video';
    final type = item['type'] as String? ?? '';
    final canApply = type == 'cover' || type == 'character';
    final expiry = _formatExpiry(item);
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
                      child: const Icon(Icons.play_circle_outline,
                          color: Colors.cyanAccent, size: 48),
                    )
                  : CachedNetworkImage(
                      imageUrl: url,
                      cacheKey: item['id'] as String?,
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
                        child: const Icon(Icons.check_circle_outline,
                            color: Colors.purpleAccent, size: 16),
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
