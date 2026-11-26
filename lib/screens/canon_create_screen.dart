import '../core/chapter_label.dart';
import '../widgets/chapter_picker.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/play.dart';
import '../providers/image_styles_provider.dart';
import '../providers/user_provider.dart';
import '../widgets/fullscreen_media_overlay.dart';
import '../widgets/media_gen_confirm.dart';
import 'store_screen.dart';

/// 원문으로 만들기 — 원문을 올리면 서버가 원작 도서관을 짓는다.
/// 창작자는 인물 카드의 소개·소속과 시작 시점만 다듬는다.
class CanonCreateScreen extends ConsumerStatefulWidget {
  /// 이미 만든 콘텐츠를 다듬을 때 넘긴다. 비우면 새로 만든다.
  final String? contentId;
  const CanonCreateScreen({super.key, this.contentId});

  @override
  ConsumerState<CanonCreateScreen> createState() => _CanonCreateScreenState();
}

class _CanonCreateScreenState extends ConsumerState<CanonCreateScreen> {
  final _title = TextEditingController();
  final _synopsis = TextEditingController();
  final _text = TextEditingController();
  final _search = TextEditingController();
  bool _adult = false;
  String? _contentId;
  Map<String, dynamic> _status = {};
  List<CanonCard> _cards = [];
  bool _busy = false;
  String? _error;
  Timer? _poll;
  String _style = 'anime';
  String? _coverUrl;
  Map<String, String> _portraits = {}; // character_id → 초상화
  String? _drawing; // 지금 그리는 대상('cover' 또는 character_id)

  ApiClient get _api => ref.read(apiClientProvider);

  @override
  void initState() {
    super.initState();
    _contentId = widget.contentId;
    if (_contentId != null) _refresh();
  }

  @override
  void dispose() {
    _poll?.cancel();
    for (final c in [_title, _synopsis, _text, _search]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() body) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await body();
    } on DioException catch (e) {
      if (!mounted) return;
      final err = e.error;
      _error = err is ApiException ? err.localizedMessage(context) : AppLocalizations.of(context).canonFailed;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() => _guard(() async {
        final res = await _api.createCanonContent(
          title: _title.text.trim(),
          synopsis: _synopsis.text.trim(),
          isAdult: _adult,
          text: _text.text,
        );
        _contentId = res['content_id'] as String;
        await _refresh();
      });

  Future<void> _refresh() async {
    final id = _contentId;
    if (id == null) return;
    final st = await _api.getCanonStatus(id);
    if (!mounted) return;
    setState(() => _status = st);
    _poll?.cancel();
    if (st['status'] == 'building' || st['status'] == 'source_only') {
      _poll = Timer(const Duration(seconds: 5), _refresh);
    } else if (st['status'] == 'ready') {
      await _loadCards();
    }
  }

  Future<void> _loadCards() async {
    final res = await _api.getCanonCharacters(_contentId!, q: _search.text.trim(), limit: 100);
    if (!mounted) return;
    setState(() => _cards = ((res['characters'] as List?) ?? [])
        .map((e) => CanonCard.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList());
    try {
      final p = await _api.getCanonPortraits(_contentId!, [for (final c in _cards) c.characterId]);
      if (mounted) setState(() => _portraits = p);
    } on DioException catch (_) {}
  }

  static const _coverMaxChars = 4; // 서버 MAX_CHAR_REFS
  static const _coverMaxCost = 3; // 서버 COVER_IMAGE_GEM_COST_MAX

  /// 표지 비용: 초상화가 있는 인물(참조 그림)만 센다 — 서버 계산과 같다.
  int _coverCost(Set<String> ids) =>
      (ids.where((id) => (_portraits[id] ?? '').startsWith('http')).length + 1).clamp(1, _coverMaxCost);

  /// 표지에 넣을 인물(최대 4명)과 화풍을 고른다. 버튼에 소요 보석이 보인다. 취소하면 null.
  Future<({List<String> ids, String style})?> _coverSheet() async {
    final l10n = AppLocalizations.of(context);
    final styles = ref.read(imageStylesProvider).value ?? const [];
    final chars = [..._cards]
      ..sort((a, b) => ((_portraits[a.characterId] ?? '').startsWith('http') ? 0 : 1)
          .compareTo((_portraits[b.characterId] ?? '').startsWith('http') ? 0 : 1));
    final selected = <String>{};
    var style = _style;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.cardBg,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.ugcCoverGenTitle,
                      style: TextStyle(color: ctx.colors.textPrimary, fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Row(children: [
                    Text(l10n.ugcCoverGenCharacters, style: TextStyle(color: ctx.colors.textSecondary, fontSize: 13)),
                    const SizedBox(width: 6),
                    Text(l10n.ugcCoverGenMaxChars,
                        style: TextStyle(
                            color: selected.length >= _coverMaxChars ? ctx.colors.accent : ctx.colors.textDisabled,
                            fontSize: 11)),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final c in chars.take(40))
                      _coverChar(ctx, c, selected, () => setSheet(() {
                            if (!selected.remove(c.characterId) && selected.length < _coverMaxChars) {
                              selected.add(c.characterId);
                            }
                          })),
                  ]),
                  const SizedBox(height: 16),
                  Text(l10n.ugcCoverGenStyleLabel, style: TextStyle(color: ctx.colors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final st in (styles.isEmpty ? const <Map<String, dynamic>>[{'id': 'anime'}] : styles))
                      ChoiceChip(
                        label: Text(styleItemLabel(l10n, st)),
                        selected: style == '${st['id']}',
                        selectedColor: ctx.colors.accent,
                        onSelected: (_) => setSheet(() => style = '${st['id']}'),
                      ),
                  ]),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(l10n.cancel, style: TextStyle(color: ctx.colors.textTertiary)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(backgroundColor: ctx.colors.accent),
                        child: Text('${l10n.ugcCoverGenGenerate} (💎${_coverCost(selected)})',
                            style: TextStyle(color: ctx.colors.textPrimary)),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (ok != true) return null;
    setState(() => _style = style);
    return (ids: selected.toList(), style: style);
  }

  Widget _coverChar(BuildContext ctx, CanonCard c, Set<String> selected, VoidCallback onTap) {
    final on = selected.contains(c.characterId);
    final can = on || selected.length < _coverMaxChars;
    final url = _portraits[c.characterId] ?? '';
    return GestureDetector(
      onTap: can ? onTap : null,
      child: Opacity(
        opacity: can ? 1.0 : 0.4,
        child: SizedBox(
          width: 60,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: on ? ctx.colors.accent : ctx.colors.border, width: on ? 2.5 : 1),
              ),
              child: ClipOval(
                child: url.startsWith('http')
                    ? Image.network(url, fit: BoxFit.cover)
                    : Center(child: Text(c.name.characters.first, style: TextStyle(color: ctx.colors.textSecondary))),
              ),
            ),
            const SizedBox(height: 4),
            Text(c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(color: on ? ctx.colors.textPrimary : ctx.colors.textTertiary, fontSize: 11)),
          ]),
        ),
      ),
    );
  }

  /// 표지('cover') 또는 인물 초상화(character_id)를 그린다.
  /// 표지는 인물·화풍 고르기 창이, 초상화는 확인 팝업이 소요 보석을 보여 준다.
  Future<void> _draw(String target) async {
    final l10n = AppLocalizations.of(context);
    final cover = target == 'cover';
    ({List<String> ids, String style})? pick;
    if (cover) {
      pick = await _coverSheet();
      if (pick == null) return;
    } else if (!await confirmMediaGen(context, cost: '1💎', title: l10n.canonPortraitRedraw)) {
      return;
    }
    if (!mounted) return;
    setState(() => _drawing = target);
    try {
      final res = cover
          ? await _api.generateCoverImage(_contentId!, characterIds: pick!.ids, style: pick.style)
          : await _api.redrawCanonPortrait(_contentId!, target, style: _style);
      if (!mounted) return;
      final url = (res[target == 'cover' ? 'thumbnail_url' : 'image_url'] as String?) ?? '';
      setState(() => target == 'cover' ? _coverUrl = url : _portraits[target] = url);
      final gem = (res['gem_balance'] as num?)?.toInt();
      if (gem != null) ref.read(userProvider.notifier).updateBalance(gem: gem);
      if (url.startsWith('http')) FullscreenMediaOverlay.show(context: context, url: url, isVideo: false);
    } on DioException catch (e) {
      if (!mounted) return;
      final err = e.error;
      if (err is ApiException && err.statusCode == 402) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.gameImageGenFailed)));
      }
    } finally {
      if (mounted) setState(() => _drawing = null);
    }
  }

  /// 초상화를 크게 보여 주고, 원하면 다시 그린다.
  Future<void> _previewPortrait(CanonCard c) async {
    final l10n = AppLocalizations.of(context);
    final redraw = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(c.name),
        content: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(_portraits[c.characterId]!, fit: BoxFit.contain),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.brush_outlined, size: 18),
            label: Text('${l10n.canonPortraitRedraw} (1💎)'),
          ),
        ],
      ),
    );
    if (redraw == true) await _draw(c.characterId);
  }

  Widget _stylePicker(AppLocalizations l10n) {
    final styles = ref.watch(imageStylesProvider).value ?? const [];
    return PopupMenuButton<String>(
      tooltip: selectedStyleLabel(l10n, _style, styles),
      initialValue: _style,
      onSelected: (v) => setState(() => _style = v),
      itemBuilder: (_) => [
        for (final st in (styles.isEmpty ? const <Map<String, dynamic>>[{'id': 'anime'}] : styles))
          PopupMenuItem(value: '${st['id']}', child: Text(styleItemLabel(l10n, st))),
      ],
      child: Chip(
        avatar: const Icon(Icons.palette_outlined, size: 16),
        label: Text(selectedStyleLabel(l10n, _style, styles), style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Widget _spinner() => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));

  Future<void> _editCard(CanonCard c) async {
    final l10n = AppLocalizations.of(context);
    final faction = TextEditingController(text: c.faction);
    final desc = TextEditingController(text: c.description);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(c.name),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: faction, maxLength: 50, decoration: InputDecoration(labelText: l10n.canonFaction)),
          TextField(
              controller: desc,
              maxLength: 500,
              maxLines: 4,
              decoration: InputDecoration(labelText: l10n.canonDescription)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.cancel)),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.canonSave)),
        ],
      ),
    );
    if (ok == true) {
      await _guard(() async {
        await _api.updateCanonCard(_contentId!, c.characterId,
            faction: faction.text.trim(), description: desc.text.trim());
        setState(() {
          c.faction = faction.text.trim();
          c.description = desc.text.trim();
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.canonSaved)));
        }
      });
    }
    faction.dispose();
    desc.dispose();
  }

  Future<void> _setStart(int chapter) => _guard(() async {
        await _api.updateCanonSettings(_contentId!, startChapter: chapter);
        await _refresh();
      });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(backgroundColor: context.colors.appBarBg, title: Text(l10n.canonCreateTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: TextStyle(color: context.colors.error)),
              ),
            if (_contentId == null) ..._form(l10n) else ..._library(l10n),
          ],
        ),
      ),
    );
  }

  List<Widget> _form(AppLocalizations l10n) => [
        TextField(controller: _title, maxLength: 100, decoration: InputDecoration(labelText: l10n.canonTitleHint)),
        TextField(
            controller: _synopsis,
            maxLength: 1000,
            maxLines: 3,
            decoration: InputDecoration(labelText: l10n.canonSynopsisHint)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.canonAdult),
          value: _adult,
          onChanged: (v) => setState(() => _adult = v),
        ),
        TextField(
          controller: _text,
          minLines: 10,
          maxLines: 20,
          decoration: InputDecoration(hintText: l10n.canonTextHint, border: const OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: (_busy || _title.text.trim().isEmpty || _text.text.trim().isEmpty) ? null : _create,
          child: Text(l10n.canonCreateButton),
        ),
      ];

  List<Widget> _library(AppLocalizations l10n) {
    final status = _status['status'] as String? ?? 'building';
    final chapters = (_status['chapters'] as num?)?.toInt() ?? 0;
    final start = (_status['start_chapter'] as num?)?.toInt() ?? 1;
    if (status == 'failed') {
      return [
        Text(l10n.canonFailed, style: TextStyle(color: context.colors.error)),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: _busy
              ? null
              : () => _guard(() async {
                    await _api.rebuildCanon(_contentId!);
                    await _refresh();
                  }),
          child: Text(l10n.canonRebuild),
        ),
      ];
    }
    if (status != 'ready') {
      return [
        const SizedBox(height: 24),
        const Center(child: CircularProgressIndicator()),
        const SizedBox(height: 16),
        Text(l10n.canonBuilding, textAlign: TextAlign.center),
      ];
    }
    return [
      Text(l10n.canonReady(chapters, (_status['characters'] as num?)?.toInt() ?? 0),
          style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.bold)),
      if ((_status['overview'] as String? ?? '').isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(_status['overview'] as String, style: TextStyle(color: context.colors.textSecondary)),
        ),
      Row(children: [
        Expanded(
          child: InkWell(
            onTap: _busy
                ? null
                : () async {
                    final picked = await pickChapter(context,
                        current: start, chapters: chapters, titles: chapterTitlesOf(_status));
                    if (picked != null && picked != start) await _setStart(picked);
                  },
            child: Text('${l10n.playStartChapter}: ${chapterLabel(l10n, start, chapters, chapterTitlesOf(_status))}'),
          ),
        ),
        IconButton(onPressed: start > 1 && !_busy ? () => _setStart(start - 1) : null, icon: const Icon(Icons.remove)),
        IconButton(
            onPressed: start < chapters && !_busy ? () => _setStart(start + 1) : null, icon: const Icon(Icons.add)),
      ]),
      const Divider(),
      Row(children: [
        Text(l10n.canonCover, style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.bold)),
        const Spacer(),
        _stylePicker(l10n),
      ]),
      if (_coverUrl != null && _coverUrl!.startsWith('http'))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(_coverUrl!, height: 180, fit: BoxFit.cover),
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _drawing != null ? null : () => _draw('cover'),
          icon: _drawing == 'cover' ? _spinner() : const Icon(Icons.image_outlined, size: 18),
          label: Text(l10n.canonCoverGenerate),
        ),
      ),
      const Divider(),
      Text(l10n.canonCards, style: TextStyle(color: context.colors.textPrimary, fontWeight: FontWeight.bold)),
      TextField(
        controller: _search,
        decoration: InputDecoration(hintText: l10n.playSearchHint, prefixIcon: const Icon(Icons.search)),
        onSubmitted: (_) => _loadCards(),
      ),
      for (final c in _cards)
        ListTile(
          contentPadding: EdgeInsets.zero,
          // 초상화가 비어 있으면 눌러서 그리고, 있으면 크게 보며 다시 그린다
          leading: GestureDetector(
            onTap: _drawing != null
                ? null
                : () => (_portraits[c.characterId] ?? '').startsWith('http')
                    ? _previewPortrait(c)
                    : _draw(c.characterId),
            child: CircleAvatar(
              backgroundColor: context.colors.cardBg,
              backgroundImage: (_portraits[c.characterId] ?? '').startsWith('http')
                  ? NetworkImage(_portraits[c.characterId]!)
                  : null,
              child: _drawing == c.characterId
                  ? _spinner()
                  : (_portraits[c.characterId] ?? '').startsWith('http')
                      ? null
                      : Text(c.name.characters.first),
            ),
          ),
          title: Text(c.name + (c.aliases.isEmpty ? '' : ' (${c.aliases.take(3).join(', ')})'),
              style: TextStyle(color: context.colors.textPrimary)),
          subtitle: Text(
              [c.faction, c.description, '${c.firstChapter}~${c.lastChapter}'].where((s) => s.isNotEmpty).join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.colors.textTertiary, fontSize: 12)),
          trailing: const Icon(Icons.edit, size: 18),
          onTap: () => _editCard(c),
        ),
    ];
  }
}
