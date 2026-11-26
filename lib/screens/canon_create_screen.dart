import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/play.dart';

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
  }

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
        Expanded(child: Text('${l10n.playStartChapter}: ${l10n.playChapter(start, chapters)}')),
        IconButton(onPressed: start > 1 && !_busy ? () => _setStart(start - 1) : null, icon: const Icon(Icons.remove)),
        IconButton(
            onPressed: start < chapters && !_busy ? () => _setStart(start + 1) : null, icon: const Icon(Icons.add)),
      ]),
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
