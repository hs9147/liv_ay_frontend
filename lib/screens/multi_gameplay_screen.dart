import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_colors.dart';
import '../core/api_client.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:cached_network_image/cached_network_image.dart';
import '../models/multi_instance.dart';
import '../models/game_scene.dart';
import '../providers/multi_game_provider.dart';
import '../providers/image_styles_provider.dart';
import '../providers/user_provider.dart';
import '../providers/home_provider.dart';
import '../services/ad_manager.dart';
import '../widgets/vote_dialog.dart';
import '../widgets/game_starting_overlay.dart';
import '../widgets/party_status_bar.dart';
import '../widgets/turn_timer_widget.dart';
import '../widgets/party_chat_panel.dart';
import '../widgets/notification_panel.dart';
import '../widgets/fullscreen_media_overlay.dart';
import '../widgets/rating_stars.dart';
import '../l10n/app_localizations.dart';
import 'store_screen.dart';

final _tokenPattern = RegExp(r'\{(?:(?:npc|nick):)?([^}]+)\}');

class _TokenHighlightController extends TextEditingController {
  Set<String> validNames = {};

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (text.isEmpty) return TextSpan(style: style, text: text);
    final children = <InlineSpan>[];
    int lastEnd = 0;
    for (final m in _tokenPattern.allMatches(text)) {
      if (m.start > lastEnd) {
        children.add(
          TextSpan(text: text.substring(lastEnd, m.start), style: style),
        );
      }
      final name = m.group(1)!;
      final matched = validNames.contains(name);
      children.add(
        TextSpan(
          text: m.group(0),
          style:
              style?.copyWith(color: matched ? Colors.green : Colors.red) ??
              TextStyle(color: matched ? Colors.green : Colors.red),
        ),
      );
      lastEnd = m.end;
    }
    if (lastEnd < text.length) {
      children.add(TextSpan(text: text.substring(lastEnd), style: style));
    }
    return TextSpan(style: style, children: children);
  }
}

class MultiGameplayScreen extends ConsumerStatefulWidget {
  final String instanceId;
  final String partyId;
  final String thumbnailUrl;

  const MultiGameplayScreen({
    super.key,
    required this.instanceId,
    required this.partyId,
    this.thumbnailUrl = '',
  });

  @override
  ConsumerState<MultiGameplayScreen> createState() =>
      _MultiGameplayScreenState();
}

class _MultiGameplayScreenState extends ConsumerState<MultiGameplayScreen> {
  static final Map<String, Future<Map<String, dynamic>>> _contentDetailCache =
      {};

  final _inputController = _TokenHighlightController();
  bool _menuExpanded = false;
  bool _chatOpen = false;
  bool _hasUnread = false;
  bool _notiOpen = false;
  // 파티 나가기 처리 중 — 화면 비활성화 + 로딩 표시
  bool _leavingParty = false;
  bool _submitting = false;
  String? _myUid;

  /// 일일 플레이 한도를 다 썼는지. 서버가 알려준 잔여 횟수가 없으면(멀티 진입
  /// 전이거나 구버전 응답) 판단하지 않고 서버 판정에 맡긴다.
  bool get _dailyExhausted =>
      (ref.read(multiGameProvider).dailyRemaining ?? 1) <= 0;

  Timer? _timeoutTimer;
  int _lastTurnCount = -1;
  final Set<String> _resolvedVoteIds = {};
  final Set<String> _shownWarnings = {}; // 이미 표시한 경고 메시지 추적
  bool _isGeneratingMedia = false;
  bool _isGeneratingVideo = false;
  String _selectedStyle = 'anime';
  static const _stylePrefKey = 'game_scene_style';
  final List<Map<String, dynamic>> _sessionMedia = [];
  // character_id → closeup_image_url(없으면 base_image_url) (파티 상태 아바타에 사용)
  Map<String, String> _characterImages = {};
  bool _charImagesRequested = false;
  late String _contentThumbnailUrl = widget.thumbnailUrl;
  String _lastBgUrl = '';
  int _lastValidNamesSourceCount = -1;
  // 다음 턴 제출 횟수 — N턴마다 전면 광고 표시에 사용 (화면 진입 시마다 0부터 재계산)
  int _adTurnCount = 0;
  static const int _interstitialAdTurnInterval = 5;

  @override
  void initState() {
    super.initState();
    _myUid = FirebaseAuth.instance.currentUser?.uid;
    _loadSavedStyle();
    if (!ref.read(userProvider).isAdDisabled) adManager.loadInterstitialAd();
  }

  /// 선택지/직접 입력 제출 시 호출. PRO 미구독자는 N턴마다 전면 광고를 표시한다.
  void _maybeShowInterstitialAd() {
    _adTurnCount++;
    if (_adTurnCount % _interstitialAdTurnInterval == 0 &&
        !ref.read(userProvider).isAdDisabled) {
      adManager.showInterstitialAd();
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    _timeoutTimer?.cancel();
    super.dispose();
  }

  // ── 타이머 ────────────────────────────────────────────────────

  void _startTimeoutTimer(Party party, int timeLimitSec) {
    _timeoutTimer?.cancel();
    if (timeLimitSec <= 0 || party.timerState.isPaused) return;
    final room = ref.read(multiGameProvider).room;
    if (room?.gameMode == 'async') return;
    final elapsed = party.timerState.elapsed();
    final remaining = timeLimitSec - elapsed;
    if (remaining <= 0) {
      _handleTimeout();
      return;
    }
    _timeoutTimer = Timer(
      Duration(milliseconds: (remaining * 1000).round()),
      _handleTimeout,
    );
  }

  void _handleTimeout() async {
    await ref.read(multiGameProvider.notifier).processTimeout();
  }

  // ── 스타일 / 이미지 / 비디오 ──────────────────────────────────

  Future<void> _loadSavedStyle() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_stylePrefKey) ?? 'anime';
    if (mounted) setState(() => _selectedStyle = saved);
  }

  Future<void> _loadCharacterImages(String contentId) async {
    if (contentId.isEmpty) return;
    try {
      final cached = _contentDetailCache[contentId];
      final future =
          cached ??
          apiClient.getContentDetail(contentId).catchError((e) {
            _contentDetailCache.remove(contentId);
            throw e;
          });
      _contentDetailCache[contentId] = future;

      final detail = await future;
      final chars = (detail['characters'] as List?) ?? [];
      final map = <String, String>{};
      for (final c in chars) {
        final m = Map<String, dynamic>.from(c as Map);
        final id = m['character_id'] as String?;
        final static = m['static'] as Map?;
        final closeupUrl = static?['closeup_image_url'] as String?;
        final baseUrl = static?['base_image_url'] as String?;
        final url = (closeupUrl != null && closeupUrl.isNotEmpty)
            ? closeupUrl
            : baseUrl;
        if (id != null && url != null && url.isNotEmpty) map[id] = url;
      }
      final thumbnailUrl = detail['thumbnail_url'] as String? ?? '';
      if (mounted && (map.isNotEmpty || thumbnailUrl.isNotEmpty)) {
        setState(() {
          if (map.isNotEmpty) _characterImages = map;
          if (thumbnailUrl.isNotEmpty) _contentThumbnailUrl = thumbnailUrl;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveStyle(String style) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stylePrefKey, style);
  }

  // 백엔드 스타일 목록을 못 받았을 때의 폴백. id만 필요하며 라벨은 styleLabel()로 해석한다.
  List<Map<String, dynamic>> _fallbackStyles() => const [
    {'id': 'anime'},
    {'id': 'webtoon'},
    {'id': 'comics'},
    {'id': 'semi_realistic'},
    {'id': 'realistic'},
    {'id': 'diorama'},
    {'id': 'game_cg'},
    {'id': 'pixel_art'},
  ];

  Future<String?> _showStylePickerDialog() {
    final loaded = ref.read(imageStylesProvider).value ?? [];
    final styles = loaded.isNotEmpty
        ? loaded
        : List<Map<String, dynamic>>.from(_fallbackStyles());
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(
          AppLocalizations.of(context).gameStylePickerTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in styles)
                ListTile(
                  dense: true,
                  title: Text(
                    styleLabel(
                      AppLocalizations.of(context),
                      s['id'] as String?,
                    ),
                    style: TextStyle(color: context.colors.textPrimary),
                  ),
                  trailing: _selectedStyle == (s['id'] as String? ?? '')
                      ? Icon(
                          Icons.check,
                          color: context.colors.accent,
                          size: 18,
                        )
                      : null,
                  onTap: () => Navigator.pop(ctx, s['id'] as String?),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmMediaGen(String cost, {required String title}) async {
    final l10n = AppLocalizations.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: context.colors.dialogBg,
            title: Text(
              title,
              style: TextStyle(color: context.colors.textPrimary),
            ),
            content: Text(
              l10n.gameMediaGenConfirmContent(cost),
              style: TextStyle(color: context.colors.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  l10n.cancel,
                  style: TextStyle(color: context.colors.textTertiary),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.confirm),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _generateSceneImage(String sceneId) async {
    setState(() => _isGeneratingMedia = true);
    try {
      final res = await apiClient.generateSceneImage(
        instanceId: widget.instanceId,
        partyId: widget.partyId,
        sceneId: sceneId,
        style: _selectedStyle,
      );
      if (!mounted) return;
      final url = res['image_url'] as String? ?? '';
      final gemBalance = res['gem_balance'] as int?;
      if (gemBalance != null) {
        ref.read(userProvider.notifier).updateBalance(gem: gemBalance);
      }
      if (url.isNotEmpty) {
        setState(
          () => _sessionMedia.add({
            'url': url,
            'thumbnail_url': '',
            'type': 'image',
            'created_at': DateTime.now().toIso8601String(),
          }),
        );
      }
      final result = await FullscreenMediaOverlay.show(
        context: context,
        url: url,
        isVideo: false,
        showPartyShare: true,
      );
      if (result?.sharedToParty == true && mounted) {
        _shareMediaToParty(url: url, type: 'image');
      }
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.error is ApiException &&
          (e.error as ApiException).statusCode == 402) {
        _showStorePopup(AppLocalizations.of(context).gameInsufficientGem);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).gameImageGenFailed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingMedia = false);
    }
  }

  Future<void> _generateSceneVideo(String sceneId) async {
    setState(() => _isGeneratingVideo = true);
    try {
      final res = await apiClient.generateSceneVideo(
        instanceId: widget.instanceId,
        partyId: widget.partyId,
        sceneId: sceneId,
        style: _selectedStyle,
      );
      if (!mounted) return;
      final videoUrl = res['video_url'] as String? ?? '';
      final thumbnailUrl = res['thumbnail_url'] as String? ?? '';
      final gemBalance = res['gem_balance'] as int?;
      if (gemBalance != null) {
        ref.read(userProvider.notifier).updateBalance(gem: gemBalance);
      }
      if (videoUrl.isNotEmpty) {
        setState(
          () => _sessionMedia.add({
            'url': videoUrl,
            'thumbnail_url': thumbnailUrl,
            'type': 'video',
            'created_at': DateTime.now().toIso8601String(),
          }),
        );
      }
      final result = await FullscreenMediaOverlay.show(
        context: context,
        url: videoUrl,
        thumbnailUrl: thumbnailUrl,
        isVideo: true,
        showPartyShare: true,
      );
      if (result?.sharedToParty == true && mounted) {
        _shareMediaToParty(
          url: videoUrl,
          type: 'video',
          thumbnailUrl: thumbnailUrl,
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.error is ApiException &&
          (e.error as ApiException).statusCode == 402) {
        _showStorePopup(AppLocalizations.of(context).gameInsufficientGem);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).gameVideoGenErrorContent,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingVideo = false);
    }
  }

  Future<void> _shareMediaToParty({
    required String url,
    required String type,
    String thumbnailUrl = '',
  }) async {
    try {
      await apiClient.sharePartyMedia(
        widget.instanceId,
        widget.partyId,
        url: url,
        type: type,
        thumbnailUrl: thumbnailUrl,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context).multiGameplaySharedToParty)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context).multiGameplayShareFailed)));
      }
    }
  }

  Widget _buildStyleChip() {
    final currentLabel = styleLabel(
      AppLocalizations.of(context),
      _selectedStyle,
    );
    return Material(
      color: context.colors.scaffoldBg.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          final style = await _showStylePickerDialog();
          if (style != null && mounted) {
            setState(() => _selectedStyle = style);
            _saveStyle(style);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.palette_outlined,
                color: context.colors.accent,
                size: 14,
              ),
              const SizedBox(width: 4),
              Text(
                currentLabel,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.arrow_drop_down,
                color: context.colors.textDisabled,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaGenButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) {
    final disabled = onTap == null;
    return Material(
      color: context.colors.scaffoldBg.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLoading)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    color: context.colors.info,
                    strokeWidth: 2,
                  ),
                )
              else
                Icon(
                  icon,
                  color: disabled
                      ? context.colors.textHint
                      : context.colors.info,
                  size: 18,
                ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: disabled
                      ? context.colors.textHint
                      : context.colors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoGenButton() {
    final disabled = _isGeneratingMedia || _isGeneratingVideo;
    return Material(
      color: context.colors.scaffoldBg.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: disabled
            ? null
            : () async {
                final state = ref.read(multiGameProvider);
                final party = state.room?.parties[widget.partyId];
                final scene = party?.displayScene;
                if (scene == null) return;
                if (await _confirmMediaGen(
                  '10💎',
                  title: AppLocalizations.of(context).gameVideoGenTitle,
                )) {
                  _generateSceneVideo(scene.sceneId);
                }
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isGeneratingVideo)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    color: context.colors.info,
                    strokeWidth: 2,
                  ),
                )
              else
                Icon(
                  Icons.videocam_outlined,
                  color: disabled
                      ? context.colors.textHint
                      : context.colors.info,
                  size: 18,
                ),
              const SizedBox(width: 4),
              Text(
                _isGeneratingVideo
                    ? AppLocalizations.of(context).gameVideoMaxTime
                    : '10💎',
                style: TextStyle(
                  color: disabled
                      ? context.colors.textHint
                      : context.colors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── 행동 제출 ─────────────────────────────────────────────────

  Future<void> _submitChoice(int choiceId, String text) async {
    if (_submitting) return;
    _maybeShowInterstitialAd();
    _inputController.text = text;
    setState(() => _submitting = true);
    try {
      await ref
          .read(multiGameProvider.notifier)
          .submitAction(choiceId: choiceId);
    } finally {
      if (mounted) {
        // 제출된 텍스트를 입력창에 유지 (clear 제거)
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _submitCustomText() async {
    var text = _inputController.text.trim();
    if (text.isEmpty) return;
    if (_submitting) return;

    final state = ref.read(multiGameProvider);
    final party = state.room?.parties[widget.partyId];
    final room = state.room;
    if (party != null && room != null) {
      text = _wrapBareNames(text, party, room);
    }

    // 제출 후에도 텍스트 유지 (clear 제거)
    _maybeShowInterstitialAd();
    setState(() => _submitting = true);
    try {
      await ref.read(multiGameProvider.notifier).submitAction(customText: text);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _wrapBareNames(String text, Party party, MultiInstance room) {
    final npcNames = party.knownCharacters
        .map((c) => c.name)
        .where((n) => n.isNotEmpty)
        .toSet();
    final playerNicks = <String>{};
    for (final m in party.activeMembers) {
      final nick = room.roomPlayers[m.uid]?.nickname ?? '';
      if (nick.isNotEmpty) playerNicks.add(nick);
    }

    final allNames = {...npcNames, ...playerNicks}.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    if (allNames.isEmpty) return text;

    final nameAlts = allNames.map(RegExp.escape).join('|');
    final combined = RegExp(r'\{[^}]+\}|(' + nameAlts + ')');

    return text.replaceAllMapped(combined, (m) {
      if (m.group(1) == null) return m.group(0)!;
      final name = m.group(1)!;
      if (playerNicks.contains(name)) return '{nick:$name}';
      return '{npc:$name}';
    });
  }

  // ── 솔로 전환 ─────────────────────────────────────────────────

  Future<void> _toggleSolo() async {
    await ref.read(multiGameProvider.notifier).toggleSolo();
  }

  // ── 직접 입력 주소록 ──────────────────────────────────────────

  void _insertContact(String token) {
    final value = _inputController.value;
    final text = value.text;
    final selection = value.selection;
    // 커서가 유효하지 않으면(아직 포커스 전 등) 끝에 삽입
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final before = text.substring(0, start);
    final after = text.substring(end);
    final prefix = (before.isEmpty || before.endsWith(' ')) ? '' : ' ';
    final suffix = (after.isEmpty || after.startsWith(' ')) ? '' : ' ';
    final insert = '$prefix$token$suffix';
    final newText = '$before$insert$after';
    final cursor = start + insert.length;
    _inputController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  void _showContactsPicker(Party party, MultiInstance room) {
    final l10n = AppLocalizations.of(context);
    final npcs = party.knownCharacters;
    final members = party.activeMembers;

    // 충돌 감지: NPC 이름과 플레이어 닉네임이 겹치면 태그 필요
    final npcNames = npcs.map((c) => c.name).toSet();
    final playerNicks = <String>{};
    for (final m in members) {
      final nick = room.roomPlayers[m.uid]?.nickname ?? '';
      if (nick.isNotEmpty) playerNicks.add(nick);
    }
    final collisions = npcNames.intersection(playerNicks);

    showModalBottomSheet(
      context: context,
      backgroundColor: context.colors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            text,
            style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
          ),
        );
        Widget tile(String label, String token) => ListTile(
          dense: true,
          title: Text(
            label,
            style: TextStyle(color: context.colors.textPrimary),
          ),
          onTap: () {
            Navigator.pop(ctx);
            _insertContact(token);
          },
        );
        return SafeArea(
          child: (npcs.isEmpty && members.isEmpty)
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.gameMultiContactsEmpty,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.colors.textDisabled),
                  ),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        l10n.gameMultiContactsTitle,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (members.isNotEmpty)
                      header(l10n.gameMultiContactsPlayers),
                    ...members.map((m) {
                      final nick =
                          room.roomPlayers[m.uid]?.nickname ??
                          m.uid.substring(0, 6);
                      final hasCharName = m.characterName?.isNotEmpty ?? false;
                      final label = room.characterSelectionPublic && hasCharName
                          ? '$nick(${m.characterName})'
                          : (hasCharName ? m.characterName! : nick);
                      final token = collisions.contains(nick)
                          ? '{nick:$nick}'
                          : '{$nick}';
                      return tile(label, token);
                    }),
                    if (npcs.isNotEmpty) header(l10n.gameMultiContactsNpcs),
                    ...npcs.map((c) {
                      final token = collisions.contains(c.name)
                          ? '{npc:${c.name}}'
                          : '{${c.name}}';
                      return tile(c.name, token);
                    }),
                    const SizedBox(height: 8),
                  ],
                ),
        );
      },
    );
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(multiGameProvider);
    final uid = _myUid ?? '';
    final party = state.room?.parties[widget.partyId];
    final room = state.room;

    // 방이 없거나 파티가 없으면 로딩 오버레이
    if (room == null || party == null) {
      return Scaffold(
        backgroundColor: context.colors.cardBg,
        body: GameStartingOverlay(coverImageUrl: _contentThumbnailUrl),
      );
    }

    final timeLimitSec = room.turnTimeLimit;

    // 캐릭터 이미지 1회 로드 (파티 상태 아바타용)
    if (!_charImagesRequested) {
      _charImagesRequested = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _loadCharacterImages(room.contentId),
      );
    }

    // 토큰 검증용 유효 이름 세트 갱신 — 주소록/파티원 수가 바뀔 때만 재계산(매 씬 업데이트마다 재생성 방지)
    final validNamesSourceCount =
        party.knownCharacters.length + party.activeMembers.length;
    if (validNamesSourceCount != _lastValidNamesSourceCount) {
      _lastValidNamesSourceCount = validNamesSourceCount;
      _inputController.validNames = {
        ...party.knownCharacters.map((c) => c.name),
        ...party.activeMembers
            .map((m) => room.roomPlayers[m.uid]?.nickname ?? '')
            .where((n) => n.isNotEmpty),
      };
    }

    // 상태 변화 감지
    ref.listen<MultiGameState>(multiGameProvider, (prev, next) {
      // 룸 종료 감지
      if (next.room?.status == InstanceStatus.ended &&
          prev?.room?.status != InstanceStatus.ended &&
          mounted) {
        _showRoomEndedDialog();
        return;
      }

      final p = next.room?.parties[widget.partyId];
      final prevP = prev?.room?.parties[widget.partyId];
      if (p == null) return;

      // 투표 팝업 감지
      final vote = p.pendingVote;
      final prevVote = prevP?.pendingVote;
      if (vote != null && vote.voteId != prevVote?.voteId && mounted) {
        _showVoteDialog(vote, uid);
      }

      // 투표 결과 알림
      for (final v in p.activeVotes.values) {
        if (v.status != VoteStatus.pending &&
            !_resolvedVoteIds.contains(v.voteId)) {
          _resolvedVoteIds.add(v.voteId);
          if (mounted) _showVoteResultSnackbar(v);
        }
      }

      // 턴 변경 시에만 타이머 재시작 (첫 화면 수신 후에만 시작)
      if (timeLimitSec > 0 &&
          p.displayScene != null &&
          p.turnCount != _lastTurnCount) {
        _lastTurnCount = p.turnCount;
        _startTimeoutTimer(p, timeLimitSec);
        // 새 턴 시작 시 입력창 비우기
        _inputController.clear();
      }

      // 에러 처리
      final error = next.error;
      if (error != null && error != prev?.error && mounted) {
        switch (error.type) {
          case MultiGameErrorType.insufficientCoin:
            _showStorePopup(AppLocalizations.of(context).gameInsufficientCoin);
          case MultiGameErrorType.dailyLimitReached:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppLocalizations.of(context).gameDailyLimitReached,
                ),
                duration: const Duration(seconds: 4),
              ),
            );
          case MultiGameErrorType.gameInactive:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppLocalizations.of(context).gameMultiInactiveError,
                ),
              ),
            );
            Navigator.of(context).popUntil((route) => route.isFirst);
          case MultiGameErrorType.permissionDenied:
            // 조용히 무시
            break;
          case MultiGameErrorType.conflict:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(error.localizedMessage(context))),
            );
          case MultiGameErrorType.network:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).gameNetworkError),
              ),
            );
        }
        ref.read(multiGameProvider.notifier).clearError();
      }
      final warning = next.warningMessage;
      if (warning != null && !_shownWarnings.contains(warning) && mounted) {
        _shownWarnings.add(warning);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(warning)),
              ],
            ),
            backgroundColor: Colors.orange.shade800,
            duration: const Duration(seconds: 5),
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(multiGameProvider.notifier).clearWarning();
      }
      // 멀티 파티 씬 생성 실패 알림 (display_scene이 아니라 알림 채널로 전달됨).
      // errorNotificationId로 "이미 본 실패"인지 판단해, 재연결 등 무관한 스냅샷에서
      // 같은 알림이 다시 와도 중복 표시하지 않는다.
      final errorBody = next.room?.errorNotificationBody;
      final errorId = next.room?.errorNotificationId;
      if (errorBody != null &&
          errorId != null &&
          errorId != prev?.room?.errorNotificationId &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(errorBody)),
              ],
            ),
            backgroundColor: Colors.orange.shade800,
            duration: const Duration(seconds: 5),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });

    final scene = party.displayScene;
    final myMember = party.members[uid];
    final hasSoloScene = state.soloScene != null;
    final displayScene = hasSoloScene ? state.soloScene : scene;
    final isAsync = room.gameMode == 'async';
    final isSoloMode = myMember?.status == MemberStatus.solo;
    final soloEnabled = room.tempSoloAllowed;
    final otherMembers = party.members.values
        .where((m) => m.uid != uid && m.isActive)
        .toList();

    // 배경 URL 캐시: 로딩 중에도 이전 배경 유지
    final currentBgUrl = displayScene?.backgroundImageUrl ?? '';
    if (currentBgUrl.isNotEmpty) _lastBgUrl = currentBgUrl;
    final bgUrl = currentBgUrl.isNotEmpty ? currentBgUrl : _lastBgUrl;

    return Scaffold(
      backgroundColor: context.colors.scaffoldBg,
      // 직접 입력 중 빈 화면을 터치하면 키패드 닫기
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Stack(
          children: [
            // 배경 이미지 (로딩 중에도 이전 배경 유지)
            if (bgUrl.isNotEmpty)
              Positioned.fill(
                child: CachedNetworkImage(
                  imageUrl: bgUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => const SizedBox.shrink(),
                ),
              )
            else
              Positioned.fill(
                child: Container(color: context.colors.scaffoldBg),
              ),

            // 메인 레이아웃
            Column(
              children: [
                SizedBox(height: MediaQuery.of(context).padding.top),

                // 생성 메뉴 (화풍·이미지·비디오) — 진행현황행 위 좌측
                if (displayScene != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    child: Row(
                      children: [
                        _buildStyleChip(),
                        const SizedBox(width: 6),
                        _buildMediaGenButton(
                          icon: Icons.image_outlined,
                          label: '2💎',
                          isLoading: _isGeneratingMedia,
                          onTap: (_isGeneratingMedia || _isGeneratingVideo)
                              ? null
                              : () async {
                                  if (await _confirmMediaGen(
                                    '2💎',
                                    title: AppLocalizations.of(
                                      context,
                                    ).gameImageGenTitle,
                                  )) {
                                    _generateSceneImage(displayScene.sceneId);
                                  }
                                },
                        ),
                        const SizedBox(width: 6),
                        _buildVideoGenButton(),
                        if (room.isFreePlay) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: context.colors.warning.withValues(
                                alpha: 0.85,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              AppLocalizations.of(context).gameFreePlayBadge,
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                        const Spacer(),
                        Text(
                          AppLocalizations.of(context)
                              .multiGameplayTurnCount(party.turnCount.toString()),
                          style: TextStyle(
                            color: context.colors.textTertiary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                // 게임 진행현황 배지 (싱글/멀티, 모드, 시간제한, 솔로/개별)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.accent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          room.roomPlayers.length > 1
                              ? AppLocalizations.of(
                                  context,
                                ).gameMultiStatusMulti(
                                  room.roomPlayers.length.toString(),
                                )
                              : AppLocalizations.of(
                                  context,
                                ).gameMultiStatusSingle,
                          style: TextStyle(
                            color: context.colors.accent,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isAsync
                              ? Colors.orangeAccent.withOpacity(0.15)
                              : Colors.blueAccent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isAsync
                              ? AppLocalizations.of(context).multiGameplayRealtimeMode
                              : AppLocalizations.of(context).multiGameplayTurnBasedMode,
                          style: TextStyle(
                            color: isAsync
                                ? Colors.orangeAccent
                                : Colors.blueAccent,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      if (timeLimitSec > 0 && !isAsync) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: context.colors.inputBg,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.timer,
                                color: context.colors.iconSecondary,
                                size: 10,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                timeLimitSec >= 3600
                                    ? AppLocalizations.of(context)
                                        .durationHoursLabel((timeLimitSec ~/ 3600).toString())
                                    : AppLocalizations.of(context)
                                        .durationMinutesLabel((timeLimitSec ~/ 60).toString()),
                                style: TextStyle(
                                  color: context.colors.textTertiary,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (isSoloMode || room.individualActivityAllowed) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isSoloMode
                                        ? Colors.orangeAccent
                                        : Colors.blueAccent)
                                    .withOpacity(0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSoloMode ? Icons.person : Icons.alt_route,
                                color: isSoloMode
                                    ? Colors.orangeAccent
                                    : Colors.blueAccent,
                                size: 10,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                isSoloMode
                                    ? AppLocalizations.of(
                                        context,
                                      ).gameMultiModeSolo
                                    : AppLocalizations.of(
                                        context,
                                      ).gameMultiModeIndividual,
                                style: TextStyle(
                                  color: isSoloMode
                                      ? Colors.orangeAccent
                                      : Colors.blueAccent,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // 동기 모드 방 전체 큐 현황
                if (!isAsync) _buildRoomQueueBar(room, widget.partyId),

                // 타이머
                if (timeLimitSec > 0 && !isAsync)
                  TurnTimerWidget(
                    timerState: party.timerState,
                    timeLimitSec: timeLimitSec,
                    // 솔로: 개인 제출 / 그 외(동기·개별활동): 모든 파티원 제출 완료 시
                    submitted: isSoloMode
                        ? (myMember?.actionSubmitted ?? false)
                        : party.allSubmitted,
                  ),

                // 장면 영역 (파티 상태 바 + 씬, 우측 플로팅 버튼은 턴 타이머 바로 아래부터)
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Column(
                          children: [
                            // 파티 상태 바 (턴 타이머 아래)
                            _buildPartyStatusBar(party, room, uid),
                            Expanded(
                              child: party.displaySceneStatus == 'error'
                                  ? Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.error_outline,
                                            color: Colors.redAccent,
                                            size: 40,
                                          ),
                                          SizedBox(height: 12),
                                          Text(
                                            AppLocalizations.of(context)
                                                .multiGameplaySceneGenerationFailed,
                                            style: TextStyle(
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            AppLocalizations.of(context)
                                                .multiGameplayResubmitAction,
                                            style: TextStyle(
                                              color:
                                                  context.colors.textTertiary,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : displayScene != null
                                  ? Stack(
                                      children: [
                                        _buildSceneView(
                                          displayScene,
                                          state.isWaiting,
                                          showChoices: true,  // 항상 선택지 표시
                                          isSubmitted: myMember?.actionSubmitted ?? false,
                                        ),
                                      ],
                                    )
                                  : Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          CircularProgressIndicator(
                                            color: context.colors.textTertiary,
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            AppLocalizations.of(
                                              context,
                                            ).gameMultiSceneLoading,
                                            style: TextStyle(
                                              color:
                                                  context.colors.textTertiary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                      // 우측 메뉴 (턴 타이머 아래): 알림·채팅·추방·솔로·나가기
                      Positioned(
                        top: 4,
                        right: 8,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _GameFloatButton(
                              icon: Icons.menu,
                              label: 'Menu',
                              active: _menuExpanded,
                              onTap: () => setState(() {
                                _menuExpanded = !_menuExpanded;
                              }),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                              child: _menuExpanded
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        const SizedBox(height: 6),
                                        _GameFloatButton(
                                          icon: Icons.notifications_outlined,
                                          label: AppLocalizations.of(
                                            context,
                                          ).notificationPanelTitle,
                                          active: _notiOpen,
                                          onTap: () => setState(() {
                                            _notiOpen = !_notiOpen;
                                            if (_notiOpen) _chatOpen = false;
                                          }),
                                        ),
                                        const SizedBox(height: 6),
                                        _GameFloatButton(
                                          icon: Icons.message_outlined,
                                          label: AppLocalizations.of(
                                            context,
                                          ).gameMultiChatTitle,
                                          active: _chatOpen,
                                          showDot: _hasUnread && !_chatOpen,
                                          onTap: () => setState(() {
                                            _chatOpen = !_chatOpen;
                                            if (_chatOpen) {
                                              _hasUnread = false;
                                              _notiOpen = false;
                                            }
                                          }),
                                        ),
                                        if (party.leaderUid == uid &&
                                            otherMembers.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          _GameFloatButton(
                                            icon: Icons.person_remove,
                                            label: AppLocalizations.of(
                                              context,
                                            ).gameMultiExpelVoteButton,
                                            onTap: () => _showExpelDialog(
                                              otherMembers,
                                              room,
                                            ),
                                          ),
                                        ],
                                        if (soloEnabled) ...[
                                          const SizedBox(height: 6),
                                          _GameFloatButton(
                                            icon: isSoloMode
                                                ? Icons.person
                                                : Icons.group,
                                            label: isSoloMode
                                                ? AppLocalizations.of(
                                                    context,
                                                  ).gameMultiReturnToParty
                                                : AppLocalizations.of(
                                                    context,
                                                  ).gameMultiSwitchToSolo,
                                            active: isSoloMode,
                                            activeColor: Colors.orangeAccent,
                                            loading: state.isTogglingSolo,
                                            onTap: _toggleSolo,
                                          ),
                                        ],
                                        const SizedBox(height: 6),
                                        _GameFloatButton(
                                          icon: Icons.meeting_room_outlined,
                                          label: AppLocalizations.of(
                                            context,
                                          ).gameMultiExitMenuTitle,
                                          onTap: _showExitMenu,
                                        ),
                                      ],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 행동 입력 / 대기 상태
                if (displayScene != null)
                  _buildActionArea(myMember, party, room, state.isWaiting),
              ],
            ),

            // 패널 오버레이 닫기
            if (_chatOpen || _notiOpen)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() {
                    _chatOpen = false;
                    _notiOpen = false;
                  }),
                  child: Container(color: Colors.transparent),
                ),
              ),
            // 채팅 패널 (항상 마운트, 폴링 유지)
            Positioned(
              right: 0,
              top: MediaQuery.of(context).padding.top,
              bottom: 0,
              width: MediaQuery.of(context).size.width * 0.85,
              child: Offstage(
                offstage: !_chatOpen,
                child: PartyChatPanel(
                  instanceId: widget.instanceId,
                  partyId: widget.partyId,
                  room: room,
                  myUid: uid,
                  sessionMedia: _sessionMedia,
                  onNewMessage: () {
                    if (!_chatOpen) setState(() => _hasUnread = true);
                  },
                ),
              ),
            ),
            // 알림 패널
            Positioned(
              right: 0,
              top: MediaQuery.of(context).padding.top,
              bottom: 0,
              width: MediaQuery.of(context).size.width * 0.85,
              child: Offstage(
                offstage: !_notiOpen,
                child: NotificationPanel(instanceId: widget.instanceId),
              ),
            ),

            // 첫 화면 로딩 중 — 커버 이미지 위 준비 메시지 + 화면 비활성화
            // room.status가 waiting이거나 displayScene이 없으면 로딩 표시
            if ((room.status == InstanceStatus.waiting || displayScene == null) &&
                party.displaySceneStatus != 'error')
              Positioned.fill(
                child: AbsorbPointer(
                  child: GameStartingOverlay(
                    coverImageUrl: _contentThumbnailUrl,
                  ),
                ),
              ),

            // 파티 나가기 처리 중 — 로딩 표시 (상단바)
            if (_leavingParty)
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
      ),
    );
  }

  Widget _buildPartyStatusBar(Party party, MultiInstance room, String myUid) {
    return PartyStatusBar(
      party: party,
      room: room,
      myUid: myUid,
      characterImages: _characterImages,
    );
  }

  Widget _buildSceneView(
    GameScene scene,
    bool isWaiting, {
    bool showChoices = false,
    bool isSubmitted = false,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 상황 설명
          if (scene.situation.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.colors.scaffoldBg.withValues(
                  alpha:
                      Theme.of(context).brightness == Brightness.light
                      ? 0.55
                      : 0.85,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                scene.situation,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          // 행동 결과
          if (scene.outcomeDescription != null &&
              scene.outcomeDescription!.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: context.colors.scaffoldBg.withValues(
                  alpha: Theme.of(context).brightness == Brightness.light
                      ? 0.55
                      : 0.85,
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: context.colors.warning.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                scene.outcomeDescription!,
                style: TextStyle(
                  color: context.colors.warning,
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
          ],
          // 대화
          if (scene.dialogue.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colors.scaffoldBg.withValues(alpha: 0.54),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.colors.divider),
              ),
              child: Text(
                scene.dialogue,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 15,
                  height: 1.6,
                ),
              ),
            ),
          // 선택지 (직접 입력 제외, 본문과 함께 스크롤)
          if (showChoices &&
              scene.choices != null &&
              scene.choices!.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...scene.choices!.map(
              (c) {
                // 일일 한도를 다 쓰면 다음 행동을 고를 수 없다. 이미 제출한
                // 턴을 고쳐 내는 것은 한도를 다시 쓰지 않으므로 제외한다.
                final isDisabled = _submitting || isSubmitted || isWaiting ||
                    (!isSubmitted && _dailyExhausted);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: isDisabled
                          ? null
                          : () => _submitChoice(c.id, c.text),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: context.colors.scaffoldBg.withValues(
                          alpha: 0.50,
                        ),
                        disabledBackgroundColor: context.colors.scaffoldBg.withValues(
                          alpha: 0.30,
                        ),
                        side: BorderSide(
                          color: isDisabled
                              ? context.colors.divider
                              : context.colors.border,
                        ),
                        foregroundColor: isDisabled
                            ? context.colors.border
                            : context.colors.textPrimary,
                        disabledForegroundColor: context.colors.textDisabled,
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text(c.text)),
                          const SizedBox(width: 8),
                          Text(
                            (ref.read(multiGameProvider).room?.isFreePlay ??
                                    false)
                                ? '🪙5'
                                : AppLocalizations.of(context).gameChoiceCost,
                            style: TextStyle(
                              color: context.colors.textTertiary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // ── 방 전체 동기 큐 현황 바 ──────────────────────────────────────

  Widget _buildRoomQueueBar(MultiInstance room, String myPartyId) {
    final qs = room.syncQueueStatus;
    if (qs.total <= 1) return const SizedBox.shrink();
    final queuedIds = room.turnQueue.map((q) => q.actorId).toSet();
    final allQueued = qs.queued == qs.total && qs.total > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: context.colors.cardBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                AppLocalizations.of(context).gameMultiPartySubmit(
                  qs.queued.toString(),
                  qs.total.toString(),
                ),
                style: TextStyle(
                  color: context.colors.textTertiary,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              if (allQueued)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: context.colors.info,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppLocalizations.of(context).gameMultiProcessingStart,
                      style: TextStyle(
                        color: context.colors.info,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: room.activeParties.map((e) {
              final pid = e.key;
              final isQueued = queuedIds.contains(pid);
              final isMyParty = pid == myPartyId;
              final label = _partyLabel(pid, e.value, room);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isQueued
                      ? Colors.greenAccent.withOpacity(0.15)
                      : context.colors.textPrimary.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isMyParty
                        ? Colors.purpleAccent.withOpacity(0.5)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isQueued
                          ? Icons.check_circle_outline
                          : Icons.hourglass_empty,
                      size: 11,
                      color: isQueued
                          ? context.colors.success
                          : context.colors.border,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: isQueued
                            ? context.colors.success
                            : context.colors.textDisabled,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _partyLabel(String partyId, Party party, MultiInstance room) {
    final firstMember = party.members.values.firstOrNull;
    if (firstMember == null) {
      return partyId.length > 6 ? partyId.substring(0, 6) : partyId;
    }
    final nick = room.roomPlayers[firstMember.uid]?.nickname ?? '';
    return nick.isNotEmpty
        ? nick
        : (partyId.length > 6 ? partyId.substring(0, 6) : partyId);
  }

  // ── 행동 입력 통합 영역 ────────────────────────────────────────

  Widget _buildActionArea(
    PartyMember? myMember,
    Party party,
    MultiInstance room,
    bool isWaiting,
  ) {
    final alreadySubmitted = myMember?.actionSubmitted == true;
    final isWaitingOrSubmitted = alreadySubmitted || isWaiting;
    // isWaitingOrSubmitted는 "제출 완료" 체크 표시와 대기 배너까지 바꾼다.
    // 한도 소진은 제출한 적이 없으므로 입력만 막는 플래그를 따로 둔다.
    final inputBlocked =
        isWaitingOrSubmitted || (!alreadySubmitted && _dailyExhausted);

    // 입력 UI (항상 표시)
    return Container(
      color: context.colors.scaffoldBg,
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 일일 한도 소진 — 입력이 왜 막혔는지 알려준다. 제출·대기 배너가
          // 있을 때는 그쪽이 우선이라 겹치지 않게 뺀다.
          if (inputBlocked && !isWaitingOrSubmitted)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: context.colors.scaffoldBg.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.colors.warning),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.hourglass_disabled,
                      size: 14, color: context.colors.warning),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      AppLocalizations.of(context).gameDailyLimitReached,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: context.colors.warning, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          // 대기 중 메시지 (입력창 위)
          if (isWaitingOrSubmitted)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: BoxDecoration(
                color: context.colors.scaffoldBg.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: context.colors.divider,
                  width: 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: context.colors.textTertiary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppLocalizations.of(context).gameMultiActionSubmitted,
                        style: TextStyle(color: context.colors.textTertiary),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                  if (alreadySubmitted) ...[
                    const SizedBox(height: 4),
                    Builder(
                      builder: (context) {
                        final waitingMembers = party.activeMembers
                            .where((m) => !m.actionSubmitted)
                            .map(
                              (m) => room.roomPlayers[m.uid]?.nickname ??
                                  m.uid.substring(0, 6),
                            )
                            .toList();
                        if (waitingMembers.isEmpty) return const SizedBox.shrink();
                        return Text(
                          AppLocalizations.of(context)
                              .gameMultiWaitingFor(waitingMembers.join(', ')),
                          style: TextStyle(
                            color: context.colors.textDisabled,
                            fontSize: 12,
                          ),
                          textAlign: TextAlign.center,
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),

          // 입력창 (항상 표시)
          Row(
            children: [
              IconButton(
                icon: Icon(
                  Icons.contacts_outlined,
                  color: _submitting
                      ? context.colors.border
                      : context.colors.textSecondary,
                ),
                tooltip: AppLocalizations.of(context).gameMultiContactsTitle,
                onPressed: _submitting || inputBlocked
                    ? null
                    : () => _showContactsPicker(party, room),
              ),
              Expanded(
                child: TextField(
                  controller: _inputController,
                  enabled: !_submitting && !inputBlocked,
                  style: TextStyle(color: context.colors.textPrimary),
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  minLines: 1,
                  maxLines: 5,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).gameMultiCustomInputHint,
                    hintStyle: TextStyle(color: context.colors.textDisabled),
                    filled: true,
                    fillColor: context.colors.divider,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: _submitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.colors.border,
                        ),
                      )
                    : Icon(
                        isWaitingOrSubmitted ? Icons.check : Icons.send,
                        color: isWaitingOrSubmitted
                            ? context.colors.success
                            : context.colors.textSecondary,
                      ),
                onPressed: _submitting || inputBlocked
                    ? null
                    : _submitCustomText,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── 나가기 메뉴 ───────────────────────────────────────────────

  void _showExitMenu() {
    final room = ref.read(multiGameProvider).room;
    final isHost = room?.isHost(_myUid ?? '') == true;
    final l10n = AppLocalizations.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: context.colors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: context.colors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                l10n.gameMultiExitMenuTitle,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            Divider(color: context.colors.divider),
            ListTile(
              leading: Icon(Icons.logout, color: context.colors.info),
              title: Text(
                l10n.gameMultiExitTemporary,
                style: TextStyle(color: context.colors.textPrimary),
              ),
              subtitle: Text(
                l10n.gameMultiExitTemporaryDesc,
                style: TextStyle(
                  color: context.colors.textDisabled,
                  fontSize: 12,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
            ),
            ListTile(
              leading: Icon(Icons.exit_to_app, color: context.colors.error),
              title: Text(
                isHost ? l10n.gameMultiExitEnd : l10n.gameMultiExitLeave,
                style: TextStyle(color: context.colors.textPrimary),
              ),
              subtitle: Text(
                isHost
                    ? l10n.gameMultiExitEndDesc
                    : l10n.gameMultiExitLeaveDesc,
                style: TextStyle(
                  color: context.colors.textDisabled,
                  fontSize: 12,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _confirmEndGame();
              },
            ),
            if (room != null)
              ListTile(
                leading: const Icon(
                  Icons.flag_outlined,
                  color: Colors.orangeAccent,
                ),
                title: Text(
                  l10n.supportReport,
                  style: TextStyle(color: context.colors.textPrimary),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showReportMemberPicker(room);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showReportMemberPicker(MultiInstance room) {
    final l10n = AppLocalizations.of(context);
    final others = room.roomPlayers.entries
        .where((e) => e.key != (_myUid ?? ''))
        .toList();
    if (others.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.reportUserTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: others.map((e) {
            final nick = e.value.nickname.isNotEmpty
                ? e.value.nickname
                : e.key.substring(0, 6);
            return ListTile(
              title: Text(
                nick,
                style: TextStyle(color: context.colors.textPrimary),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _reportMember(room.instanceId, e.key, nick);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _reportMember(String instanceId, String uid, String nick) async {
    final l10n = AppLocalizations.of(context);
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.reportUserTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.reportUserConfirm(nick),
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLength: 200,
              maxLines: 2,
              style: TextStyle(color: context.colors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.supportReportHint,
                hintStyle: TextStyle(
                  color: context.colors.textDisabled,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.reportSubmitLabel,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await apiClient.reportMultiUser(
        instanceId,
        uid,
        reason: reasonCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.reportSuccessWithNote)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.reportFailed)));
      }
    }
  }

  void _confirmEndGame() {
    final room = ref.read(multiGameProvider).room;
    final isHost = room?.isHost(_myUid ?? '') == true;
    final l10n = AppLocalizations.of(context);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          isHost
              ? l10n.gameMultiExitEndConfirmTitle
              : l10n.gameMultiExitLeaveConfirmTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          isHost
              ? l10n.gameMultiExitEndConfirmMessage
              : l10n.gameMultiExitLeaveConfirmMessage,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              l10n.cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final contentId = room?.contentId ?? '';
              setState(() => _leavingParty = true);
              bool shouldRate = false;
              try {
                if (isHost) {
                  shouldRate = await ref
                      .read(multiGameProvider.notifier)
                      .endGame();
                } else {
                  shouldRate = await ref
                      .read(multiGameProvider.notifier)
                      .leaveParty();
                }
              } finally {
                if (mounted) setState(() => _leavingParty = false);
              }
              if (mounted && shouldRate && contentId.isNotEmpty) {
                await _showRatingDialog(contentId);
              }
              ref.invalidate(gameSessionsProvider);
              if (mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
            child: Text(
              isHost ? l10n.gameMultiExitEnd : l10n.gameMultiExitLeave,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showRatingDialog(String contentId) async {
    final l10n = AppLocalizations.of(context);
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.gameRatingDialogTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: RatingStarsWidget(
          contentId: contentId,
          onRated: () {
            Future.delayed(const Duration(milliseconds: 500), () {
              if (dctx.mounted && Navigator.canPop(dctx)) Navigator.pop(dctx);
            });
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (dctx.mounted && Navigator.canPop(dctx)) Navigator.pop(dctx);
            },
            child: Text(
              l10n.gameRatingLater,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  void _showRoomEndedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(AppLocalizations.of(context).gameMultiRoomEndedTitle),
        content: Text(
          AppLocalizations.of(context).gameMultiRoomEndedMessage,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
            child: Text(AppLocalizations.of(context).confirm),
          ),
        ],
      ),
    );
  }

  void _showStorePopup(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(AppLocalizations.of(context).gameStorePopupTitle),
        content: Text(
          message,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StoreScreen()),
              );
            },
            child: Text(AppLocalizations.of(context).gameStorePopupCharge),
          ),
        ],
      ),
    );
  }

  void _showVoteResultSnackbar(PartyVote vote) {
    final l10n = AppLocalizations.of(context);
    final isExpel = vote.type == VoteType.expel;
    final approved = vote.status == VoteStatus.approved;
    final label = isExpel ? l10n.multiGameplayExpelVote : l10n.multiGameplayJoinRequest;
    final result = approved ? l10n.multiGameplayApproved : l10n.multiGameplayRejected;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label $result'),
        backgroundColor: approved ? Colors.green.shade800 : Colors.red.shade800,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showExpelDialog(List<PartyMember> members, MultiInstance room) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).multiGameplayExpelVote,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: members.map((m) {
            final nick = room.roomPlayers[m.uid]?.nickname ?? '';
            final label = nick.isNotEmpty ? nick : m.uid.substring(0, 8);
            return ListTile(
              title: Text(
                label,
                style: TextStyle(color: context.colors.textPrimary),
              ),
              onTap: () {
                Navigator.pop(context);
                ref.read(multiGameProvider.notifier).proposeExpel(m.uid);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showVoteDialog(PartyVote vote, String myUid) {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => VoteDialog(
        vote: vote,
        myUid: myUid,
        onRespond: (response) {
          ref
              .read(multiGameProvider.notifier)
              .respondToVote(vote.voteId, response);
          Navigator.of(context).pop();
        },
      ),
    );
  }
}

/// 멀티 게임플레이 우상단 플로팅 버튼 (작품 편집 float index와 동일 디자인).
class _GameFloatButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool showDot;
  final bool loading;
  final VoidCallback onTap;
  final Color? activeColor;
  const _GameFloatButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.showDot = false,
    this.loading = false,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final highlight = activeColor ?? context.colors.accent;
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: loading ? null : onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.colors.cardBg.withValues(alpha: 0.9),
                shape: BoxShape.circle,
                border: Border.all(
                  color: active
                      ? highlight
                      : context.colors.border.withValues(alpha: 0.3),
                ),
              ),
              child: loading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          active ? highlight : context.colors.textSecondary,
                        ),
                      ),
                    )
                  : Icon(
                      icon,
                      size: 18,
                      color: active ? highlight : context.colors.textSecondary,
                    ),
            ),
            if (showDot)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: Colors.redAccent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
