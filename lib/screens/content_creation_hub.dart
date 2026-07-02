import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../services/deep_link_service.dart';
import '../widgets/common_app_bar_actions.dart';
import 'ugc_creation_screen.dart';
import '../core/app_colors.dart';

class ContentCreationHubScreen extends ConsumerStatefulWidget {
  const ContentCreationHubScreen({super.key});

  @override
  ConsumerState<ContentCreationHubScreen> createState() => _ContentCreationHubScreenState();
}

class _ContentCreationHubScreenState extends ConsumerState<ContentCreationHubScreen> {
  List<Map<String, dynamic>> _myWorks = [];
  bool _isLoading = false;
  bool _canCreateNew = true;
  int _slotUsed = 0;
  int _slotMax = 3;

  @override
  void initState() {
    super.initState();
    _loadMyWorks();
  }

  Future<void> _loadMyWorks() async {
    setState(() => _isLoading = true);
    try {
      final res = await apiClient.getMyContents();

      final items = List<Map<String, dynamic>>.from(res['items'] ?? []);
      items.sort((a, b) {
        final at = a['updated_at']?.toString() ?? a['created_at']?.toString() ?? '';
        final bt = b['updated_at']?.toString() ?? b['created_at']?.toString() ?? '';
        return bt.compareTo(at);
      });

      final slotLimits = res['slot_limits'] as Map<String, dynamic>?;
      final canCreateNew = slotLimits?['can_create_new'] as bool? ?? true;
      final slotUsed = slotLimits?['used'] as int? ?? 0;
      final slotMax = slotLimits?['max'] as int? ?? 3;

      if (mounted) {
        setState(() {
          _myWorks = items;
          _canCreateNew = canCreateNew;
          _slotUsed = slotUsed;
          _slotMax = slotMax;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).creatorWorksLoadFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

Future<void> _onNewContent() async {
    // 1. 작성 가능한 슬롯이 가득 찼는지 검사
    if (_slotUsed >= _slotMax) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: ctx.colors.cardBg,
          title: Text(AppLocalizations.of(ctx).creatorSlotFullTitle, style: TextStyle(color: ctx.colors.textPrimary, fontWeight: FontWeight.bold)),
          content: Text(AppLocalizations.of(ctx).creatorSlotFullContent, style: TextStyle(color: ctx.colors.textSecondary)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(ctx).confirm, style: TextStyle(color: ctx.colors.accent)),
            ),
          ],
        ),
      );
      return; // 슬롯이 꽉 찼으므로 진입 차단
    }

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UGCCreationScreen()),
    ).then((_) => _loadMyWorks());
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final isCreator = user.isCreator;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).creatorAppbarTitle),
        backgroundColor: context.colors.appBarBg,
        actions: const [CommonAppBarActions()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: Icon(Icons.add, color: context.colors.iconPrimary),
                label: Text(AppLocalizations.of(context).creatorNewContentButton,
                    style: TextStyle(color: context.colors.textPrimary, fontSize: 16)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colors.accent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _canCreateNew ? _onNewContent : null,
              ),
            ),
          ),
          if (!_canCreateNew)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                AppLocalizations.of(context).creatorSlotLimitWarning('$_slotUsed', '$_slotMax'),
                style: TextStyle(color: context.colors.textDisabled, fontSize: 11),
                textAlign: TextAlign.center,
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(AppLocalizations.of(context).creatorMyWorksTitle,
                  style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: context.colors.accent,
              backgroundColor: context.colors.dialogBg,
              onRefresh: _loadMyWorks,
              child: _isLoading && _myWorks.isEmpty
                  ? Center(
                      child: CircularProgressIndicator(
                          color: context.colors.accent))
                  : _myWorks.isEmpty
                      ? ListView(
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 16, 16, 8),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.cyan.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                      border:
                                          Border.all(color: Colors.cyanAccent),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.stars,
                                            color: Colors.cyanAccent),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            AppLocalizations.of(context).creatorFirstContentBonus,
                                            style: TextStyle(
                                              color: context.colors.textPrimary,
                                              fontSize: 12,
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  Icon(Icons.create,
                                      size: 64, color: context.colors.textHint),
                                  const SizedBox(height: 12),
                                  Text(AppLocalizations.of(context).creatorNoWorksTitle,
                                      style: TextStyle(color: context.colors.textTertiary)),
                                  const SizedBox(height: 4),
                                  Text(AppLocalizations.of(context).creatorNoWorksSubtitle,
                                      style: TextStyle(
                                        color: context.colors.textDisabled,
                                        fontSize: 12,
                                      )),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          itemCount: _myWorks.length,
                          separatorBuilder: (context, index) =>
                              Divider(color: context.colors.divider),
                          itemBuilder: (ctx, i) {
                            final item = _myWorks[i];
                            final id = item['content_id'] as String? ??
                                item['id'] as String? ?? '';
                            final title = item['title'] as String? ?? id;
                            final isPublished = item['is_published'] as bool? ?? false;
                            final isRegistered = item['is_registered'] as bool? ?? false;
                            final evalScore = item['eval_score'] as int? ?? 0;
                            final maxPlayers = item['max_players'] as int? ?? 1;
                            final status = item['status'] as String? ??
                                (isPublished ? 'published' : isRegistered ? 'registered' : 'saved');

                            final statusLabel = switch (status) {
                              'draft' => AppLocalizations.of(ctx).creatorStatusDraft,
                              'saved' => AppLocalizations.of(ctx).creatorStatusSaved,
                              'registered' => AppLocalizations.of(ctx).creatorStatusRegistered,
                              'published' => AppLocalizations.of(ctx).creatorStatusPublished,
                              _ => AppLocalizations.of(ctx).creatorStatusCheckNeeded,
                            };
                            final subtitleText = status == 'draft'
                                ? statusLabel
                                : '$statusLabel • 평가 $evalScore점';
                            final subtitleColor = switch (status) {
                              'draft' => Colors.amberAccent,
                              'saved' => ctx.colors.textTertiary,
                              'registered' => Colors.cyanAccent,
                              'published' => Colors.greenAccent,
                              _ => ctx.colors.textTertiary,
                            };

                            final leadingIcon = switch (status) {
                              'draft' => Icons.drive_file_rename_outline,
                              'registered' => Icons.lock_outline,
                              'published' => Icons.public,
                              _ => Icons.save_outlined,
                            };
                            final leadingColor = subtitleColor;

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: status == 'draft'
                                      ? Colors.amber.withValues(alpha: 0.12)
                                      : ctx.colors.cardBgElevated,
                                  borderRadius: BorderRadius.circular(8),
                                  border: status == 'draft'
                                      ? Border.all(
                                          color: Colors.amberAccent
                                              .withValues(alpha: 0.35))
                                      : null,
                                ),
                                child: Icon(leadingIcon, color: leadingColor),
                              ),
                              title: Text(title,
                                  style: TextStyle(
                                      color: ctx.colors.textPrimary,
                                      fontWeight: FontWeight.bold)),
                              subtitle: Text(
                                subtitleText,
                                style: TextStyle(
                                  color: subtitleColor,
                                  fontSize: 12,
                                ),
                              ),
                              trailing: PopupMenuButton<String>(
                                icon: Icon(Icons.more_vert,
                                    color: ctx.colors.iconSecondary),
                                color: ctx.colors.cardBgElevated,
                                onSelected: (action) {
                                  if (action == 'unpublish') {
                                    _confirmUnpublish(context, id, title);
                                  } else if (action == 'publish') {
                                    _confirmPublish(context, id, title);
                                  } else if (action == 'copy') {
                                    _showCopyLinkDialog(context, id, maxPlayers);
                                  } else if (action == 'duplicate') {
                                    _duplicateContent(context, id: id, title: title);
                                  } else if (action == 'delete') {
                                    _confirmAndDelete(context, id: id, title: title);
                                  }
                                },
                                itemBuilder: (menuCtx) => [
                                  if (status == 'published')
                                    PopupMenuItem(
                                      value: 'unpublish',
                                      child: Text(AppLocalizations.of(menuCtx).creatorMenuUnpublish,
                                          style: TextStyle(
                                              color: menuCtx.colors.textPrimary)),
                                    ),
                                  if (status == 'registered' && isCreator)
                                    PopupMenuItem(
                                      value: 'publish',
                                      child: Text(AppLocalizations.of(menuCtx).creatorMenuPublish,
                                          style: TextStyle(
                                              color: menuCtx.colors.textPrimary)),
                                    ),
                                  if (status == 'registered' || status == 'published')
                                    PopupMenuItem(
                                      value: 'copy',
                                      child: Text(AppLocalizations.of(menuCtx).creatorMenuCopyLink,
                                          style: TextStyle(
                                              color: menuCtx.colors.textPrimary)),
                                    ),
                                  PopupMenuItem(
                                    value: 'duplicate',
                                    child: Text(AppLocalizations.of(menuCtx).creatorMenuDuplicate,
                                        style: TextStyle(
                                            color: menuCtx.colors.textPrimary)),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(AppLocalizations.of(menuCtx).creatorMenuDelete,
                                        style: TextStyle(
                                            color: menuCtx.colors.error)),
                                  ),
                                ],
                              ),
                              onTap: () => Navigator.push(
                                ctx,
                                MaterialPageRoute(
                                  builder: (_) => UGCCreationScreen(contentId: id),
                                ),
                              ).then((_) => _loadMyWorks()),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _duplicateContent(
    BuildContext context, {
    required String id,
    required String title,
  }) async {
    if (_slotUsed >= _slotMax) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: ctx.colors.cardBg,
          title: Text(AppLocalizations.of(ctx).creatorDuplicateTitle, style: TextStyle(color: ctx.colors.textPrimary, fontWeight: FontWeight.bold)),
          content: Text(
            AppLocalizations.of(ctx).creatorDuplicateSlotFull('$_slotUsed', '$_slotMax'),
            style: TextStyle(color: ctx.colors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(ctx).confirm, style: TextStyle(color: ctx.colors.accent)),
            ),
          ],
        ),
      );
      return;
    }

    try {
      await apiClient.duplicateContent(id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).creatorDuplicateSuccess(title))),
      );
      _loadMyWorks();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).creatorDuplicateFailed)),
        );
      }
    }
  }

void _confirmAndDelete(
    BuildContext context, {
    required String id,
    required String title,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.cardBg,
        title: Text(AppLocalizations.of(ctx).creatorDeleteConfirmTitle, style: TextStyle(color: ctx.colors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(ctx).creatorDeleteConfirmContent(title),
                style: TextStyle(color: ctx.colors.textSecondary)),
            const SizedBox(height: 12),
            Text(AppLocalizations.of(ctx).creatorDeleteWarning, style: TextStyle(color: ctx.colors.warning, fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).cancel, style: TextStyle(color: ctx.colors.textTertiary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(ctx).delete, style: TextStyle(color: ctx.colors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    
    try {
      await apiClient.deleteContent(id);
      if (!context.mounted) return;
      
      // 1. 목록에서 즉시 제거하여 UI 갱신
      setState(() => _myWorks.removeWhere((w) => (w['content_id'] ?? w['id']) == id));
      
      if (mounted) {
        // 2. 화면 이동 없이 스낵바 알림만 표시
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).creatorDeleteSuccess)),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).creatorDeleteFailed)),
        );
      }
    }
  }
    
  Future<void> _confirmPublish(
      BuildContext context, String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.cardBg,
        title: Text(AppLocalizations.of(ctx).creatorPublishConfirmTitle, style: TextStyle(color: ctx.colors.textPrimary)),
        content: Text(AppLocalizations.of(ctx).creatorPublishConfirmContent(title),
            style: TextStyle(color: ctx.colors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).cancel, style: TextStyle(color: ctx.colors.textTertiary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(ctx).creatorPublishButton, style: TextStyle(color: ctx.colors.accent)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await apiClient.publishContent(id);
      if (!context.mounted) return;
      if (mounted) {
        setState(() {
          final idx =
              _myWorks.indexWhere((w) => (w['content_id'] ?? w['id']) == id);
          if (idx != -1) {
            _myWorks[idx]['is_published'] = true;
            _myWorks[idx]['status'] = 'published';
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).creatorPublishSuccess)),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).creatorPublishFailed)),
        );
      }
    }
  }

  Future<void> _confirmUnpublish(
      BuildContext context, String id, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.cardBg,
        title: Text(AppLocalizations.of(ctx).creatorUnpublishConfirmTitle, style: TextStyle(color: ctx.colors.textPrimary)),
        content: Text(AppLocalizations.of(ctx).creatorUnpublishConfirmContent(title),
            style: TextStyle(color: ctx.colors.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(ctx).cancel, style: TextStyle(color: ctx.colors.textTertiary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(ctx).creatorUnpublishButton, style: TextStyle(color: ctx.colors.warning)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await apiClient.unpublishContent(id);
      if (!context.mounted) return;
      if (mounted) {
        setState(() {
          final idx =
              _myWorks.indexWhere((w) => (w['content_id'] ?? w['id']) == id);
          if (idx != -1) {
            _myWorks[idx]['is_published'] = false;
            _myWorks[idx]['status'] = 'registered';
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).creatorUnpublishSuccess)),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).creatorUnpublishFailed)),
        );
      }
    }
  }

  void _showCopyLinkDialog(BuildContext context, String id, int maxPlayers) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.colors.cardBg,
        title: Text(AppLocalizations.of(ctx).creatorMenuCopyLink,
            style: TextStyle(color: ctx.colors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.person, color: ctx.colors.iconSecondary),
              title: Text(AppLocalizations.of(ctx).creatorMenuCopyLinkSingle,
                  style: TextStyle(color: ctx.colors.textPrimary)),
              trailing: Icon(Icons.copy, color: ctx.colors.iconSecondary),
              onTap: () {
                Navigator.pop(ctx);
                _copyLink(context, id, multiplayer: false);
              },
            ),
            if (maxPlayers > 1)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.groups, color: ctx.colors.iconSecondary),
                title: Text(AppLocalizations.of(ctx).creatorMenuCopyLinkMulti,
                    style: TextStyle(color: ctx.colors.textPrimary)),
                trailing: Icon(Icons.copy, color: ctx.colors.iconSecondary),
                onTap: () {
                  Navigator.pop(ctx);
                  _copyLink(context, id, multiplayer: true);
                },
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(ctx).cancel,
                style: TextStyle(color: ctx.colors.textTertiary)),
          ),
        ],
      ),
    );
  }

  void _copyLink(BuildContext context, String id, {required bool multiplayer}) {
    final link = multiplayer
        ? DeepLinkService.buildMultiLink(id)
        : DeepLinkService.buildPlayLink(id);
    Clipboard.setData(ClipboardData(text: link));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).creatorLinkCopied)),
    );
  }
}
