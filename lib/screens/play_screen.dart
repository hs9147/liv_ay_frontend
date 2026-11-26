import '../core/chapter_label.dart';
import '../widgets/chapter_picker.dart';
import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/play.dart';
import '../providers/image_styles_provider.dart';
import '../providers/user_provider.dart';
import '../services/audio_manager.dart';
import '../widgets/fullscreen_media_overlay.dart';
import '../widgets/media_gen_confirm.dart';
import 'store_screen.dart';

enum _Entry { start, resume, join }

/// 새 게임 화면 — 원작 시점 + 자유플레이.
/// - start: 주인공(원작 인물/나만의 인물)·시작 시점·인원을 고르고 시작
/// - resume: 진행 중인 판 이어하기
/// - join: 초대 코드(session_id)로 함께하기 참가
class PlayScreen extends ConsumerStatefulWidget {
  final _Entry _entry;
  final String? contentId;
  final String? sessionId;

  const PlayScreen.start({super.key, required String this.contentId})
    : _entry = _Entry.start,
      sessionId = null;
  const PlayScreen.resume({super.key, required String this.sessionId})
    : _entry = _Entry.resume,
      contentId = null;
  const PlayScreen.join({super.key, required String this.sessionId})
    : _entry = _Entry.join,
      contentId = null;

  @override
  ConsumerState<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<PlayScreen> {
  // 시작·참가 설정
  bool _asCanon = true;
  final _nameCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  List<CanonCard> _cards = [];
  CanonCard? _picked;
  int _chapters = 1;
  int _startChapter = 1;
  int _players = 1;
  String? _joinContentId;
  List<String> _chapterTitles = const [];
  Timer? _searchDebounce;

  // 진행
  PlayResult? _result;
  int _maxPlayers = 1;
  final Map<String, PlayCharacter> _people = {}; // character_id → 초상화·목소리
  final _actionCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  // 장면 그림·영상
  String _style = 'anime';
  bool _genImage = false;
  bool _genVideo = false;
  String? _bgUrl;

  ApiClient get _api => ref.read(apiClientProvider);
  String? get _sessionId => _result?.sessionId ?? widget.sessionId;
  bool get _settingUp => _result == null && widget._entry != _Entry.resume;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _searchCtrl.dispose();
    _actionCtrl.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await _guard(() async {
      if (widget._entry == _Entry.resume) {
        await _loadSession();
        return;
      }
      String contentId = widget.contentId ?? '';
      if (widget._entry == _Entry.join) {
        final s = await _api
            .playSession(widget.sessionId!)
            .catchError((_) => <String, dynamic>{});
        if (s['protagonist'] != null) {
          // 이미 참가한 판이면 바로 이어 간다
          await _loadSession();
          return;
        }
        contentId = (s['content_id'] as String?) ?? '';
      }
      _joinContentId = contentId;
      if (contentId.isEmpty) return;
      final st = await _api.getCanonStatus(contentId);
      _chapters = (st['chapters'] as num?)?.toInt() ?? 1;
      _chapterTitles = chapterTitlesOf(st);
      _startChapter = ((st['start_chapter'] as num?)?.toInt() ?? 1).clamp(
        1,
        _chapters,
      );
      await _search('');
    });
  }

  Future<void> _search(String q) async {
    final contentId = widget.contentId ?? _joinContentId;
    if (contentId == null || contentId.isEmpty) return;
    final res = await _api.getCanonCharacters(contentId, q: q, limit: 30);
    if (!mounted) return;
    setState(
      () => _cards = ((res['characters'] as List?) ?? [])
          .map((e) => CanonCard.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<void> _loadSession() async {
    final s = await _api.playSession(_sessionId!);
    if (!mounted) return;
    setState(() {
      _joinContentId = s['content_id'] as String?;
      _maxPlayers = (s['max_players'] as num?)?.toInt() ?? 1;
      _result = PlayResult.fromJson({...s, 'scene': s['last_scene'] ?? {}});
    });
    final contentId = _joinContentId ?? '';
    if (_chapterTitles.isEmpty && contentId.isNotEmpty) {
      final st = await _api.getCanonStatus(contentId).catchError((_) => <String, dynamic>{});
      if (mounted) setState(() => _chapterTitles = chapterTitlesOf(st));
    }
  }

  /// 에러를 화면 문구로 바꾸고, 코인 부족은 상점으로 보낸다.
  Future<void> _guard(Future<void> Function() body) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await body();
    } on DioException catch (e) {
      final err = e.error;
      if (!mounted) return;
      if (err is ApiException && err.statusCode == 402) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const StoreScreen()),
        );
      } else if (err is ApiException && err.code == 'TURN_CONFLICT') {
        _error = AppLocalizations.of(context).playConflict;
        await _loadSession();
      } else if (err is ApiException && err.code == 'CANON_NOT_READY') {
        _error = AppLocalizations.of(context).playNotReady;
      } else {
        _error = err is ApiException
            ? err.localizedMessage(context)
            : AppLocalizations.of(context).playFailed;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _apply(Map<String, dynamic> raw) {
    final r = PlayResult.fromJson(raw);
    setState(() {
      _result = r;
      for (final p in r.present) {
        final known = _people[p.characterId];
        p.imageUrl ??= known?.imageUrl;
        p.voice ??= known?.voice;
        _people[p.characterId] = p;
      }
    });
    // 처음 나온 인물(또는 아직 초상화가 없는 인물)의 초상화·목소리를 만든다
    final missing = {
      ...r.newCharacterIds,
      ...r.present.where((p) => p.imageUrl == null).map((p) => p.characterId),
    };
    final contentId = widget.contentId ?? _joinContentId ?? '';
    for (final cid in missing) {
      if (contentId.isEmpty) break;
      _api
          .ensureCanonMedia(contentId, cid)
          .then((m) {
            if (!mounted || m['status'] != 'ready') return;
            setState(() {
              final p = _people[cid];
              if (p == null) return;
              p.imageUrl = m['image_url'] as String?;
              p.voice = (m['voice'] as Map?)?.cast<String, dynamic>();
            });
          })
          .catchError((_) {});
    }
  }

  Future<void> _start() => _guard(() async {
    final protagonistId = _asCanon ? _picked?.characterId : null;
    final protagonistName = _asCanon ? null : _nameCtrl.text.trim();
    if (widget._entry == _Entry.join) {
      await _api.playJoin(
        widget.sessionId!,
        protagonistId: protagonistId,
        protagonistName: protagonistName,
      );
      await _loadSession();
      return;
    }
    _maxPlayers = _players;
    _apply(
      await _api.playStart(
        widget.contentId!,
        protagonistId: protagonistId,
        protagonistName: protagonistName,
        startChapter: _startChapter,
        maxPlayers: _players,
      ),
    );
  });

  Future<void> _turn({int? choice, String? text}) => _guard(() async {
    _apply(await _api.playTurn(_sessionId!, choice: choice, text: text));
    _actionCtrl.clear();
  });

  Future<void> _speak(PlayLine line) async {
    final voice = _people[line.characterId]?.voice ?? const {};
    try {
      final (bytes, _) = await _api.synthesizeTts(
        text: line.text,
        tone: voice['tone'] as String? ?? '차분',
        gender: voice['gender'] as String? ?? 'female',
        ageGroup: voice['age_group'] as String? ?? '성인',
        language: Localizations.localeOf(context).languageCode,
      );
      await ref.read(audioManagerProvider).playTtsBytes(bytes);
    } catch (_) {}
  }

  // ── 장면 그림·영상 ─────────────────────────────────────

  Future<void> _generateMedia({required bool video}) async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmMediaGen(
      context,
      cost: video ? '10💎' : '2💎',
      title: video ? l10n.gameVideoGenTitle : l10n.gameImageGenTitle,
    ))
      return;
    setState(() => video ? _genVideo = true : _genImage = true);
    try {
      final res = video
          ? await _api.generatePlaySceneVideo(_sessionId!, style: _style)
          : await _api.generatePlaySceneImage(_sessionId!, style: _style);
      if (!mounted) return;
      final url = (res[video ? 'video_url' : 'image_url'] as String?) ?? '';
      final thumb = (res['thumbnail_url'] as String?) ?? '';
      setState(
        () => _bgUrl = video
            ? (thumb.isNotEmpty ? thumb : _bgUrl)
            : (url.isNotEmpty ? url : _bgUrl),
      );
      final gem = (res['gem_balance'] as num?)?.toInt();
      if (gem != null) ref.read(userProvider.notifier).updateBalance(gem: gem);
      if (url.isNotEmpty) {
        FullscreenMediaOverlay.show(
          context: context,
          url: url,
          thumbnailUrl: thumb,
          isVideo: video,
          mediaId: res['media_id'] as String?,
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final err = e.error;
      if (err is ApiException && err.statusCode == 402) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const StoreScreen()),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              video ? l10n.gameVideoGenErrorContent : l10n.gameImageGenFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted)
        setState(() => video ? _genVideo = false : _genImage = false);
    }
  }

  Widget _mediaBar(AppLocalizations l10n) {
    final styles = ref.watch(imageStylesProvider).value ?? const [];
    final blocked = _busy || _genImage || _genVideo;
    Widget button(
      IconData icon,
      String cost,
      bool loading,
      VoidCallback onTap,
    ) => TextButton.icon(
      onPressed: blocked ? null : onTap,
      icon: loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon, size: 18),
      label: Text(cost),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          PopupMenuButton<String>(
            tooltip: selectedStyleLabel(l10n, _style, styles),
            initialValue: _style,
            onSelected: (v) => setState(() => _style = v),
            itemBuilder: (_) => [
              for (final st
                  in (styles.isEmpty
                      ? const <Map<String, dynamic>>[
                          {'id': 'anime'},
                        ]
                      : styles))
                PopupMenuItem(
                  value: '${st['id']}',
                  child: Text(styleItemLabel(l10n, st)),
                ),
            ],
            child: Chip(
              avatar: const Icon(Icons.palette_outlined, size: 16),
              label: Text(
                selectedStyleLabel(l10n, _style, styles),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          const Spacer(),
          button(
            Icons.image_outlined,
            '2💎',
            _genImage,
            () => _generateMedia(video: false),
          ),
          button(
            Icons.movie_outlined,
            '10💎',
            _genVideo,
            () => _generateMedia(video: true),
          ),
        ],
      ),
    );
  }

  // ── 화면 ──────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final r = _result;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.colors.appBarBg,
        title: Text(
          r == null
              ? l10n.playStartTitle
              : chapterLabel(l10n, r.pointer, r.chapters, _chapterTitles),
        ),
        actions: [
          if (r != null && _maxPlayers > 1)
            IconButton(
              tooltip: l10n.playInviteCode,
              icon: const Icon(Icons.group_add),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: r.sessionId));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('${l10n.playCodeCopied}: ${r.sessionId}'),
                  ),
                );
              },
            ),
          if (r != null)
            IconButton(
              tooltip: l10n.playRefresh,
              icon: const Icon(Icons.refresh),
              onPressed: _busy ? null : () => _guard(_loadSession),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(color: context.colors.error),
                ),
              ),
            Expanded(
              child: _settingUp
                  ? _setup(l10n)
                  : (r == null ? const SizedBox() : _scene(l10n, r)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _setup(AppLocalizations l10n) {
    final joining = widget._entry == _Entry.join;
    final ready = _asCanon ? _picked != null : _nameCtrl.text.trim().isNotEmpty;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (joining)
          Text(
            l10n.playJoinTitle,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(l10n.playAsCanon)),
            ButtonSegment(value: false, label: Text(l10n.playAsOriginal)),
          ],
          selected: {_asCanon},
          onSelectionChanged: (v) => setState(() => _asCanon = v.first),
        ),
        const SizedBox(height: 12),
        if (!_asCanon)
          TextField(
            controller: _nameCtrl,
            maxLength: 20,
            decoration: InputDecoration(hintText: l10n.playNameHint),
            onChanged: (_) => setState(() {}),
          ),
        if (_asCanon) ...[
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: l10n.playSearchHint,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (q) {
              _searchDebounce?.cancel();
              _searchDebounce = Timer(
                const Duration(milliseconds: 300),
                () => _search(q.trim()),
              );
            },
          ),
          for (final c in _cards)
            RadioListTile<String>(
              value: c.characterId,
              groupValue: _picked?.characterId,
              onChanged: (_) => setState(() => _picked = c),
              title: Text(
                c.name +
                    (c.aliases.isEmpty
                        ? ''
                        : ' (${c.aliases.take(3).join(', ')})'),
                style: TextStyle(color: context.colors.textPrimary),
              ),
              subtitle: Text(
                [
                  c.faction,
                  c.description,
                ].where((s) => s.isNotEmpty).join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.colors.textTertiary,
                  fontSize: 12,
                ),
              ),
            ),
        ],
        if (!joining) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await pickChapter(
                      context,
                      current: _startChapter,
                      chapters: _chapters,
                      titles: _chapterTitles,
                    );
                    if (picked != null && mounted) {
                      setState(() => _startChapter = picked);
                    }
                  },
                  child: Text(
                    '${l10n.playStartChapter}: ${chapterLabel(l10n, _startChapter, _chapters, _chapterTitles)}',
                  ),
                ),
              ),
              IconButton(
                onPressed: _startChapter > 1
                    ? () => setState(() => _startChapter--)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              IconButton(
                onPressed: _startChapter < _chapters
                    ? () => setState(() => _startChapter++)
                    : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(child: Text('${l10n.playTogether}: $_players')),
              IconButton(
                onPressed: _players > 1
                    ? () => setState(() => _players--)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              IconButton(
                onPressed: _players < 4
                    ? () => setState(() => _players++)
                    : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: (!ready || _busy) ? null : _start,
          child: Text(joining ? l10n.playJoinButton : l10n.playStartButton),
        ),
      ],
    );
  }

  Widget _avatar(PlayCharacter? p, {double size = 36}) {
    final url = p?.imageUrl;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: context.colors.cardBgElevated,
      backgroundImage: (url != null && url.startsWith('http'))
          ? CachedNetworkImageProvider(url)
          : null,
      child: (url == null || !url.startsWith('http'))
          ? Text(
              (p?.name ?? '?').characters.first,
              style: TextStyle(color: context.colors.textPrimary),
            )
          : null,
    );
  }

  Widget _scene(AppLocalizations l10n, PlayResult r) {
    final bg = _bgUrl ?? r.scene.backgroundImageUrl;
    return Column(
      children: [
        _mediaBar(l10n),
        if (r.scene.place.isNotEmpty || r.scene.time.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(
              children: [
                Icon(Icons.place_outlined, size: 14, color: context.colors.textTertiary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    [r.scene.place, r.scene.time].where((s) => s.isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        if (r.present.isNotEmpty)
          SizedBox(
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                for (final p in r.present)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Tooltip(
                      message:
                          '${p.name} · ♥${p.stats['favor']} · ✓${p.stats['trust']}',
                      child: _avatar(_people[p.characterId] ?? p, size: 44),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (bg != null && bg.startsWith('http'))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CachedNetworkImage(imageUrl: bg, fit: BoxFit.cover),
                  ),
                ),
              Text(
                r.scene.narration,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 16,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 12),
              for (final d in r.scene.dialogue)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: _avatar(
                    _people[d.characterId] ??
                        PlayCharacter.fromJson({
                          'character_id': d.characterId ?? '',
                          'name': d.speaker,
                        }),
                  ),
                  title: Text(
                    d.speaker,
                    style: TextStyle(
                      color: context.colors.accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    d.text,
                    style: TextStyle(color: context.colors.textPrimary),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.volume_up),
                    onPressed: () => _speak(d),
                  ),
                ),
              const SizedBox(height: 12),
              for (var i = 0; i < r.scene.choices.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => _turn(choice: i),
                    child: Text(r.scene.choices[i]),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _actionCtrl,
                  maxLength: 500,
                  decoration: InputDecoration(
                    hintText: l10n.playFreeActionHint,
                    counterText: '',
                  ),
                  onSubmitted: (v) =>
                      v.trim().isEmpty || _busy ? null : _turn(text: v.trim()),
                ),
              ),
              IconButton(
                tooltip: l10n.playSend,
                icon: const Icon(Icons.send),
                onPressed: _busy
                    ? null
                    : () {
                        final v = _actionCtrl.text.trim();
                        if (v.isNotEmpty) _turn(text: v);
                      },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
