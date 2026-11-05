import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../core/ugc_pref_keys.dart';
import '../l10n/app_localizations.dart';
import '../models/event_enums.dart';
import '../providers/image_styles_provider.dart';
import '../providers/user_provider.dart';
import '../widgets/fullscreen_media_overlay.dart';
import '../widgets/moderation_dialog.dart';
import '../services/audio_manager.dart';
import 'character_model3d_screen.dart';
import 'package:just_audio/just_audio.dart';

part 'ugc_creation_models.dart';
part 'ugc_creation_parsers.dart';
part 'ugc_creation_widgets.dart';
part 'ugc_creation_bgm_widgets.dart';

class UGCCreationScreen extends ConsumerStatefulWidget {
  final String? contentId;

  const UGCCreationScreen({super.key, this.contentId});

  @override
  ConsumerState<UGCCreationScreen> createState() => _UGCCreationScreenState();
}

class _UGCCreationScreenState extends ConsumerState<UGCCreationScreen> {
  final _titleCtrl = TextEditingController();
  final _synopsisCtrl = TextEditingController();
  final _contextCtrl = TextEditingController();
  final _eraCtrl = TextEditingController();
  final _gameRulesCtrl = TextEditingController();
  final _scrollController = ScrollController();

  final _keyCharacters = GlobalKey();
  final _keyRelationships = GlobalKey();
  final _keyEvents = GlobalKey();
  final _keyAudio = GlobalKey();
  final _keyEval = GlobalKey();

  final List<_CharacterInput> _characters = [
    _CharacterInput()..isProtagonist = true,
  ];
  final List<_RelationshipInput> _relationships = [];
  final List<_EventInput> _events = [];

  bool _menuExpanded = true;
  bool _isLoading = false;
  bool _isMerging = false;
  bool _isSaving = false;
  bool _isGeneratingCover = false;
  bool _isGeneratingThemeBgm = false;
  final Set<String> _generatingCharBgmKeys = {};
  // 음성 미리듣기: 문장·톤·성별·연령 단위 캐시(피치/속도는 로컬 적용이라 키에서 제외).
  final Map<String, List<int>> _voicePreviewCache = {};
  final Set<int> _previewingVoiceIndices = {};
  final Random _voicePreviewRand = Random();
  final Set<int> _generatingCharacterIndices = {};
  final Set<int> _generatingCloseupIndices = {};
  bool _isExtractingStructure = false;
  String? _deletingEpisodeId;
  bool _isPaidExtracting = false;
  // 편집 진입 시 이미 백그라운드에서 진행 중이던 추출을 이어서 구독하는 경우에만 true.
  // 화면 전체 입력을 잠그고 진행 상황을 전면에 표시하는 데 쓰인다.
  bool _entryExtractionLocked = false;
  String _paidExtractStage =
      ''; // '' | 'scene_extraction' | 'event_determination' | 'event_relationship'
  int _paidExtractProcessed = 0;
  int _paidExtractTotal = 0;
  bool _paidExtractionComplete = false;
  int _paidExtractEventCount = 0;
  int _paidExtractCharCount = 0;
  bool _isContextExpanded = false; // 원본 텍스트 창 접어놓기 기본값 (펼쳐서 편집)
  bool _isAdult = false;
  bool? _isAppropriate;
  bool _isPublished = false;
  bool _hasChanges = false;
  bool _hasEntrySnapshot = false;
  bool _editUnlocked = false;
  String? _contentId;
  String _contentStatus = 'draft';
  Map<String, dynamic>? _evalResult;
  DateTime? _nextEvaluationAt;
  Timer? _saveTimer;
  int _structureRevision = 0;
  int _maxPlayers = 1;
  String _gameMode = 'sync';
  int _turnTimeLimit = 0;
  String _timeoutChange = 'none';
  bool _allowLateJoin = false;
  int _partySizeLimit = 1;
  bool _allowPartyChange = false;
  bool _individualActivityAllowed = false;
  bool _tempSoloAllowed = false;
  String _characterSelection = 'player';
  bool _characterSelectionPublic = true;
  String? _coverImageUrl;
  String _conflictResolution = 'host';
  String _backgroundTimeOfDay = 'midnight';
  String _backgroundSpecial = 'none';
  String _backgroundDescription = '기본 배경';

  // 에피소드 생성
  final List<_EpisodeInfo> _episodes = [];
  bool _isGeneratingEpisode = false;
  bool _isRegeneratingEpisode = false;
  String _episodeGenStage = '';
  final _episodeDirectionCtrl = TextEditingController();

  // 오디오 설정 (전체 카탈로그 아이템 맵 저장 — 소유 여부 확인 포함)
  List<Map<String, dynamic>> _audioCatalog = [];
  Map<String, dynamic>? _themeBgmItem;

  @override
  void initState() {
    super.initState();
    _contextCtrl.addListener(() {
      setState(() {});
      _scheduleSave();
    });
    _synopsisCtrl.addListener(() {
      setState(() {});
      _scheduleSave();
    });
    _titleCtrl.addListener(_scheduleSave);
    _eraCtrl.addListener(_scheduleSave);
    _titleCtrl.addListener(_onContentChanged);
    _synopsisCtrl.addListener(_onContentChanged);
    _contextCtrl.addListener(_onContentChanged);

    if (widget.contentId != null) {
      _loadExistingContent(isEntry: true);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadDraft());
    }
    _loadAudioCatalog();
  }

  Future<void> _loadAudioCatalog() async {
    try {
      final items = await apiClient.getAudioCatalog();
      if (mounted) setState(() => _audioCatalog = items);
      _resolveBgmFromCatalog();
    } catch (_) {}
  }

  /// url만 가진 BGM 항목을 _audioCatalog와 매칭하여 item_id 등 전체 정보로 치환
  void _resolveBgmFromCatalog() {
    if (_audioCatalog.isEmpty) return;
    Map<String, dynamic>? resolve(Map<String, dynamic>? raw) {
      if (raw == null || raw['item_id'] != null) return raw;
      final url = raw['url'] as String?;
      if (url == null || url.isEmpty) return raw;
      final match = _audioCatalog.firstWhere(
        (i) => i['url'] == url,
        orElse: () => <String, dynamic>{},
      );
      return match.isEmpty ? raw : match;
    }

    setState(() {
      _themeBgmItem = resolve(_themeBgmItem);
      for (final c in _characters) {
        for (final key in c.emotionBgmItems.keys.toList()) {
          c.emotionBgmItems[key] = resolve(c.emotionBgmItems[key]);
        }
      }
    });
  }

  /// 미구입 선택 항목 존재 시 사용자에게 확인. true → 계속 진행, false → 취소
  Future<bool> _confirmUnownedItems() async {
    final unowned = _selectedUnownedItems();
    if (unowned.isEmpty) return true;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).ugcUnownedItemsTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).ugcUnownedItemsDesc,
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            ...unowned.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      color: context.colors.warning,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      // 수정 후 (큰따옴표 활용)
                      child: Text(
                        "${item['_label']}: ${item['name'] ?? ''}",
                        style: TextStyle(
                          color: context.colors.textTertiary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.accent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcUnownedItemsExclude,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );

    if (proceed == true) {
      // 미구입 항목 제거
      setState(() {
        if (_themeBgmItem != null && _themeBgmItem!['owned'] != true) {
          _themeBgmItem = null;
        }
        for (final c in _characters) {
          for (final key in c.emotionBgmItems.keys.toList()) {
            final item = c.emotionBgmItems[key];
            if (item != null && item['owned'] != true) {
              c.emotionBgmItems[key] = null;
            }
          }
        }
      });
      return true;
    }
    return false;
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    ref.read(audioManagerProvider).stopBgm(); // 화면 이탈 시 미리듣기 정지
    _titleCtrl.dispose();
    _synopsisCtrl.dispose();
    _contextCtrl.dispose();
    _eraCtrl.dispose();
    _episodeDirectionCtrl.dispose();
    _gameRulesCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ── 임시저장 ──────────────────────────────────────────────

  void _scheduleSave() {
    _hasChanges = true;
    _saveTimer?.cancel();
    if (_contentId != null) {
      // 이미 서버에 저장된 콘텐츠(등록 전) — 주기적으로 서버에 자동 저장한다.
      _saveTimer = Timer(const Duration(seconds: 5), _autoSavePersisted);
    } else {
      _saveTimer = Timer(const Duration(seconds: 2), _saveDraft);
    }
  }

  /// 등록 전 콘텐츠를 서버에 주기적으로 자동 저장한다 (best-effort).
  Future<void> _autoSavePersisted() async {
    if (!_hasChanges || _isRegistrationLocked || _contentId == null) return;
    try {
      if (_isPublished) {
        await apiClient.updateContent(_contentId!, _buildUpdatePayload());
      } else {
        await apiClient.saveContentDraft(_buildContentPayload(draft: true));
      }
      _hasChanges = false;
    } catch (_) {
      // best-effort periodic autosave; retried on next change
    }
  }

  void _onContentChanged() {
    if (!_hasChanges) {
      setState(() => _hasChanges = true);
    }
  }

  /// 저장되지 않은 수정사항이 있을 때 화면을 떠나기 전 확인.
  /// 반환: 'restore' (스냅샷 복원 후 나가기), 'leave' (그냥 나가기), null (취소)
  Future<String?> _confirmDiscardOrRestore() async {
    final l10n = AppLocalizations.of(context);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.ugcLeaveConfirmTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          _hasEntrySnapshot
              ? l10n.ugcLeaveConfirmMessageWithRestore
              : l10n.ugcLeaveConfirmMessage,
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
          if (_hasEntrySnapshot)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'restore'),
              child: Text(
                l10n.ugcRestoreSnapshotButton,
                style: TextStyle(color: context.colors.warning),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'leave'),
            child: Text(
              l10n.ugcLeaveWithoutSaveButton,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveBeforeLeave() async {
    try {
      if (_isPublished && _contentId != null) {
        await apiClient.updateContent(_contentId!, _buildUpdatePayload());
      } else {
        await apiClient.saveContentDraft(_buildContentPayload(draft: true));
      }
    } catch (_) {
      // best-effort save before leaving
    }
  }

  Future<void> _saveDraft() async {
    // 저장(saved) 이상으로 진행된 콘텐츠는 더 이상 "이어서 작성" 대상 임시저장이 아닙니다.
    if (_contentStatus != 'draft') {
      await _clearDraft();
      return;
    }
    if (_titleCtrl.text.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPrefTitle, _titleCtrl.text);
    await prefs.setString(_kPrefSynopsis, _synopsisCtrl.text);
    await prefs.setString(_kPrefContext, _contextCtrl.text);
    await prefs.setString(
      _kPrefCharacters,
      jsonEncode(_buildCharactersDraftPayload()),
    );
    await prefs.setString(
      _kPrefRelationships,
      jsonEncode(_buildRelationshipsPayload()),
    );
    await prefs.setString(_kPrefEvents, jsonEncode(_buildEventsPayload()));
    if (_contentId != null) {
      await prefs.setString(_kPrefContentId, _contentId!);
    }
  }

  Future<void> _loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final title = prefs.getString(_kPrefTitle);
    if (title == null || title.isEmpty) return;
    if (!mounted) return;

    final resume = await _confirmResumeDraft();
    if (resume != true) {
      await _clearDraft();
      return;
    }
    if (!mounted) return;

    _titleCtrl.text = title;
    _synopsisCtrl.text = prefs.getString(_kPrefSynopsis) ?? '';
    _contextCtrl.text = prefs.getString(_kPrefContext) ?? '';
    _contentId = prefs.getString(_kPrefContentId);
    _restoreDraftStructure(
      charactersJson: prefs.getString(_kPrefCharacters),
      relationshipsJson: prefs.getString(_kPrefRelationships),
      eventsJson: prefs.getString(_kPrefEvents),
    );
  }

  /// 임시저장된 작품이 있을 때 이어서 작성할지, 새로 작성할지 사용자에게 확인합니다.
  Future<bool?> _confirmResumeDraft() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(ctx).ugcDraftFoundTitle,
          style: TextStyle(
            color: context.colors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          AppLocalizations.of(ctx).ugcDraftFoundDesc,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(ctx).ugcDraftFoundNew,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.accent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(ctx).ugcDraftFoundResume,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kPrefTitle);
    await prefs.remove(_kPrefSynopsis);
    await prefs.remove(_kPrefContext);
    await prefs.remove(_kPrefContentId);
    await prefs.remove(_kPrefCharacters);
    await prefs.remove(_kPrefRelationships);
    await prefs.remove(_kPrefEvents);
  }

  void _restoreDraftStructure({
    String? charactersJson,
    String? relationshipsJson,
    String? eventsJson,
  }) {
    try {
      final charactersRaw = jsonDecode(charactersJson ?? '[]');
      final characters = _parseExtractedCharacters(charactersRaw);
      if (characters.isNotEmpty) {
        _characters
          ..clear()
          ..addAll(characters);
      }

      final relationshipsRaw = jsonDecode(relationshipsJson ?? '[]');
      _relationships
        ..clear()
        ..addAll(_parseExtractedRelationships(relationshipsRaw));

      final eventsRaw = jsonDecode(eventsJson ?? '[]');
      _events
        ..clear()
        ..addAll(_parseExtractedEvents(eventsRaw));
      setState(() => _structureRevision++);
    } catch (_) {
      // 오래된 임시저장 형식이면 텍스트 draft만 복원합니다.
    }
  }

  Future<void> _refreshContent() async {
    final id = widget.contentId ?? _contentId;
    if (id == null || !mounted) return;
    await _loadExistingContent(contentId: id);
  }

  Future<void> _updateEntrySnapshot() async {
    if (_contentId == null) return;
    try {
      await apiClient.saveContentSnapshot(_contentId!);
      _hasEntrySnapshot = true;
    } catch (_) {}
  }

  /// 커버·캐릭터 이미지 수정: 전체 구조 저장 없이 보관함 이미지를 콘텐츠에 바로 적용
  /// (백엔드가 thumbnail_url / base_image_url만 갱신). 성공 시 onApplied로 로컬 상태 반영.
  Future<void> _applyContentImage({
    required String mediaId,
    required String target,
    String? characterId,
    required VoidCallback onApplied,
  }) async {
    if (mediaId.isEmpty) return;
    try {
      await apiClient.applyMedia(
        mediaId,
        contentId: _contentId,
        target: target,
        characterId: characterId,
      );
      if (mounted) onApplied();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcMediaLibError),
          ),
        );
      }
    }
  }

  /// 커버/캐릭터 이미지를 '없음'으로 초기화.
  Future<void> _clearContentImage({
    required String target,
    String? characterId,
    required VoidCallback onCleared,
  }) async {
    final id = _contentId;
    if (id == null) return;
    try {
      await apiClient.clearContentImage(id, target, characterId: characterId);
      if (mounted) onCleared();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcMediaLibError),
          ),
        );
      }
    }
  }

  Future<void> _loadExistingContent({
    String? contentId,
    bool isEntry = false,
  }) async {
    final id = contentId ?? widget.contentId!;
    setState(() => _isLoading = true);
    try {
      final data = await apiClient.getMyContentDetail(id);
      if (!mounted) return;

      final rawContext = data['context'] as String? ?? '';
      final contextLimit = ref.read(userProvider).contextMaxLength;
      // 편집 진입 시 콘텐츠가 한도를 초과하면 초과분 삭제 전 확인
      if (isEntry && rawContext.length > contextLimit) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: context.colors.cardBg,
            content: Text(
              AppLocalizations.of(context).ugcContextOverLimitConfirm(
                '${rawContext.length}',
                '$contextLimit',
              ),
              style: TextStyle(color: context.colors.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  AppLocalizations.of(context).cancel,
                  style: TextStyle(color: context.colors.textTertiary),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colors.accent,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  AppLocalizations.of(context).confirm,
                  style: TextStyle(color: context.colors.textPrimary),
                ),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (proceed != true) {
          Navigator.of(context).pop(); // 진입 취소 → 이전 화면으로
          return;
        }
      }

      _titleCtrl.text = data['title'] as String? ?? '';
      _synopsisCtrl.text = data['synopsis'] as String? ?? '';
      _contextCtrl.text = _capLength(rawContext, contextLimit);
      _contentId = id;
      _contentStatus =
          data['status'] as String? ??
          ((data['is_published'] as bool? ?? false) ? 'published' : 'saved');
      _isPublished = _contentStatus == 'published';
      final adultVerified = ref.read(userProvider).isAdultVerified;
      _isAdult = adultVerified && (data['is_adult'] as bool? ?? false);
      _isAppropriate = data['is_appropriate'] as bool?;
      final evalDetail = data['eval_detail'] as Map<String, dynamic>?;
      if (evalDetail != null && evalDetail['total'] != null) {
        _evalResult = evalDetail;
        final nextAt = evalDetail['next_eval_allowed_at'] as String?;
        if (nextAt != null) {
          _nextEvaluationAt = DateTime.tryParse(nextAt)?.toLocal();
        }
      }

      final chars =
          (data['characters'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      if (chars.isNotEmpty) {
        _characters.clear();
        for (final c in chars) {
          final st =
              (c['static'] ?? c['external']) as Map<String, dynamic>? ?? {};
          final beh =
              (c['behavioral'] ?? c['internal']) as Map<String, dynamic>? ?? {};
          final voice = st['voice_profile'] as Map<String, dynamic>?;
          const validTones = ['활발', '냉정', '다정', '병약', '차분', '거침', '고상', '신비'];
          final ci =
              _CharacterInput(
                  name: _asString(st['name']),
                  intro: _asString(st['intro']),
                  // 종족 미지정(인간)은 빈 값으로 유지 — 'human' 강제 안 함
                  race: _normalizeRace(_asString(st['race'])),
                  gender: st['gender'] as String? ?? 'unknown',
                  age: int.tryParse(st['age']?.toString() ?? ''),
                  personality: _asString(st['personality']),
                  speechStyle: _asString(st['speech_style']),
                  appearance: _asString(st['appearance']),
                  face: _asString(st['face']),
                  bodyType: _asString(st['body_type']),
                  skinTone: _asString(st['skin_tone']),
                  atmosphere: _asString(st['atmosphere']),
                  job: _asString(st['job']),
                  secret: _asString(st['secret']),
                  hidden: _asString(st['hidden']),
                  forbidden: _asString(st['forbidden']),
                  talent: _asString(st['talent']),
                  imageUrl:
                      (st['base_image_url'] as String?)?.isNotEmpty == true
                      ? st['base_image_url'] as String?
                      : null,
                  closeupImageUrl:
                      (st['closeup_image_url'] as String?)?.isNotEmpty == true
                      ? st['closeup_image_url'] as String?
                      : null,
                  characterId: c['character_id'] as String?,
                  ageGroup: _validAgeGroup(st['age_group']),
                  background: _asString(beh['background']),
                  goals: _asString(beh['goals'] ?? beh['purpose']),
                  plans: _asString(beh['plans']),
                  values: _asString(beh['values']),
                  restrictions: _asString(beh['restrictions']),
                  desires: _asString(beh['desires']),
                  abilities: _asString(beh['abilities']),
                  trauma: _asString(beh['trauma']),
                )
                ..titles =
                    (st['titles'] as List?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    []
                ..requiredAppearance =
                    st['required_appearance'] as bool? ?? false
                ..isPlayable = st['is_playable'] as bool? ?? true
                ..isProtagonist = c['is_protagonist'] as bool? ?? false;
          if (voice != null) {
            final tone = voice['tone'] as String? ?? '활발';
            ci.voiceSettings.tone = validTones.contains(tone) ? tone : '활발';
            ci.voiceSettings.pitch =
                (voice['pitch'] as num?)?.toDouble() ?? 0.0;
            ci.voiceSettings.speed =
                (voice['speed'] as num?)?.toDouble() ?? 1.0;
          }
          _characters.add(ci);
        }
      }

      if (data.containsKey('initial_relations')) {
        final rels =
            (data['initial_relations'] as List?)
                ?.cast<Map<String, dynamic>>() ??
            [];
        _relationships.clear();
        for (final r in rels) {
          final rel = _RelationshipInput();
          rel.charA = (r['char_a'] as String? ?? '').trim();
          rel.charB = (r['char_b'] as String? ?? '').trim();
          rel.affection = (r['affection'] ?? r['favor']) as int? ?? 0;
          rel.hostility = r['hostility'] as int? ?? 0;
          rel.trust = (r['trust'] ?? r['credity']) as int? ?? 0;
          rel.fear = r['fear'] as int? ?? 0;
          _relationships.add(rel);
        }
      }

      final audioSettings = data['audio_settings'] as Map<String, dynamic>?;
      if (audioSettings != null) {
        final themeBgm = audioSettings['theme_bgm'] as Map<String, dynamic>?;
        final themeUrl = themeBgm?['url'] as String?;
        _themeBgmItem = (themeUrl != null && themeUrl.isNotEmpty)
            ? {'url': themeUrl}
            : null;
        final charBgm = audioSettings['character_bgm'] as Map<String, dynamic>?;
        if (charBgm != null && _characters.isNotEmpty) {
          final emotionKeys = _characters.first.emotionBgmItems.keys.toList();
          for (final c in _characters) {
            final key = c.characterId ?? c.name.trim();
            final emotions = charBgm[key] as Map<String, dynamic>?;
            for (final emotion in emotionKeys) {
              final url =
                  (emotions?[emotion] as Map<String, dynamic>?)?['url']
                      as String?;
              c.emotionBgmItems[emotion] = (url != null && url.isNotEmpty)
                  ? {'url': url}
                  : null;
            }
          }
        }
        _resolveBgmFromCatalog();
      }

      final evts =
          (data['events'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      if (evts.isNotEmpty) {
        _events.clear();
        // required_characters/forbidden_characters/character_states/character_relations는
        // 서버에 character_id로 저장되므로 편집 UI(이름 기반 선택) 표시를 위해 이름으로 되돌린다.
        final idToName = {
          for (final c in _characters)
            if (c.characterId != null) c.characterId!: c.name.trim(),
        };
        for (final ev in evts) {
          final evt = _EventInput();
          evt.eventId = ev['event_id'] as String? ?? '';
          evt.name = ev['name'] as String? ?? '';
          evt.description = ev['description'] as String? ?? '';
          evt.summary = ev['summary'] as String? ?? '';
          evt.stageRange =
              (ev['stage_range'] as List?)
                  ?.map((e) => _asInt(e, fallback: 1).clamp(0, 6))
                  .toList() ??
              [];
          final triggersData = ev['triggers'] as Map<String, dynamic>?;
          if (triggersData != null) {
            evt.triggers = _parseTriggers(triggersData);
            evt.triggers.requiredCharacters = evt.triggers.requiredCharacters
                .map((v) => idToName[v] ?? v)
                .toList();
            evt.triggers.forbiddenCharacters = evt.triggers.forbiddenCharacters
                .map((v) => idToName[v] ?? v)
                .toList();
            for (final cs in evt.triggers.characterStates) {
              if (cs.characterName.isNotEmpty) {
                cs.characterName =
                    idToName[cs.characterName] ?? cs.characterName;
              }
            }
            for (final cr in evt.triggers.characterRelations) {
              if (cr.charA.isNotEmpty) {
                cr.charA = idToName[cr.charA] ?? cr.charA;
              }
              if (cr.charB.isNotEmpty) {
                cr.charB = idToName[cr.charB] ?? cr.charB;
              }
            }
          }
          final rawPriority =
              (ev['priority'] as int?)?.clamp(0, 3) ??
              (ev['is_key_event'] == true ? 2 : 1);
          evt.priority = EventPriority.values[rawPriority];
          evt.allowRepeat = ev['allow_repeat'] as bool? ?? false;
          _events.add(evt);
        }
      }
      final rawEpisodes =
          (data['episodes'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      _episodes.clear();
      for (final ep in rawEpisodes) {
        _episodes.add(
          _EpisodeInfo(
            episodeId: ep['episode_id'] as String? ?? '',
            episodeNumber: ep['episode_number'] as int? ?? 0,
            title: ep['title'] as String? ?? '',
            text: ep['text'] as String? ?? '',
            eventId: ep['event_id'] as String? ?? '',
            charOffset: ep['char_offset'] as int? ?? 0,
            charLength: ep['char_length'] as int? ?? 0,
          ),
        );
      }

      final bg = data['background'] as Map<String, dynamic>?;
      final thumb = data['thumbnail_url'] as String?;
      _coverImageUrl = (thumb != null && thumb.isNotEmpty)
          ? thumb
          : bg?['image_url'] as String?;
      _maxPlayers = ((data['max_players'] as int?) ?? 1).clamp(1, 10);
      final rawMode = data['game_mode'] as String? ?? 'sync';
      _gameMode = const {'sync', 'async'}.contains(rawMode) ? rawMode : 'sync';
      _turnTimeLimit = ((data['turn_time_limit'] as int?) ?? 0).clamp(0, 1440);
      if (_gameMode == 'sync' && _turnTimeLimit < 5) _turnTimeLimit = 5;
      final rawTimeout = data['timeout_change'] as String? ?? 'none';
      _timeoutChange =
          const {'none', 'minor', 'moderate', 'drastic'}.contains(rawTimeout)
          ? rawTimeout
          : 'none';
      _gameRulesCtrl.text = _capLength(
        (data['game_rules'] as String?) ?? '',
        500,
      );
      _allowLateJoin = (data['allow_late_join'] as bool?) ?? false;
      _partySizeLimit = ((data['party_size_limit'] as int?) ?? 1).clamp(1, 5);
      _allowPartyChange = (data['allow_party_change'] as bool?) ?? false;
      _individualActivityAllowed =
          (data['individual_activity_allowed'] as bool?) ?? false;
      _tempSoloAllowed = (data['temp_solo_allowed'] as bool?) ?? false;
      final rawCharSel = data['character_selection'] as String? ?? 'player';
      _characterSelection = const {'player', 'random'}.contains(rawCharSel)
          ? rawCharSel
          : 'player';
      _characterSelectionPublic =
          (data['character_selection_public'] as bool?) ?? true;
      _isAdult = (data['is_adult'] as bool?) ?? false;
      _eraCtrl.text = (bg?['era'] as String?) ?? '';
      _backgroundTimeOfDay = bg?['time_of_day'] as String? ?? 'midnight';
      _backgroundSpecial = bg?['special'] as String? ?? 'none';
      _backgroundDescription = bg?['description'] as String? ?? '기본 배경';
      final rawConflict = data['conflict_resolution'] as String? ?? 'host';
      _conflictResolution =
          const {'host', 'vote', 'random'}.contains(rawConflict)
          ? rawConflict
          : 'host';

      if (isEntry) {
        try {
          await apiClient.saveContentSnapshot(id);
          _hasEntrySnapshot = true;
        } catch (_) {}
      }

      // 편집 진입 시점에 이미 백그라운드에서 추출이 진행 중이었다면
      // (다른 화면에서 "백그라운드에서 진행"을 선택하고 나간 경우 등) 그 진행
      // 상황을 이어서 구독하고, 완료될 때까지 화면 전체 입력을 잠근다.
      if (isEntry && (data['is_extracting'] as bool? ?? false)) {
        unawaited(_resumeExtractionWatch(id));
      }

      setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcContentLoadError),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── 유효성 검사 ──────────────────────────────────────────────

  String? _validate() {
    if (_titleCtrl.text.trim().isEmpty)
      return AppLocalizations.of(context).ugcValidationTitleEmpty;
    for (int i = 0; i < _characters.length; i++) {
      if (_characters[i].name.trim().isEmpty) {
        return AppLocalizations.of(context).ugcValidationCharName(i);
      }
    }
    if (_synopsisCtrl.text.trim().length < _kSynopsisMinLength) {
      return AppLocalizations.of(context).ugcValidationSynopsisShort(
        _kSynopsisMinLength,
        _synopsisCtrl.text.trim().length,
      );
    }
    if (_contextCtrl.text.trim().length < _kContextMinLength) {
      return AppLocalizations.of(context).ugcValidationContextShort(
        _kContextMinLength,
        _contextCtrl.text.trim().length,
      );
    }
    return null;
  }

  String _formatNextEvalTime(DateTime dt) {
    final now = DateTime.now();
    final diff = dt.difference(now);
    final hhmm =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    if (diff.isNegative) return AppLocalizations.of(context).ugcTimeReevalNow;
    if (diff.inMinutes < 60)
      return AppLocalizations.of(
        context,
      ).ugcTimeMinutesAfter('${diff.inMinutes}', hhmm);
    return AppLocalizations.of(
      context,
    ).ugcTimeHoursAfter('${diff.inHours}', '${diff.inMinutes % 60}', hhmm);
  }

  static const _timeLimitTicks = [
    0,
    5,
    10,
    20,
    30,
    60,
    120,
    180,
    360,
    720,
    1440,
  ];
  static const _syncTimeLimitTicks = [
    5,
    10,
    20,
    30,
    60,
    120,
    180,
    360,
    720,
    1440,
  ];

  List<int> get _activeTicks =>
      _gameMode == 'sync' ? _syncTimeLimitTicks : _timeLimitTicks;

  int _timeLimitToIndex(int minutes) {
    final ticks = _activeTicks;
    for (var i = ticks.length - 1; i >= 0; i--) {
      if (minutes >= ticks[i]) return i;
    }
    return 0;
  }

  String _formatTimeLimit(int minutes) {
    if (minutes == 0) return AppLocalizations.of(context).ugcTimeLimitUnlimited;
    if (minutes < 60)
      return '$minutes${AppLocalizations.of(context).ugcTimeLimitMinSuffix}';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0
        ? '$h${AppLocalizations.of(context).ugcTimeLimitHourSuffix}'
        : '$h${AppLocalizations.of(context).ugcTimeLimitHourSuffix} $m${AppLocalizations.of(context).ugcTimeLimitMinSuffix}';
  }

  List<Map<String, dynamic>> _buildCharactersPayload() {
    return List.generate(_characters.length, (i) {
      final c = _characters[i];
      return {
        'static': {
          'name': c.name.trim(),
          if (c.intro.trim().isNotEmpty) 'intro': c.intro.trim(),
          'gender': c.gender,
          'age': c.age,
          'height': null,
          'weight': null,
          'race': _normalizeRace(c.race),
          'personality': c.personality.trim(),
          if (c.job.trim().isNotEmpty) 'job': c.job.trim(),
          if (c.secret.trim().isNotEmpty) 'secret': c.secret.trim(),
          'hidden': c.hidden.trim(),
          'forbidden': c.forbidden.trim(),
          'talent': c.talent.trim(),
          'appearance': c.appearance.trim(),
          'face': c.face.trim(),
          'body_type': c.bodyType.trim(),
          'skin_tone': c.skinTone.trim(),
          'atmosphere': c.atmosphere.trim(),
          'speech_style': c.speechStyle.trim(),
          'age_group': c.ageGroup,
          if (c.titles.isNotEmpty) 'titles': c.titles,
          if (c.imageUrl != null && c.imageUrl!.isNotEmpty)
            'base_image_url': c.imageUrl,
          if (c.closeupImageUrl != null && c.closeupImageUrl!.isNotEmpty)
            'closeup_image_url': c.closeupImageUrl,
          'voice_profile': {
            'tone': c.voiceSettings.tone,
            'pitch': c.voiceSettings.pitch,
            'speed': c.voiceSettings.speed,
          },
          'required_appearance': c.requiredAppearance,
          'is_playable': c.isPlayable,
        },
        'behavioral': {
          'background': c.background.trim(),
          'goals': c.goals.trim(),
          'plans': c.plans.trim(),
          'values': c.values.trim(),
          'restrictions': c.restrictions.trim(),
          'desires': c.desires.trim(),
          'abilities': c.abilities.trim(),
          'trauma': c.trauma.trim(),
        },
        'relationships': {},
        'is_protagonist': c.isProtagonist,
      };
    });
  }

  List<Map<String, dynamic>> _buildCharactersDraftPayload() {
    return _characters
        .map(
          (c) => {
            if (c.characterId != null) 'character_id': c.characterId,
            'is_protagonist': c.isProtagonist,
            'static': {
              'name': c.name.trim(),
              if (c.intro.trim().isNotEmpty) 'intro': c.intro.trim(),
              'race': _normalizeRace(c.race),
              'age': c.age,
              'gender': c.gender,
              'personality': c.personality.trim(),
              'speech_style': c.speechStyle.trim(),
              'age_group': c.ageGroup,
              'appearance': c.appearance.trim(),
              'face': c.face.trim(),
              'body_type': c.bodyType.trim(),
              'skin_tone': c.skinTone.trim(),
              'atmosphere': c.atmosphere.trim(),
              if (c.job.trim().isNotEmpty) 'job': c.job.trim(),
              if (c.secret.trim().isNotEmpty) 'secret': c.secret.trim(),
              'hidden': c.hidden.trim(),
              'forbidden': c.forbidden.trim(),
              'talent': c.talent.trim(),
              if (c.titles.isNotEmpty) 'titles': c.titles,
              if (c.imageUrl != null && c.imageUrl!.isNotEmpty)
                'base_image_url': c.imageUrl,
              if (c.closeupImageUrl != null && c.closeupImageUrl!.isNotEmpty)
                'closeup_image_url': c.closeupImageUrl,
              'voice_profile': {
                'tone': c.voiceSettings.tone,
                'pitch': c.voiceSettings.pitch,
                'speed': c.voiceSettings.speed,
              },
              'required_appearance': c.requiredAppearance,
              'is_playable': c.isPlayable,
            },
            'behavioral': {
              'background': c.background.trim(),
              'goals': c.goals.trim(),
              'plans': c.plans.trim(),
              'values': c.values.trim(),
              'restrictions': c.restrictions.trim(),
              'desires': c.desires.trim(),
              'abilities': c.abilities.trim(),
              'trauma': c.trauma.trim(),
            },
          },
        )
        .toList();
  }

  List<Map<String, dynamic>> _buildRelationshipsPayload() {
    return _relationships
        .map(
          (r) => {
            'char_a': r.charA.trim(),
            'char_b': r.charB.trim(),
            'affection': r.affection,
            'hostility': r.hostility,
            'trust': r.trust,
            'fear': r.fear,
          },
        )
        .toList();
  }

  List<Map<String, dynamic>> _buildEventsPayload() {
    return _events
        .asMap()
        .entries
        .map(
          (e) => {
            'event_id': e.value.eventId.isNotEmpty
                ? e.value.eventId
                : 'evt_${e.key}_${DateTime.now().millisecondsSinceEpoch}',
            'name': e.value.name.trim(),
            'description': e.value.description.trim(),
            if (e.value.summary.trim().isNotEmpty)
              'summary': e.value.summary.trim(),
            if (e.value.stageRange.isNotEmpty)
              'stage_range': e.value.stageRange,
            'triggers': _buildTriggersMap(e.value.triggers),
            'priority': e.value.priority.index,
            'allow_repeat': e.value.allowRepeat,
          },
        )
        .toList();
  }

  Map<String, dynamic> _buildAudioSettingsPayload() {
    final themeUrl = _themeBgmItem?['url'] as String?;
    // character_bgm: char_id → {희|노|애|락 → {url}}
    final charBgm = <String, Map<String, dynamic>>{};
    for (final c in _characters) {
      final key = c.characterId ?? c.name.trim();
      if (key.isEmpty) continue;
      final emotions = <String, dynamic>{};
      for (final e in c.emotionBgmItems.entries) {
        final url = e.value?['url'] as String?;
        if (url != null && url.isNotEmpty) emotions[e.key] = {'url': url};
      }
      if (emotions.isNotEmpty) charBgm[key] = emotions;
    }
    return {
      if (themeUrl != null && themeUrl.isNotEmpty)
        'theme_bgm': {'url': themeUrl},
      if (charBgm.isNotEmpty) 'character_bgm': charBgm,
    };
  }

  /// 선택된 오디오 항목 중 미구입 항목 반환
  List<Map<String, dynamic>> _selectedUnownedItems() {
    final unowned = <Map<String, dynamic>>[];
    if (_themeBgmItem != null && _themeBgmItem!['owned'] != true) {
      unowned.add({
        ..._themeBgmItem!,
        '_label': AppLocalizations.of(context).ugcMainThemeBgm,
      });
    }
    for (final c in _characters) {
      for (final e in c.emotionBgmItems.entries) {
        final item = e.value;
        if (item != null && item['owned'] != true) {
          final labels = {
            '희': AppLocalizations.of(context).ugcEmotionJoy,
            '노': AppLocalizations.of(context).ugcEmotionAnger,
            '애': AppLocalizations.of(context).ugcEmotionSadness,
            '락': AppLocalizations.of(context).ugcEmotionPleasure,
          };
          unowned.add({
            ...item,
            '_label': '${c.name} ${labels[e.key] ?? e.key} BGM',
          });
        }
      }
    }
    return unowned;
  }

  /// BGM 생성 플로우 실행 (프롬프트 계획 및 작곡)
  Future<void> _generateBgmFlow({
    required String bgmType,
    _CharacterInput? charInput,
    String? emotion,
  }) async {
    final syncOk = await _syncBeforeImageGen();
    if (!syncOk) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).ugcBgmSaveRequiredError)),
        );
      }
      return;
    }

    final contentId = _contentId;
    if (contentId == null) return;

    if (bgmType == 'character' && charInput?.characterId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).ugcBgmCharacterIdNotFound)),
        );
      }
      return;
    }

    final bgmKey = bgmType == 'theme' ? 'theme' : '${charInput!.characterId}_$emotion';
    setState(() {
      if (bgmType == 'theme') {
        _isGeneratingThemeBgm = true;
      } else {
        _generatingCharBgmKeys.add(bgmKey);
      }
    });

    try {
      if (!mounted) return;
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.colors.cardBg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (ctx) {
          return _BgmGenerationSheet(
            apiClient: apiClient,
            ref: ref,
            contentId: contentId,
            bgmType: bgmType,
            characterId: charInput?.characterId,
            characterName: charInput?.name,
            emotion: emotion,
            onSuccess: (url, title) {
              setState(() {
                final item = {'url': url, 'name': title, 'owned': true};
                if (bgmType == 'theme') {
                  _themeBgmItem = item;
                } else if (charInput != null && emotion != null) {
                  charInput.emotionBgmItems[emotion] = item;
                }
              });
              _loadAudioCatalog();
              _scheduleSave();
            },
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          if (bgmType == 'theme') {
            _isGeneratingThemeBgm = false;
          } else {
            _generatingCharBgmKeys.remove(bgmKey);
          }
        });
      }
    }
  }

  // 이 플랫폼이 로컬 피치 조절을 지원하지 않을 때, 세션당 1회만 스낵바로 안내.
  bool _pitchUnsupportedNotified = false;
  void _notifyPitchUnsupported() {
    if (_pitchUnsupportedNotified || !mounted) return;
    _pitchUnsupportedNotified = true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).ugcVoicePitchUnsupported)),
    );
  }

  /// 캐릭터 음성 미리듣기. pool에서 랜덤 문장 1개를 뽑아 합성(캐시)하고,
  /// 피치/속도는 재합성 없이 플레이어에 로컬 적용해 BGM과 같은 플로팅 바로 재생한다.
  Future<void> _previewVoice(int index) async {
    if (_previewingVoiceIndices.contains(index)) return;
    final c = _characters[index];
    final text = _kVoicePreviewSentences[
        _voicePreviewRand.nextInt(_kVoicePreviewSentences.length)];
    final tone = c.voiceSettings.tone;
    final gender = c.gender;
    final ageGroup = c.ageGroup;
    final cacheKey = '$text|$tone|$gender|$ageGroup';

    final audio = ref.read(audioManagerProvider);
    Future<void> play(List<int> bytes) async {
      final pitchApplied = await audio.playVoicePreview(
        bytes,
        pitch: c.voiceSettings.pitch,
        speed: c.voiceSettings.speed,
        label: c.name.trim().isEmpty
            ? AppLocalizations.of(context).ugcVoicePreviewTitle
            : '${c.name.trim()} · ${AppLocalizations.of(context).ugcVoicePreviewTitle}',
      );
      if (!pitchApplied) _notifyPitchUnsupported();
    }

    final cached = _voicePreviewCache[cacheKey];
    if (cached != null) {
      await play(cached);
      return;
    }

    setState(() => _previewingVoiceIndices.add(index));
    try {
      // pitch=0/speed=1.0 중립 합성 — 피치/속도는 재생 시 로컬 적용.
      final (bytes, _) = await apiClient.synthesizeTts(
        text: text,
        tone: tone,
        pitch: 0.0,
        speed: 1.0,
        language: 'ko',
        gender: gender,
        ageGroup: ageGroup,
      );
      _voicePreviewCache[cacheKey] = bytes;
      if (!mounted) return;
      await play(bytes);
    } on DioException catch (e) {
      if (!mounted) return;
      _showApiError(e, AppLocalizations.of(context).ugcVoicePreviewError);
    } finally {
      if (mounted) {
        setState(() => _previewingVoiceIndices.remove(index));
      }
    }
  }

  /// 이미지 생성 전 콘텐츠 동기화: 신규면 autoSave, 기존이면 updateContent
  Future<bool> _syncBeforeImageGen() async {
    // 등록된 작품은 구조가 잠겨 있으므로 전체 구조 PATCH 없이 content_id만 확인합니다.
    if (_isRegistrationLocked) return _contentId != null;
    setState(() => _isLoading = true);
    try {
      if (_contentId == null) {
        final saved = await _autoSave();
        if (!saved) return false;
      } else {
        final res = await apiClient.updateContent(
          _contentId!,
          _buildUpdatePayload(),
        );
        _applyCharacterIdsFromResponse(res);
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<bool> _autoSave() async {
    try {
      final res = await apiClient.saveContentDraft(
        _buildContentPayload(draft: true),
      );
      _contentId = res['content_id'] as String? ?? _contentId;
      _contentStatus = res['status'] as String? ?? 'draft';
      _applyCharacterIdsFromResponse(res);
      _hasChanges = false;
      if (_contentId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, _contentId!);
      }
      return true;
    } on DioException catch (e) {
      if (mounted) {
        _showApiError(e, AppLocalizations.of(context).ugcAutoSaveError);
      }
      return false;
    }
  }

  Future<bool> _saveForEvaluation() async {
    final validationError = _validate();
    if (validationError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validationError)));
      return false;
    }

    if (_contentId == null) {
      final saved = await _autoSave();
      if (!saved || !mounted) return false;
    }

    try {
      final res = await apiClient.updateContent(
        _contentId!,
        _buildUpdatePayload(),
      );
      _contentId = res['content_id'] as String? ?? _contentId;
      _contentStatus = res['status'] as String? ?? 'saved';
      _applyCharacterIdsFromResponse(res);
      if (_contentStatus != 'draft') {
        await _clearDraft();
      } else if (_contentId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, _contentId!);
      }
      return true;
    } on DioException catch (e) {
      if (!mounted) return false;
      _showApiError(e, AppLocalizations.of(context).ugcSaveError);
      return false;
    }
  }

  Future<void> _openImageGen(int index) async {
    final c = _characters[index];

    // 버튼을 누르는 즉시 비활성화하고, 콘텐츠 저장은 백그라운드로 진행합니다.
    if (mounted) setState(() => _generatingCharacterIndices.add(index));
    final syncReady = ValueNotifier<bool?>(null);
    var syncReadyDisposed = false;
    unawaited(
      _syncBeforeImageGen().then((ok) {
        if (!syncReadyDisposed) syncReady.value = ok;
      }),
    );

    try {
      final url = await _showStylePickerAndGenerate(
        title: '${c.name} ${AppLocalizations.of(context).ugcCoverGenTitle}',
        syncReady: syncReady,
        onGenerate: (style) {
          final charId = c.characterId;
          if (charId == null || charId.isEmpty) {
            return Future<Map<String, dynamic>>.error(
              DioException(
                requestOptions: RequestOptions(path: ''),
                error: ApiException(
                  0,
                  AppLocalizations.of(context).ugcCharIdError,
                ),
              ),
            );
          }
          return apiClient.generateImage({
            'content_id': _contentId!,
            'character_id': charId,
            'target': 'character',
            'style': style,
          });
        },
      );
      if (url != null && url.isNotEmpty && mounted) {
        // 전신 이미지가 바뀌면 이전 전신을 참조로 만든 클로즈업은 더 이상 일치하지
        // 않으므로 함께 초기화한다 (전신·클로즈업은 세트로 움직임).
        setState(() {
          c.imageUrl = url;
          c.closeupImageUrl = null;
        });
        await _refreshContent();
      }
    } finally {
      syncReadyDisposed = true;
      syncReady.dispose();
      if (mounted) setState(() => _generatingCharacterIndices.remove(index));
    }
  }

  /// 클로즈업(버스트샷) 이미지 생성 — 전신 이미지가 있어야 생성 가능 (img2img 참조).
  Future<void> _openCloseupImageGen(int index) async {
    final c = _characters[index];
    if (c.imageUrl == null || c.imageUrl!.isEmpty) return;

    if (mounted) setState(() => _generatingCloseupIndices.add(index));
    final syncReady = ValueNotifier<bool?>(null);
    var syncReadyDisposed = false;
    unawaited(
      _syncBeforeImageGen().then((ok) {
        if (!syncReadyDisposed) syncReady.value = ok;
      }),
    );

    try {
      final url = await _showStylePickerAndGenerate(
        title:
            '${c.name} ${AppLocalizations.of(context).ugcCharCloseupGenTitle}',
        syncReady: syncReady,
        showStylePicker: false,
        onGenerate: (style) {
          final charId = c.characterId;
          if (charId == null || charId.isEmpty) {
            return Future<Map<String, dynamic>>.error(
              DioException(
                requestOptions: RequestOptions(path: ''),
                error: ApiException(
                  0,
                  AppLocalizations.of(context).ugcCharIdError,
                ),
              ),
            );
          }
          return apiClient.generateCharacterCloseup({
            'content_id': _contentId!,
            'character_id': charId,
            'target': 'character',
          });
        },
      );
      if (url != null && url.isNotEmpty && mounted) {
        setState(() => c.closeupImageUrl = url);
        await _refreshContent();
      }
    } finally {
      syncReadyDisposed = true;
      syncReady.dispose();
      if (mounted) setState(() => _generatingCloseupIndices.remove(index));
    }
  }

  Future<void> _requestEvaluation() async {
    setState(() => _isLoading = true);
    try {
      final ok = await _saveForEvaluation();
      if (!ok || !mounted) return;
      final evalRes = await apiClient.evaluateContent(_contentId!);
      if (mounted) {
        setState(() {
          _evalResult = evalRes;
          _isAppropriate = evalRes['is_appropriate'] as bool? ?? true;
          final total = evalRes['total'] as int? ?? 0;
          if (total >= 60) _contentStatus = 'saved';
          final nextAt = evalRes['next_evaluation_at'] as String?;
          if (nextAt != null) {
            _nextEvaluationAt = DateTime.tryParse(nextAt)?.toLocal();
          }
        });
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final String msg;
      if (e.error is ApiException) {
        final apiErr = e.error as ApiException;
        if (apiErr.statusCode == 429) {
          final data = e.response?.data;
          final nextAt = data is Map
              ? data['next_evaluation_at'] as String?
              : null;
          if (mounted) {
            setState(() {
              if (nextAt != null) {
                _nextEvaluationAt = DateTime.tryParse(nextAt)?.toLocal();
              }
              if (data is Map && data['total'] != null) {
                _evalResult = Map<String, dynamic>.from(data);
              }
            });
          }
          msg = AppLocalizations.of(context).ugcEvalErrorScoreTooLow;
        } else {
          msg = apiErr.message;
        }
      } else {
        msg = AppLocalizations.of(context).ugcEvalErrorNetwork;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _mergeCharacter(int sourceIndex) async {
    if (_contentId == null) return;
    final source = _characters[sourceIndex];
    if (source.characterId == null || source.characterId!.isEmpty) return;

    // 병합 대상(B) 후보: source 제외, characterId 있는 캐릭터만
    final targets = _characters
        .where(
          (c) =>
              c != source && c.characterId != null && c.characterId!.isNotEmpty,
        )
        .toList();
    if (targets.isEmpty) return;

    // Step 1: B 캐릭터 선택
    final l10n = AppLocalizations.of(context);
    final target = await showDialog<_CharacterInput>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.ugcCharMergeSelectTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        children: targets
            .map(
              (c) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, c),
                child: Text(
                  c.name.trim().isEmpty ? l10n.ugcCharUnnamed : c.name.trim(),
                  style: TextStyle(color: context.colors.textSecondary),
                ),
              ),
            )
            .toList(),
      ),
    );
    if (target == null || !mounted) return;

    final aName = source.name.trim().isEmpty ? l10n.ugcCharUnnamed : source.name.trim();
    final bName = target.name.trim().isEmpty ? l10n.ugcCharUnnamed : target.name.trim();

    // Step 2: 확인 다이얼로그
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.ugcCharMergeConfirmTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          l10n.ugcCharMergeConfirmBody(aName, bName),
          style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              l10n.cancel,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepOrangeAccent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.ugcCharMergeConfirmButton,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Step 3: API 호출
    setState(() {
      _isLoading = true;
      _isMerging = true;
    });
    try {
      await apiClient.mergeCharacters(
        _contentId!,
        charAId: source.characterId!,
        charBId: target.characterId!,
      );
      if (!mounted) return;
      // 서버에서 전체 데이터 재로드 (이벤트 참조 변경 포함)
      await _loadExistingContent(contentId: _contentId!);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.ugcCharMergeSuccess)));
    } on DioException catch (e) {
      if (!mounted) return;
      final code = e.response?.statusCode;
      final msg = code == 400
          ? l10n.ugcCharMergeError400
          : code == 403
          ? l10n.ugcCharMergeError403
          : (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : l10n.ugcCharMergeErrorNetwork;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
          _isMerging = false;
        });
    }
  }

  /// 상세추출 완료 직후, 짧은 이름이 정확히 하나의 긴 실명에만 포함되는 병합 후보를
  /// 조회해 팝업으로 제시한다. 기본값은 모두 체크되어 있으며, 사용자가 항목별로
  /// 해제한 뒤 확인하면 체크된 항목만 일괄 병합한다. 후보가 없으면 아무것도 하지 않는다.
  Future<void> _showMergeCandidatesPopupIfAny(String contentId) async {
    List<Map<String, dynamic>> candidates;
    try {
      candidates = await apiClient.getCharacterMergeCandidates(contentId);
    } catch (_) {
      return;
    }
    if (candidates.isEmpty || !mounted) return;

    final selected = List<bool>.filled(candidates.length, true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setSheet) {
          final l10n = AppLocalizations.of(dialogCtx);
          return AlertDialog(
            backgroundColor: dialogCtx.colors.cardBg,
            title: Text(
              l10n.ugcCharMergeCandidatesTitle,
              style: TextStyle(color: dialogCtx.colors.textPrimary),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.ugcCharMergeCandidatesDesc,
                    style: TextStyle(
                      color: dialogCtx.colors.textTertiary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(candidates.length, (i) {
                    final c = candidates[i];
                    return CheckboxListTile(
                      value: selected[i],
                      onChanged: (v) => setSheet(() => selected[i] = v ?? true),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        '${c['short_name']} → ${c['long_name']}',
                        style: TextStyle(
                          color: dialogCtx.colors.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  l10n.ugcCharMergeCandidatesSkip,
                  style: TextStyle(color: dialogCtx.colors.textTertiary),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: dialogCtx.colors.accent,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  l10n.ugcCharMergeCandidatesApply,
                  style: TextStyle(color: dialogCtx.colors.textPrimary),
                ),
              ),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !mounted) return;

    for (var i = 0; i < candidates.length; i++) {
      if (!selected[i]) continue;
      try {
        await apiClient.mergeCharacters(
          contentId,
          charAId: candidates[i]['short_character_id'] as String,
          charBId: candidates[i]['long_character_id'] as String,
        );
      } catch (_) {
        // 개별 병합 실패는 건너뛰고 계속 진행 (다른 병합으로 이미 제거된 캐릭터일 수 있음)
      }
    }
    if (!mounted) return;
    await _refreshContent();
  }

  Future<void> _deleteCharacter(int index) async {
    setState(() => _characters.removeAt(index));
    if (_contentId != null) {
      try {
        await apiClient.updateContent(_contentId!, _buildUpdatePayload());
      } on DioException {
        // best-effort server sync
      }
    }
  }

  Future<void> _registerContent() async {
    if (_contentId == null) return;
    final proceed = await _confirmUnownedItems();
    if (!proceed) return;
    setState(() => _isLoading = true);
    try {
      await apiClient.registerContent(_contentId!);
      await _clearDraft();
      if (mounted) {
        setState(() => _contentStatus = 'registered');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcRegisterSuccess),
          ),
        );
        ref.read(userProvider.notifier).fetchMe();
        Navigator.of(context).pop();
      }
    } on DioException catch (e) {
      if (!mounted) return;
      _showApiError(e, AppLocalizations.of(context).ugcRegisterError);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmDeleteContent() async {
    if (_contentId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).ugcDeleteTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).ugcDeleteContent,
              style: TextStyle(color: context.colors.textSecondary),
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context).ugcDeleteWarning,
              style: TextStyle(color: context.colors.warning, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).delete,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await apiClient.deleteContent(_contentId!);
      await _clearDraft();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcDeleteSuccess),
          ),
        );
        Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      _showApiError(e, AppLocalizations.of(context).authGenericError);
    }
  }

  bool get _isRegistrationLocked =>
      _contentStatus == 'registered' && !_editUnlocked;

  bool get _hasStructureInput {
    final hasCharacters = _characters.any(
      (c) =>
          c.name.trim().isNotEmpty ||
          c.personality.trim().isNotEmpty ||
          c.speechStyle.trim().isNotEmpty ||
          c.appearance.trim().isNotEmpty,
    );
    return hasCharacters || _relationships.isNotEmpty || _events.isNotEmpty;
  }

  bool _contextEditWarningShown = false;

  void _onContextDirectEdit(String _) {
    if (_contextEditWarningShown) return;
    if (!_hasStructureInput && _episodes.isEmpty) return;
    _contextEditWarningShown = true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).ugcContextEditWarning),
      ),
    );
  }

  Future<void> _openCoverImagePicker() async {
    final id = _contentId;
    if (id == null) return;
    final future = apiClient.getMediaLibrary(type: 'cover');
    if (!mounted) return;
    bool showAll = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, controller) => StatefulBuilder(
          builder: (ctx2, setSheet) => Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).ugcCoverPickerTitle,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      AppLocalizations.of(context).ugcIncludeAllMedia,
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    Checkbox(
                      value: showAll,
                      onChanged: (v) => setSheet(() => showAll = v ?? false),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<Map<String, dynamic>>(
                  future: future,
                  builder: (_, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: context.colors.warning,
                        ),
                      );
                    }
                    final allItems = List<Map<String, dynamic>>.from(
                      (snap.data?['items'] as List?) ?? [],
                    );
                    final imageItems = allItems.where((item) {
                      if ((item['type'] as String? ?? '') != 'cover')
                        return false;
                      return showAll ||
                          (item['content_id'] as String? ?? '') == id;
                    }).toList();
                    return GridView.builder(
                      controller: controller,
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 6,
                            mainAxisSpacing: 6,
                            childAspectRatio: 2 / 3,
                          ),
                      // index 0 = '없음'(선택 해제), 이후 보관함 이미지
                      itemCount: imageItems.length + 1,
                      itemBuilder: (_, i) {
                        if (i == 0) {
                          return GestureDetector(
                            onTap: () {
                              Navigator.pop(ctx);
                              _clearContentImage(
                                target: 'cover',
                                onCleared: () =>
                                    setState(() => _coverImageUrl = null),
                              );
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: context.colors.border,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.block,
                                    color: context.colors.textTertiary,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppLocalizations.of(context).none,
                                    style: TextStyle(
                                      color: context.colors.textTertiary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        final item = imageItems[i - 1];
                        final url = item['url'] as String? ?? '';
                        return GestureDetector(
                          onTap: () {
                            Navigator.pop(ctx);
                            _applyContentImage(
                              mediaId: item['id'] as String? ?? '',
                              target: 'cover',
                              onApplied: () =>
                                  setState(() => _coverImageUrl = url),
                            );
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: CachedNetworkImage(
                              imageUrl: url,
                              cacheKey: item['id'] as String?,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Icon(
                                Icons.broken_image,
                                color: context.colors.border,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCoverImageGen() async {
    // 버튼을 누르는 즉시 비활성화하고, 콘텐츠 저장은 백그라운드로 진행합니다.
    if (mounted) setState(() => _isGeneratingCover = true);
    final syncReady = ValueNotifier<bool?>(null);
    var syncReadyDisposed = false;
    unawaited(
      _syncBeforeImageGen().then((ok) {
        if (!syncReadyDisposed) syncReady.value = ok;
      }),
    );

    // 이미지/이름이 있는 캐릭터만 선택 대상
    final selectableChars = _characters
        .where((c) => c.characterId != null && c.characterId!.isNotEmpty)
        .toList();

    final l10nStyles = AppLocalizations.of(context);
    // 폴백은 id만 필요하며 라벨은 styleLabel()로 해석한다.
    const _fallback = [
      {'id': 'anime'},
      {'id': 'webtoon'},
      {'id': 'comics'},
      {'id': 'semi_realistic'},
      {'id': 'realistic'},
      {'id': 'diorama'},
      {'id': 'game_cg'},
      {'id': 'pixel_art'},
    ];
    final _loaded = ref.read(imageStylesProvider).value ?? [];
    final List<Map<String, dynamic>> styles = _loaded.isNotEmpty
        ? _loaded
        : _fallback;

    String selectedStyle = 'anime';
    final Set<String> selectedIds = {};

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: context.colors.cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).ugcCoverGenTitle,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (selectableChars.isNotEmpty) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      AppLocalizations.of(context).ugcCoverGenCharacters,
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppLocalizations.of(context).ugcCoverGenMaxChars,
                      style: TextStyle(
                        color: selectedIds.length >= 4
                            ? context.colors.accent
                            : context.colors.textDisabled,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: selectableChars.map((c) {
                    final id = c.characterId!;
                    final isSelected = selectedIds.contains(id);
                    final canSelect = isSelected || selectedIds.length < 4;
                    return GestureDetector(
                      onTap: canSelect
                          ? () => setSheet(() {
                              if (isSelected) {
                                selectedIds.remove(id);
                              } else {
                                selectedIds.add(id);
                              }
                            })
                          : null,
                      child: Opacity(
                        opacity: canSelect ? 1.0 : 0.4,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected
                                          ? context.colors.accent
                                          : context.colors.border,
                                      width: isSelected ? 2.5 : 1,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child:
                                        c.imageUrl != null &&
                                            c.imageUrl!.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: c.imageUrl!,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) => Icon(
                                              Icons.person,
                                              color:
                                                  context.colors.textDisabled,
                                            ),
                                          )
                                        : Icon(
                                            Icons.person,
                                            color: context.colors.textDisabled,
                                          ),
                                  ),
                                ),
                                if (isSelected)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 18,
                                      height: 18,
                                      decoration: BoxDecoration(
                                        color: context.colors.accent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.check,
                                        size: 12,
                                        color: context.colors.textPrimary,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              width: 60,
                              child: Text(
                                c.name.isEmpty
                                    ? AppLocalizations.of(
                                        context,
                                      ).ugcCharNameEmpty
                                    : c.name,
                                style: TextStyle(
                                  color: isSelected
                                      ? context.colors.textPrimary
                                      : context.colors.textTertiary,
                                  fontSize: 11,
                                ),
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).ugcCoverGenStyleLabel,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: styles.map((s) {
                  final id = s['id'] as String? ?? '';
                  final label = styleLabel(l10nStyles, id);
                  final isSelected = selectedStyle == id;
                  return ChoiceChip(
                    label: Text(
                      label,
                      style: TextStyle(
                        color: isSelected
                            ? context.colors.textPrimary
                            : context.colors.textSecondary,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: context.colors.accent,
                    backgroundColor: context.colors.cardBgElevated,
                    onSelected: (_) => setSheet(() => selectedStyle = id),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              ValueListenableBuilder<bool?>(
                valueListenable: syncReady,
                builder: (_, ready, __) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: context.colors.border),
                            ),
                            child: Text(
                              AppLocalizations.of(context).cancel,
                              style: TextStyle(
                                color: context.colors.textTertiary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: ready == true
                                ? () => Navigator.pop(ctx, true)
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: context.colors.accent,
                            ),
                            child: ready == null
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: context.colors.textPrimary,
                                    ),
                                  )
                                : Text(
                                    '${AppLocalizations.of(context).ugcCoverGenGenerate} (💎${selectedIds.length >= 2 ? 3 : selectedIds.length + 1})',
                                    style: TextStyle(
                                      color: context.colors.textPrimary,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                    if (ready == false)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          AppLocalizations.of(context).ugcAutoSaveError,
                          style: TextStyle(
                            color: context.colors.error,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    syncReadyDisposed = true;
    syncReady.dispose();

    if (confirmed != true || !mounted) {
      if (mounted) setState(() => _isGeneratingCover = false);
      return;
    }

    // 생성 중 로딩 다이얼로그
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: context.colors.cardBg,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: context.colors.accent),
              const SizedBox(height: 20),
              Text(
                AppLocalizations.of(context).ugcCharImageGenLoading,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                AppLocalizations.of(context).ugcCoverGenTitle,
                style: TextStyle(
                  color: context.colors.textTertiary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    String? generatedUrl;
    try {
      final res = await apiClient.generateCoverImage(
        _contentId!,
        characterIds: selectedIds.toList(),
        style: selectedStyle,
      );
      final url =
          res['thumbnail_url'] as String? ??
          res['image_url'] as String? ??
          res['url'] as String? ??
          '';
      generatedUrl = url.isNotEmpty ? url : null;
    } on DioException catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        _showApiError(e, AppLocalizations.of(context).ugcImageGenError);
      }
      if (mounted) setState(() => _isGeneratingCover = false);
      return;
    }
    if (mounted) Navigator.of(context, rootNavigator: true).pop();

    if (generatedUrl == null || !mounted) {
      if (mounted) setState(() => _isGeneratingCover = false);
      return;
    }

    // 전체화면 오버레이로 결과 표시 — 적용(true) or 닫기(null)
    final result = await FullscreenMediaOverlay.show(
      context: context,
      url: generatedUrl,
      isVideo: false,
      showApply: true,
    );

    if (mounted) setState(() => _isGeneratingCover = false);
    if (result?.applied == true && mounted) {
      setState(() => _coverImageUrl = generatedUrl);
      await _refreshContent();
    }
  }

  Future<String?> _showStylePickerAndGenerate({
    required String title,
    required Future<Map<String, dynamic>> Function(String style) onGenerate,
    required ValueNotifier<bool?> syncReady,
    bool showStylePicker = true,
  }) async {
    final l10nStyles = AppLocalizations.of(context);
    // 폴백은 id만 필요하며 라벨은 styleLabel()로 해석한다.
    const _fallback2 = [
      {'id': 'anime'},
      {'id': 'webtoon'},
      {'id': 'comics'},
      {'id': 'semi_realistic'},
      {'id': 'realistic'},
      {'id': 'diorama'},
      {'id': 'game_cg'},
      {'id': 'pixel_art'},
    ];
    final _loaded2 = ref.read(imageStylesProvider).value ?? [];
    final List<Map<String, dynamic>> styles = _loaded2.isNotEmpty
        ? _loaded2
        : _fallback2;
    String selectedStyle = 'anime';

    if (!mounted) return null;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: context.colors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                if (showStylePicker) ...[
                  Text(
                    AppLocalizations.of(context).ugcCharImageGenStyleSelect,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: styles.map((s) {
                      final id = s['id'] as String? ?? '';
                      final label = styleLabel(l10nStyles, id);
                      final isSelected = selectedStyle == id;
                      return ChoiceChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            color: isSelected
                                ? context.colors.textPrimary
                                : context.colors.textSecondary,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: context.colors.accent,
                        backgroundColor: context.colors.cardBgElevated,
                        onSelected: (_) => setSheet(() => selectedStyle = id),
                      );
                    }).toList(),
                  ),
                ] else
                  Text(
                    AppLocalizations.of(context).ugcCharCloseupKeepStyleHint,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 13,
                    ),
                  ),
                if (_isAdult) ...[
                  const SizedBox(height: 12),
                  Text(
                    AppLocalizations.of(context).ugcAdultGenNoRefundNotice,
                    style: TextStyle(
                      color: context.colors.warning,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                ValueListenableBuilder<bool?>(
                  valueListenable: syncReady,
                  builder: (_, ready, __) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: context.colors.border),
                              ),
                              child: Text(
                                AppLocalizations.of(context).cancel,
                                style: TextStyle(
                                  color: context.colors.textTertiary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: ready == true
                                  ? () => Navigator.pop(ctx, true)
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: context.colors.accent,
                              ),
                              child: ready == null
                                  ? SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: context.colors.textPrimary,
                                      ),
                                    )
                                  : Text(
                                      AppLocalizations.of(
                                        context,
                                      ).ugcCoverGenGenerate,
                                      style: TextStyle(
                                        color: context.colors.textPrimary,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                      if (ready == false)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            AppLocalizations.of(context).ugcAutoSaveError,
                            style: TextStyle(
                              color: context.colors.error,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return null;

    // 생성 중 로딩 다이얼로그
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: context.colors.cardBg,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: context.colors.accent),
              const SizedBox(height: 20),
              Text(
                AppLocalizations.of(context).ugcCharImageGenLoading,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  color: context.colors.textTertiary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    String? generatedUrl;
    try {
      final res = await onGenerate(selectedStyle);
      final url =
          res['base_image_url'] as String? ??
          res['image_url'] as String? ??
          res['url'] as String? ??
          '';
      generatedUrl = url.isNotEmpty ? url : null;
    } on DioException catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        _showApiError(e, AppLocalizations.of(context).ugcImageGenError);
      }
      return null;
    }
    if (mounted) Navigator.of(context, rootNavigator: true).pop();

    if (generatedUrl == null || !mounted) return null;

    // 전체화면 오버레이로 결과 표시 — 적용(true) or 닫기(null)
    final result = await FullscreenMediaOverlay.show(
      context: context,
      url: generatedUrl,
      isVideo: false,
      showApply: true,
    );

    return result?.applied == true ? generatedUrl : null;
  }

  Future<void> _openMediaLibraryForCharacter(int charIndex, {bool isCloseup = false}) async {
    final c = _characters[charIndex];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          isCloseup ? AppLocalizations.of(context).ugcCharCloseupModTitle : AppLocalizations.of(context).ugcCharImageModTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          isCloseup ? AppLocalizations.of(context).ugcCharCloseupModQuestion : AppLocalizations.of(context).ugcCharImageModQuestion,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.accent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              isCloseup ? AppLocalizations.of(context).ugcCharCloseupModButton : AppLocalizations.of(context).ugcCharImageModButton,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final id = _contentId;
    final charId = c.characterId;
    if (id == null || charId == null || charId.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      final targetType = isCloseup ? 'character_closeup' : 'character';
      final data = await apiClient.getMediaLibrary(type: targetType);
      if (!mounted) return;
      final charImages = (data['items'] as List? ?? [])
          .cast<Map<String, dynamic>>();
      if (!mounted) return;
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => _MediaPickerDialog(
          images: charImages,
          contentId: id,
          characterId: charId,
        ),
      );
      if (selected == null || !mounted) return;
      if (selected['clear'] == true) {
        await _clearContentImage(
          target: targetType,
          characterId: charId,
          onCleared: () => setState(() {
            if (isCloseup) {
              c.closeupImageUrl = null;
            } else {
              c.imageUrl = null;
              c.closeupImageUrl = null;
            }
          }),
        );
        return;
      }
      final selectedUrl = selected['url'] as String? ?? '';
      final mediaId = selected['id'] as String? ?? '';
      if (selectedUrl.isEmpty || mediaId.isEmpty || !mounted) return;
      await _applyContentImage(
        mediaId: mediaId,
        target: targetType,
        characterId: charId,
        onApplied: () => setState(() {
          if (isCloseup) {
            c.closeupImageUrl = selectedUrl;
          } else {
            c.imageUrl = selectedUrl;
            c.closeupImageUrl = null;
          }
        }),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcMediaLibError),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _extractStructureFromContext() async {
    if (_isLoading || _isExtractingStructure) return;

    if (widget.contentId != null && _contentStatus == 'registered') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).ugcExtractExistingDisabled,
          ),
        ),
      );
      return;
    }

    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).ugcExtractNoTitle)),
      );
      return;
    }
    if (_synopsisCtrl.text.trim().length < _kSynopsisMinLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            ).ugcExtractSynopsisShort(_kSynopsisMinLength),
          ),
        ),
      );
      return;
    }
    if (_contextCtrl.text.trim().length < _kContextMinLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            ).ugcExtractContextShort(_kContextMinLength),
          ),
        ),
      );
      return;
    }

    if (_hasStructureInput) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.colors.cardBg,
          title: Text(
            AppLocalizations.of(context).ugcExtractOverlapTitle,
            style: TextStyle(color: context.colors.textPrimary),
          ),
          content: Text(
            AppLocalizations.of(context).ugcExtractOverlapContent,
            style: TextStyle(color: context.colors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                AppLocalizations.of(context).cancel,
                style: TextStyle(color: context.colors.textTertiary),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                AppLocalizations.of(context).ugcExtractButton,
                style: TextStyle(color: context.colors.accent),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final saved = await _saveBeforeAiAction();
    if (!saved || !mounted) return;

    setState(() {
      _isExtractingStructure = true;
      _episodes.clear();
    });
    try {
      final res = await apiClient.extractContentStructure({
        'title': _titleCtrl.text.trim(),
        'synopsis': _synopsisCtrl.text.trim(),
        'context': _contextCtrl.text.trim(),
        'max_characters': 5,
        'max_events': 12,
        'era': _eraCtrl.text.trim().isEmpty ? '현대' : _eraCtrl.text.trim(),
        'background_description': _backgroundDescription,
        'is_adult': _isAdult,
        'source_language': ref.read(userProvider).uiLanguage,
        if (_contentId != null) 'content_id': _contentId,
      });
      if (!mounted) return;

      // 백엔드가 생성한 content_id 수신
      final resultId = res['content_id'] as String?;
      if (resultId != null) {
        _contentId = resultId;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, resultId);
      }

      setState(() {
        _evalResult = null;
        _structureRevision++;
      });
      await _refreshContent();
      await _updateEntrySnapshot();

      if (!mounted) return;
      final warnings =
          (res['warnings'] as List?)
              ?.map((w) => w.toString())
              .where((w) => w.trim().isNotEmpty)
              .toList() ??
          [];
      if (warnings.isNotEmpty) {
        await _showExtractionWarnings(warnings);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcExtractResultSaved),
          ),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      _showApiError(e, AppLocalizations.of(context).ugcExtractError);
    } finally {
      if (mounted) setState(() => _isExtractingStructure = false);
    }
  }

  static const _kExtractPollRetryDelay = Duration(seconds: 2);

  /// contentId의 상세 추출 진행 상황을 롱폴링하며 [_paidExtractStage] 등 진행률
  /// 상태를 갱신한다. 서버가 값이 바뀌거나 완료될 때까지 연결을 최대한 유지하다
  /// 응답하므로 성공 시엔 대기 없이 바로 이어서 호출한다. result를 받으면 폴링을
  /// 멈추고, error는 예외로 던진다.
  ///
  /// 진행 상황(progress)은 일방 전달 — 놓쳐도 다음 폴링에서 최신 상태를 받으므로
  /// 실패 시 재시도 없이 즉시 다음 폴링으로 이어간다. 최종 완료(result/error)만
  /// 재시도로 동기화하여 Cloud Run timeout 재시작 시에도 누락되지 않도록 한다.
  Future<void> _consumeExtractionProgress(String contentId) async {
    var sinceSeq = -1;
    var consecutiveErrors = 0;
    while (true) {
      if (!mounted) return;
      Map<String, dynamic> event;
      try {
        event = await apiClient.pollExtractionProgress(
          contentId,
          sinceSeq: sinceSeq,
        );
        consecutiveErrors = 0;
      } catch (_) {
        consecutiveErrors++;
        // 연속 실패가 쌓이면 서버가 추출을 소실한 것으로 간주
        if (consecutiveErrors >= 30) {
          throw ApiException(
            500,
            AppLocalizations.of(context).ugcExtractError,
            code: 'EXTRACTION_LOST',
          );
        }
        await Future.delayed(_kExtractPollRetryDelay);
        continue;
      }
      if (!mounted) return;
      sinceSeq = (event['_seq'] as num?)?.toInt() ?? sinceSeq;
      final type = event['type'] as String?;

      if (type == 'progress') {
        final stage = event['stage'] as String? ?? '';
        if (stage == 'scene_extraction') {
          setState(() {
            _paidExtractStage = stage;
            _paidExtractProcessed =
                (event['accumulated_chars'] as num?)?.toInt() ?? 0;
            _paidExtractTotal = (event['total_chars'] as num?)?.toInt() ?? 0;
          });
        } else if (stage == 'event_determination') {
          setState(() {
            _paidExtractStage = stage;
            _paidExtractProcessed =
                (event['processed_scenes'] as num?)?.toInt() ?? 0;
            _paidExtractTotal = (event['total_scenes'] as num?)?.toInt() ?? 0;
          });
        } else if (stage == 'event_relationship') {
          setState(() {
            _paidExtractStage = stage;
            _paidExtractProcessed = 0;
            _paidExtractTotal = 0;
          });
        }
      } else if (type == 'result') {
        final eventCount = (event['event_count'] as num?)?.toInt() ?? 0;
        final charCount =
            (event['character_count'] as num?)?.toInt() ??
            (event['char_count'] as num?)?.toInt() ??
            0;
        setState(() {
          _evalResult = null;
          _paidExtractionComplete = true;
          _paidExtractEventCount = eventCount;
          _paidExtractCharCount = charCount;
        });
        await _refreshContent();
        await _updateEntrySnapshot();
        await _showMergeCandidatesPopupIfAny(contentId);
        return;
      } else if (type == 'error') {
        final code = event['detail']?.toString();
        throw ApiException(
          500,
          code ?? AppLocalizations.of(context).ugcExtractError,
          code: code,
          params: {'categories': event['categories'] ?? const []},
        );
      }
    }
  }

  /// 편집 화면 진입 시 이미 백그라운드에서 추출이 진행 중이던 콘텐츠라면,
  /// 그 진행 상황을 이어서 구독한다. 완료/오류 전까지 화면 전체 입력을 잠근다.
  Future<void> _resumeExtractionWatch(String contentId) async {
    setState(() {
      _isPaidExtracting = true;
      _entryExtractionLocked = true;
      _paidExtractStage = 'scene_extraction';
      _paidExtractProcessed = 0;
      _paidExtractTotal = 0;
    });
    try {
      await _consumeExtractionProgress(contentId);
    } on ApiException catch (e) {
      if (!mounted) return;
      await _showExtractErrorAndLeave(
        e.localizedMessage(context),
        categories: e.params['categories'] as List?,
      );
    } catch (e) {
      if (!mounted) return;
      await _showExtractErrorAndLeave(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isPaidExtracting = false;
          _entryExtractionLocked = false;
          _paidExtractStage = '';
          _paidExtractProcessed = 0;
          _paidExtractTotal = 0;
        });
      }
    }
  }

  Future<void> _extractStructurePaid() async {
    if (_isLoading || _isExtractingStructure || _isPaidExtracting) return;

    if (widget.contentId != null && _contentStatus == 'registered') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).ugcExtractExistingDisabled,
          ),
        ),
      );
      return;
    }

    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).ugcExtractNoTitle)),
      );
      return;
    }
    if (_synopsisCtrl.text.trim().length < _kSynopsisMinLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            ).ugcExtractSynopsisShort(_kSynopsisMinLength),
          ),
        ),
      );
      return;
    }
    if (_contextCtrl.text.trim().length < _kContextMinLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
              context,
            ).ugcExtractContextShort(_kContextMinLength),
          ),
        ),
      );
      return;
    }

    final user = ref.read(userProvider);
    if (user.gems < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).ugcExtractPaidGemInsufficient,
          ),
        ),
      );
      return;
    }

    final confirmMsg = _hasStructureInput
        ? AppLocalizations.of(context).ugcExtractPaidConfirmExisting
        : AppLocalizations.of(context).ugcExtractPaidConfirmNew;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).ugcExtractPaidTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              confirmMsg,
              style: TextStyle(color: context.colors.textSecondary),
            ),
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).ugcExtractNoRefundNotice,
              style: TextStyle(color: context.colors.warning, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcExtractPaidButton,
              style: TextStyle(color: context.colors.warning),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final saved = await _saveBeforeAiAction();
    if (!saved || !mounted) return;

    setState(() {
      _isPaidExtracting = true;
      _paidExtractStage = 'scene_extraction';
      _episodes.clear();
      _paidExtractProcessed = 0;
      _paidExtractTotal = 0;
    });

    try {
      // 서버는 즉시 content_id만 반환하고 백그라운드로 추출을 이어간다
      // (Cloud Run 요청 timeout의 영향을 받지 않음). 이후 진행 상황은
      // contents_public/{content_id}.extraction_progress 필드를 Firestore
      // 리스너로 구독해서 받는다 — 앱이 잠시 백그라운드로 가거나 네트워크가
      // 끊겨도 재연결 시 최신 상태를 그대로 이어받는다.
      final startedContentId = await apiClient.startContentStructureExtraction({
        'title': _titleCtrl.text.trim(),
        'synopsis': _synopsisCtrl.text.trim(),
        'context': _contextCtrl.text.trim(),
        'max_characters': user.maxCharacters,
        'max_events': user.maxEvents,
        'source_language': ref.read(userProvider).uiLanguage,
        'era': _eraCtrl.text.trim().isEmpty ? '현대' : _eraCtrl.text.trim(),
        'background_description': _backgroundDescription,
        'is_adult': _isAdult,
        if (_contentId != null) 'content_id': _contentId,
      });
      _contentId = startedContentId;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPrefContentId, startedContentId);

      await _consumeExtractionProgress(startedContentId);
    } on ApiException catch (e) {
      if (!mounted) return;
      await _showExtractErrorAndLeave(
        e.localizedMessage(context),
        categories: e.params['categories'] as List?,
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).ugcExtractPaidError;
      await _showExtractErrorAndLeave(msg);
    } catch (e) {
      if (!mounted) return;
      await _showExtractErrorAndLeave(e.toString());
    } finally {
      if (mounted) {
        setState(() {
          _isPaidExtracting = false;
          _paidExtractStage = '';
          _paidExtractProcessed = 0;
          _paidExtractTotal = 0;
        });
      }
    }
  }

  /// 상세 추출 중 오류 발생 시: 오류 안내 후 창작 허브(이전 화면)로 돌아간다.
  /// 무료 추출은 1회 호출이라 재시도할 진행 상태가 없어 자연스럽게 취소된다.
  Future<void> _showExtractErrorAndLeave(
    String message, {
    List<dynamic>? categories,
  }) async {
    final l10n = AppLocalizations.of(context);
    final labels = (categories ?? const []).map((c) {
      if (c is Map) {
        final key = (c['key'] ?? '').toString();
        final confidence = (c['confidence'] as num?)?.toInt() ?? 100;
        final label = moderationCategoryLabel(l10n, key);
        return label.isNotEmpty ? '$label $confidence%' : '';
      }
      return moderationCategoryLabel(l10n, c.toString());
    }).where((s) => s.isNotEmpty).toSet().toList();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(ctx).ugcExtractErrorDialogTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: TextStyle(color: context.colors.textSecondary),
            ),
            if (labels.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                labels.join(', '),
                style: TextStyle(
                  color: context.colors.error,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(ctx).confirm,
              style: TextStyle(color: context.colors.accent),
            ),
          ),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  /// 추출 진행 중 화면을 나가려 할 때 선택지를 묻는다.
  /// 반환값: 'background'(백그라운드에서 계속 진행하고 나가기), 'cancel'(추출 취소하고
  /// 나가기), null(계속 보기 — 화면에 남음).
  Future<String?> _confirmLeaveDuringExtraction() async {
    final l10n = AppLocalizations.of(context);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.ugcExtractCancelConfirmTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.ugcExtractCancelConfirmMessage,
              style: TextStyle(color: context.colors.textSecondary),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.ugcExtractNoRefundNotice,
              style: TextStyle(color: context.colors.warning, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: Text(
              l10n.ugcExtractCancelWaitButton,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'background'),
            child: Text(
              l10n.ugcExtractBackgroundButton,
              style: TextStyle(color: context.colors.info),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: Text(
              l10n.ugcExtractStopButton,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaidExtractionComplete() {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.colors.successSurface,
        border: Border.all(color: context.colors.success.withOpacity(0.4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle, color: context.colors.success, size: 20),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context).ugcExtractCompleteTitle,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.of(context).ugcExtractCompleteMessage(
              _paidExtractEventCount,
              _paidExtractCharCount,
            ),
            style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildPaidExtractionProgress() {
    final l = AppLocalizations.of(context);
    final stages = [
      ('scene_extraction', l.ugcExtractProgressAnalyzingScenes),
      ('event_determination', l.ugcExtractProgressAnalyzingFlow),
      ('event_relationship', l.ugcExtractProgressAnalyzingRelations),
    ];
    const stageOrder = [
      'scene_extraction',
      'event_determination',
      'event_relationship',
    ];
    final currentIdx = stageOrder.indexOf(_paidExtractStage);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        border: Border.all(color: context.colors.warning.withOpacity(0.4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).ugcExtractProgressTitle,
            style: TextStyle(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 16),
          ...stages.indexed.map((entry) {
            final idx = entry.$1;
            final (stageId, label) = entry.$2;
            final isCurrent = _paidExtractStage == stageId;
            final isDone = currentIdx > idx;

            final hasProgress = isCurrent && _paidExtractTotal > 0;
            final progress = hasProgress
                ? _paidExtractProcessed / _paidExtractTotal
                : null;
            final progressText = hasProgress
                ? (stageId == 'scene_extraction'
                      ? '$_paidExtractProcessed / ${_paidExtractTotal}${AppLocalizations.of(context).ugcExtractProgressCharUnit}'
                      : '$_paidExtractProcessed / ${_paidExtractTotal}${AppLocalizations.of(context).ugcExtractProgressSceneUnit}')
                : '';

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isDone
                            ? Icons.check_circle
                            : (isCurrent
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off),
                        color: isDone
                            ? context.colors.success
                            : (isCurrent
                                  ? context.colors.warning
                                  : context.colors.textDisabled),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        label,
                        style: TextStyle(
                          color: isDone
                              ? context.colors.textTertiary
                              : (isCurrent
                                    ? context.colors.textPrimary
                                    : context.colors.textDisabled),
                          fontSize: 13,
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      if (isCurrent && _paidExtractTotal == 0) ...[
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            color: context.colors.warning,
                            strokeWidth: 2,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 26),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            value: progress,
                            backgroundColor: context.colors.divider,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              context.colors.warning,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(progress * 100).toStringAsFixed(0)}%  $progressText',
                            style: TextStyle(
                              color: context.colors.textTertiary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (isCurrent &&
                      _paidExtractTotal == 0 &&
                      stageId == 'event_relationship') ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: EdgeInsets.only(left: 26),
                      child: LinearProgressIndicator(
                        backgroundColor: context.colors.divider,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          context.colors.warning,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _showExtractionWarnings(List<String> warnings) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).ugcExtractWarningTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).ugcExtractWarningDesc,
              style: TextStyle(color: context.colors.textSecondary),
            ),
            const SizedBox(height: 12),
            ...warnings.map(
              (w) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '- $w',
                  style: TextStyle(color: context.colors.warning, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(context).confirm,
              style: TextStyle(color: context.colors.accent),
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _buildContentPayload({
    bool draft = false,
    bool includeContentId = true,
  }) => {
    if (includeContentId && _contentId != null) 'content_id': _contentId,
    'title': _titleCtrl.text.trim(),
    'synopsis': _synopsisCtrl.text.trim(),
    'context': _contextCtrl.text.trim(),
    'background': {
      'era': _eraCtrl.text.trim().isEmpty ? '현대' : _eraCtrl.text.trim(),
      'time_of_day': _backgroundTimeOfDay.isEmpty
          ? 'midnight'
          : _backgroundTimeOfDay,
      'special': _backgroundSpecial.isEmpty ? 'none' : _backgroundSpecial,
      'description': _backgroundDescription.isEmpty
          ? '기본 배경'
          : _backgroundDescription,
    },
    'characters': draft
        ? _buildCharactersDraftPayload()
        : _buildCharactersPayload(),
    'initial_relations': _buildRelationshipsPayload(),
    'events': _buildEventsPayload(),
    'is_adult': _isAdult,
    'audio_settings': _buildAudioSettingsPayload(),
    'max_players': _maxPlayers,
    'game_mode': _gameMode,
    'turn_time_limit': _turnTimeLimit,
    'timeout_change': _timeoutChange,
    'game_rules': _gameRulesCtrl.text.trim(),
    'allow_late_join': _allowLateJoin,
    'party_size_limit': _partySizeLimit,
    'allow_party_change': _allowPartyChange,
    'individual_activity_allowed': _individualActivityAllowed,
    'temp_solo_allowed': _tempSoloAllowed,
    'character_selection': _characterSelection,
    'character_selection_public': _characterSelectionPublic,
    'conflict_resolution': _conflictResolution,
  };

  Map<String, dynamic> _buildUpdatePayload() =>
      _buildContentPayload(includeContentId: false);

  void _applyCharacterIdsFromResponse(Map<String, dynamic> data) {
    final chars =
        (data['characters'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    if (chars.isNotEmpty) {
      for (int i = 0; i < chars.length && i < _characters.length; i++) {
        _characters[i].characterId = chars[i]['character_id'] as String?;
      }
      return;
    }

    final ids =
        (data['character_ids'] as List?)?.map((e) => e.toString()).toList() ??
        [];
    for (int i = 0; i < ids.length && i < _characters.length; i++) {
      _characters[i].characterId = ids[i];
    }
  }

  Future<bool> _saveDraftToApi() async {
    if (_isLoading) return false;
    setState(() {
      _isLoading = true;
      _isSaving = true;
    });
    try {
      final res = await apiClient.saveContentDraft(
        _buildContentPayload(draft: true),
      );
      _contentId = res['content_id'] as String? ?? _contentId;
      _contentStatus = res['status'] as String? ?? 'draft';
      _applyCharacterIdsFromResponse(res);
      _hasChanges = false;
      if (_contentId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, _contentId!);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcAutoSaveSuccess),
          ),
        );
      }
      return true;
    } on DioException catch (e) {
      if (!mounted) return false;
      _showApiError(e, AppLocalizations.of(context).ugcSaveError);
      return false;
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
          _isSaving = false;
        });
    }
  }

  /// 구조 추출/에피소드 생성 실행 전 제목·시놉시스·시대배경·성인 콘텐츠 여부·
  /// 원본 콘텐츠를 저장. 공개작이면 비공개 전환 동의를 먼저 받는다.
  Future<bool> _saveBeforeAiAction() {
    return _isPublished ? _savePublishedAsDraft() : _saveDraftToApi();
  }

  Future<bool> _savePublishedAsDraft() async {
    if (_contentId == null) return false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(
          AppLocalizations.of(context).ugcSavePublishedTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).ugcSavePublishedDesc,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.warning,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcSavePublishedButton,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return false;

    setState(() {
      _isLoading = true;
      _isSaving = true;
    });
    try {
      await apiClient.updateContent(_contentId!, _buildUpdatePayload());
      if (mounted) {
        setState(() {
          _isPublished = false;
          _contentStatus = 'saved';
          _hasChanges = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).ugcSavePublishedSuccess),
          ),
        );
      }
      return true;
    } on DioException catch (e) {
      if (!mounted) return false;
      _showApiError(e, AppLocalizations.of(context).ugcSaveError);
      return false;
    } finally {
      if (mounted)
        setState(() {
          _isLoading = false;
          _isSaving = false;
        });
    }
  }

  Future<void> _confirmUnlockEdit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(
          AppLocalizations.of(context).ugcUnlockEditTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).ugcUnlockEditDesc,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.warning,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcUnlockEditButton,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    if (_contentId == null) {
      setState(() => _editUnlocked = true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      await apiClient.unpublishContent(_contentId!);
      if (mounted) {
        setState(() {
          _contentStatus = 'saved';
          _isPublished = false;
          _editUnlocked = true;
        });
      }
    } on DioException catch (e) {
      if (!mounted) return;
      _showApiError(e, AppLocalizations.of(context).ugcRegisterError);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── 에피소드 삭제 ──────────────────────────────────────────────────────

  // 에피소드 선택 시 전문(full text)을 스크롤 가능한 팝업으로 표시.
  Future<void> _showEpisodeFullText(_EpisodeInfo ep) async {
    final l10n = AppLocalizations.of(context);
    final header =
        '${l10n.ugcEpisodeLabel} ${_episodes.first.charOffset > 0 ? '+' : ''}${ep.episodeNumber}';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(
          ep.title.isNotEmpty ? '$header · ${ep.title}' : header,
          style: TextStyle(color: context.colors.textPrimary, fontSize: 16),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              ep.text.isNotEmpty ? ep.text : '—',
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.close,
                style: TextStyle(color: context.colors.accent)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteEpisode(_EpisodeInfo ep) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          '${l10n.ugcEpisodeLabel} ${ep.episodeNumber} ${l10n.ugcEpisodeDeleteTitle}',
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          l10n.ugcEpisodeDeleteConfirm,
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
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.confirm,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _contentId == null) return;

    setState(() {
      _isLoading = true;
      _deletingEpisodeId = ep.episodeId;
    });
    try {
      await apiClient.deleteEpisode(_contentId!, ep.episodeId);
      await _loadExistingContent(contentId: _contentId!);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.ugcEpisodeDeleteSuccess)));
      }
    } on DioException catch (e) {
      if (!mounted) return;
      _showApiError(e, l10n.ugcEpisodeDeleteError);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _deletingEpisodeId = null;
        });
      }
    }
  }

  // ── 에피소드 생성 ──────────────────────────────────────────────────────

  Future<void> _generateEpisode() async {
    final synopsis = _synopsisCtrl.text.trim();
    if (synopsis.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).ugcSynopsisMinError),
        ),
      );
      return;
    }

    final user = ref.read(userProvider);
    if (user.gems < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).ugcEpisodeGemInsufficient),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(AppLocalizations.of(context).ugcEpisodeGenerateButton),
        content: Text(AppLocalizations.of(context).ugcEpisodeConfirmGenerate),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).confirm,
              style: TextStyle(color: context.colors.warning),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final saved = await _saveBeforeAiAction();
    if (!saved || !mounted) return;

    setState(() {
      _isGeneratingEpisode = true;
      _episodeGenStage = '';
    });

    try {
      final episodeNumber = _episodes.length + 1;
      final data = {
        if (_contentId != null) 'content_id': _contentId,
        if (_titleCtrl.text.trim().isNotEmpty) 'title': _titleCtrl.text.trim(),
        'synopsis': synopsis,
        'era': _eraCtrl.text.trim().isEmpty ? '현대' : _eraCtrl.text.trim(),
        'background_description': _backgroundDescription,
        'episode_number': episodeNumber,
        'user_direction': _episodeDirectionCtrl.text.trim(),
        'source_language': ref.read(userProvider).uiLanguage,
        'is_adult': _isAdult,
      };

      await for (final event in apiClient.generateEpisodeStream(data)) {
        if (!mounted) return;
        final type = event['type'] as String? ?? '';
        if (type == 'progress') {
          setState(() => _episodeGenStage = event['stage'] as String? ?? '');
        } else if (type == 'result') {
          final resultContentId = event['content_id'] as String?;
          final episodeText = event['episode_text'] as String? ?? '';
          final episodeId = event['episode_id'] as String? ?? '';
          final eventData = event['event'] as Map<String, dynamic>? ?? {};
          if (resultContentId != null) _contentId = resultContentId;

          setState(() {
            _episodes.add(
              _EpisodeInfo(
                episodeId: episodeId,
                episodeNumber: episodeNumber,
                title: event['episode_title'] as String? ?? '',
                text: episodeText,
                eventId: eventData['event_id'] as String? ?? '',
                charOffset: _contextCtrl.text.length,
                charLength: episodeText.length,
              ),
            );

            if (_contextCtrl.text.isNotEmpty) {
              _contextCtrl.text = '${_contextCtrl.text}\n\n$episodeText';
            } else {
              _contextCtrl.text = episodeText;
            }

            _episodeDirectionCtrl.clear();
            _isGeneratingEpisode = false;
            _episodeGenStage = '';
          });

          await _refreshContent();
          if (_contentId != null) {
            await _showMergeCandidatesPopupIfAny(_contentId!);
          }
          ref.read(userProvider.notifier).fetchMe();
        } else if (type == 'error') {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(event['detail'] as String? ?? 'Error')),
            );
          }
          ref.read(userProvider.notifier).fetchMe();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGeneratingEpisode = false;
          _episodeGenStage = '';
        });
      }
    }
  }

  // ── 에피소드 다시 생성 (가장 최근 에피소드만) ──────────────────────────
  Future<void> _regenerateEpisode(_EpisodeInfo ep) async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final l10n = AppLocalizations.of(ctx);
        return AlertDialog(
          backgroundColor: ctx.colors.cardBg,
          title: Text(l10n.ugcEpisodeRegenerateTitle,
              style: TextStyle(color: ctx.colors.textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.ugcEpisodeRegenerateConfirm,
                style: TextStyle(
                  color: ctx.colors.textTertiary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                maxLines: 3,
                maxLength: 500,
                style: TextStyle(color: ctx.colors.textPrimary),
                decoration: InputDecoration(
                  hintText: l10n.ugcEpisodeRegenerateHint,
                  hintStyle: TextStyle(color: ctx.colors.textDisabled),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel,
                  style: TextStyle(color: ctx.colors.textTertiary)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.confirm,
                  style: TextStyle(color: ctx.colors.warning)),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final saved = await _saveBeforeAiAction();
    if (!saved || !mounted) return;

    setState(() => _isRegeneratingEpisode = true);
    try {
      final data = {
        'content_id': _contentId,
        'episode_id': ep.episodeId,
        'user_direction': ctrl.text.trim(),
        'source_language': ref.read(userProvider).uiLanguage,
      };

      await for (final event in apiClient.regenerateEpisodeStream(data)) {
        if (!mounted) return;
        final type = event['type'] as String? ?? '';
        if (type == 'result') {
          await _refreshContent();
          if (_contentId != null) {
            await _showMergeCandidatesPopupIfAny(_contentId!);
          }
          ref.read(userProvider.notifier).fetchMe();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content:
                    Text(AppLocalizations.of(context).ugcEpisodeRegenerateSuccess)));
          }
        } else if (type == 'error') {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(event['detail'] as String? ?? 'Error')),
            );
          }
          ref.read(userProvider.notifier).fetchMe();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _isRegeneratingEpisode = false);
    }
  }

  // ── What if / 속편 작성 ──────────────────────────────────────────────
  List<Widget> _buildWhatIfSequelFields() {
    final l10n = AppLocalizations.of(context);
    return [
      const SizedBox(height: 24),
      Text(
        l10n.ugcWhatIfSectionTitle,
        style: TextStyle(
          color: context.colors.textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        l10n.ugcWhatIfSectionHint,
        style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _contentId == null ? null : _whatIfFlow,
              icon: Icon(Icons.alt_route, size: 18, color: context.colors.accent),
              label: Text(l10n.ugcWhatIfButton,
                  style: TextStyle(color: context.colors.accent)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _contentId == null ? null : _sequelFlow,
              icon: Icon(Icons.menu_book, size: 18, color: context.colors.accent),
              label: Text(l10n.ugcSequelButton,
                  style: TextStyle(color: context.colors.accent)),
            ),
          ),
        ],
      ),
    ];
  }

  /// 등록된 콘텐츠는 복제본에서 자동 진행됨을 알리는 안내(잠금 상태에서만 표시).
  Widget _registeredCopyNote(BuildContext ctx) {
    if (!_isRegistrationLocked) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(ctx);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.copy, size: 14, color: ctx.colors.textTertiary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(l10n.ugcWhatIfDuplicateRecommend,
                  style:
                      TextStyle(color: ctx.colors.textTertiary, fontSize: 12)),
            ),
          ],
        ),
        const Divider(height: 24),
      ],
    );
  }

  void _showApiError(DioException e, String fallback) {
    if (!mounted) return;
    final apiError = e.error;
    if (apiError is ApiException && apiError.code == 'CONTENT_MODERATION_BLOCKED') {
      showModerationBlockedDialog(
        context,
        (apiError.params['categories'] as List?) ?? const [],
      );
      return;
    }
    final msg = (apiError is ApiException)
        ? apiError.localizedMessage(context)
        : fallback;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _whatIfFlow() async {
    if (!await _syncBeforeImageGen()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).ugcBgmSaveRequiredError)),
        );
      }
      return;
    }
    if (!mounted) return;
    final ctrl = TextEditingController();
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final l10n = AppLocalizations.of(ctx);
          Future<void> run(Future<Map<String, dynamic>> Function() call,
              {required bool isEvents}) async {
            setD(() => busy = true);
            try {
              final res = await call();
              // 등록된 콘텐츠였다면 서버가 복제본을 만들어 새 id를 반환 → 복제본으로 전환.
              final newId = res['content_id'] as String?;
              if (newId != null && newId != _contentId) {
                setState(() => _contentId = newId);
              }
              if (!mounted) return;
              await _loadExistingContent(contentId: _contentId!);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(isEvents
                        ? l10n.ugcWhatIfEventsDone
                        : l10n.ugcWhatIfStoryDone)));
              }
            } on DioException catch (e) {
              _showApiError(e, l10n.ugcWhatIfError);
            } finally {
              if (ctx.mounted) setD(() => busy = false);
            }
          }

          return AlertDialog(
            backgroundColor: ctx.colors.cardBg,
            title: Text(l10n.ugcWhatIfButton,
                style: TextStyle(color: ctx.colors.textPrimary)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _registeredCopyNote(ctx),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    maxLength: 1000,
                    style: TextStyle(color: ctx.colors.textPrimary),
                    decoration: InputDecoration(
                      hintText: l10n.ugcWhatIfChangeHint,
                      hintStyle: TextStyle(color: ctx.colors.textDisabled),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (busy)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: ctx.colors.accent),
                  ),
                )
              else ...[
                TextButton(
                  onPressed: ctrl.text.trim().isEmpty
                      ? null
                      : () => run(() => apiClient.whatifEvents(_contentId!, ctrl.text.trim()),
                          isEvents: true),
                  child: Text(l10n.ugcWhatIfEventsAction),
                ),
                TextButton(
                  onPressed: () => run(() => apiClient.whatifStory(_contentId!),
                      isEvents: false),
                  child: Text(l10n.ugcWhatIfStoryAction),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _sequelFlow() async {
    if (!await _syncBeforeImageGen()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).ugcBgmSaveRequiredError)),
        );
      }
      return;
    }
    if (!mounted) return;
    final ctrl = TextEditingController();
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final l10n = AppLocalizations.of(ctx);
          return AlertDialog(
            backgroundColor: ctx.colors.cardBg,
            title: Text(l10n.ugcSequelButton,
                style: TextStyle(color: ctx.colors.textPrimary)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _registeredCopyNote(ctx),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    maxLength: 1000,
                    style: TextStyle(color: ctx.colors.textPrimary),
                    decoration: InputDecoration(
                      hintText: l10n.ugcSequelHint,
                      hintStyle: TextStyle(color: ctx.colors.textDisabled),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (busy)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: ctx.colors.accent),
                  ),
                )
              else
                TextButton(
                  onPressed: ctrl.text.trim().isEmpty
                      ? null
                      : () async {
                          setD(() => busy = true);
                          try {
                            final res = await apiClient.writeSequel(
                                _contentId!, ctrl.text.trim());
                            // 등록본이면 복제본 id로 전환 후 로드.
                            final newId = res['content_id'] as String?;
                            if (newId != null && newId != _contentId) {
                              setState(() => _contentId = newId);
                            }
                            if (!mounted) return;
                            await _loadExistingContent(contentId: _contentId!);
                            if (!mounted) return;
                            if (ctx.mounted) Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text(l10n.ugcSequelDone)));
                          } on DioException catch (e) {
                            _showApiError(e, l10n.ugcWhatIfError);
                          } finally {
                            if (ctx.mounted) setD(() => busy = false);
                          }
                        },
                  child: Text(l10n.ugcSequelAction),
                ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildEpisodeGenerationFields() {
    final l10n = AppLocalizations.of(context);
    return [
      const SizedBox(height: 16),
      Text(
        l10n.ugcEpisodeGenerationSubtitle,
        style: TextStyle(
          color: context.colors.textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 8),
      if (_episodes.isNotEmpty) ...[
        Text(
          l10n.ugcEpisodeListTitle,
          style: TextStyle(
            color: context.colors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        ..._episodes.map(
          (ep) => GestureDetector(
            onTap: () => _showEpisodeFullText(ep),
            child: Card(
            color: context.colors.cardBg,
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: RichText(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: '${l10n.ugcEpisodeLabel} ${_episodes.first.charOffset > 0 ? '+' : ''}${ep.episodeNumber}',
                                style: TextStyle(
                                  color: context.colors.warning,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              if (ep.title.isNotEmpty)
                                TextSpan(
                                  text: '  ${ep.title}',
                                  style: TextStyle(
                                    color: context.colors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (ep.episodeId == _episodes.last.episodeId)
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            iconSize: 16,
                            icon: _isRegeneratingEpisode
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      color: context.colors.warning,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    Icons.refresh,
                                    color: context.colors.warning,
                                  ),
                            tooltip: l10n.ugcEpisodeRegenerateTooltip,
                            onPressed: (_isLoading || _isRegeneratingEpisode)
                                ? null
                                : () => _regenerateEpisode(ep),
                          ),
                        ),
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          iconSize: 16,
                          icon: _deletingEpisodeId == ep.episodeId
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: context.colors.error,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  Icons.delete_outline,
                                  color: context.colors.error,
                                ),
                          tooltip: l10n.ugcEpisodeDeleteTooltip,
                          onPressed: (_isLoading || _isRegeneratingEpisode)
                                ? null
                                : () => _confirmDeleteEpisode(ep),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ep.text.length > 200
                        ? '${ep.text.substring(0, 200)}...'
                        : ep.text,
                    style: TextStyle(
                      color: context.colors.textSecondary,
                      fontSize: 12,
                    ),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      if (_isGeneratingEpisode)
        SizedBox(
          width: double.infinity,
          child: Card(
            color: context.colors.cardBg,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
              child: Column(
                children: [
                  CircularProgressIndicator(color: context.colors.warning),
                  const SizedBox(height: 16),
                  Text(
                    _episodeGenStage == 'generating'
                        ? l10n.ugcEpisodeGenerating
                        : _episodeGenStage == 'extracting'
                        ? l10n.ugcEpisodeExtracting
                        : l10n.ugcEpisodeGenerating,
                    style: TextStyle(
                      color: context.colors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
      else ...[
        _buildTextField(
          context,
          hint: l10n.ugcEpisodeDirectionHint,
          controller: _episodeDirectionCtrl,
          maxLines: 2,
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: OutlinedButton.icon(
            onPressed:
                (_isLoading ||
                    _isGeneratingEpisode ||
                    _isRegeneratingEpisode ||
                    _isPaidExtracting ||
                    _isExtractingStructure)
                ? null
                : _generateEpisode,
            icon: Icon(
              Icons.auto_stories,
              color: context.colors.warning,
              size: 18,
            ),
            label: Text(
              _episodes.isEmpty
                  ? l10n.ugcEpisodeGenerateButton
                  : l10n.ugcEpisodeNextButton,
              style: TextStyle(
                color: context.colors.warning,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: context.colors.warning),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ),
      ],
    ];
  }

  // ───────────────────────────────────────────────────────────────────────
  // build() 섹션 빌더 — 거대한 build()의 가독성을 위해 인라인 위젯 트리를 분리.
  // 모두 인스턴스 메서드로 유지되어 화면 상태에 직접 접근한다(동작 변화 없음).
  // ───────────────────────────────────────────────────────────────────────

  // 기본 정보: 제목/시놉시스/컨텍스트/성인물 토글/시대/커버 이미지
  // 기본 정보: 제목/시놉시스/시대/성인물 토글
  List<Widget> _buildBasicInfoFields({
    required int synopsisLen,
  }) {
    return [
      _buildTextField(
        context,
        label: AppLocalizations.of(context).ugcTitleLabel,
        hint: AppLocalizations.of(context).ugcTitleHint,
        controller: _titleCtrl,
      ),
      const SizedBox(height: 16),
      _buildTextField(
        context,
        label: AppLocalizations.of(context).ugcSynopsisLabel,
        hint: AppLocalizations.of(context).ugcSynopsisHint,
        controller: _synopsisCtrl,
        counter: _buildCounter(context, synopsisLen, _kSynopsisMinLength),
      ),
      const SizedBox(height: 16),
      _buildTextField(
        context,
        label: AppLocalizations.of(context).ugcEraLabel,
        hint: AppLocalizations.of(context).ugcEraHint,
        controller: _eraCtrl,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context).ugcNsfwLabel,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppLocalizations.of(context).ugcNsfwDesc,
                  style: TextStyle(
                    color: context.colors.textTertiary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _isAdult,
            onChanged: (v) => setState(() {
              _isAdult = v;
              _scheduleSave();
            }),
            activeColor: context.colors.error,
          ),
        ],
      ),
    ];
  }

  // 커버 이미지 및 메인 BGM 섹션
  List<Widget> _buildCoverImageAndBgmFields() {
    return [
      Row(
        children: [
          GestureDetector(
            onTap: _openCoverImagePicker,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: _coverImageUrl != null
                  ? CachedNetworkImage(
                      imageUrl: _coverImageUrl!,
                      cacheKey: _coverImageUrl.hashCode.toString(),
                      width: 80,
                      height: 120,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Icon(
                        Icons.broken_image,
                        color: context.colors.border,
                      ),
                    )
                  : SizedBox(
                      width: 80,
                      height: 120,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.colors.divider,
                        ),
                        child: Icon(
                          Icons.image,
                          color: context.colors.textDisabled,
                          size: 24,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed:
                  (_isLoading || _isGeneratingCover || _contentId == null)
                  ? null
                  : _openCoverImageGen,
              icon: Icon(
                Icons.image_outlined,
                color: context.colors.warning,
                size: 18,
              ),
              label: Text(
                _coverImageUrl != null
                    ? AppLocalizations.of(context).ugcCoverImageExistingButton
                    : AppLocalizations.of(context).ugcCoverImageNewButton,
                style: TextStyle(color: context.colors.warning),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: context.colors.warning),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      SizedBox(key: _keyAudio),
      Text(
        AppLocalizations.of(context).ugcMainThemeBgm,
        style: TextStyle(
          color: context.colors.textPrimary,
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.colors.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.colors.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildBgmDropdown(_themeBgmItem, (v) => _themeBgmItem = v),
                ),
                const SizedBox(width: 8),
                if (_isGeneratingThemeBgm)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => _generateBgmFlow(bgmType: 'theme'),
                    icon: Icon(
                      Icons.auto_awesome,
                      color: context.colors.accent,
                      size: 16,
                    ),
                    label: Text(
                      (_themeBgmItem?['url'] as String?)?.isNotEmpty == true
                          ? AppLocalizations.of(context).ugcBgmGenButtonRegen
                          : AppLocalizations.of(context).ugcBgmGenButtonNew,
                      style: TextStyle(
                        color: context.colors.accent,
                        fontSize: 12,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: context.colors.accent),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 32),
                    ),
                  ),
              ],
            ),
            if (_audioCatalog.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  AppLocalizations.of(context).ugcBgmShopNote,
                  style: TextStyle(
                    color: context.colors.border,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  // 원본 텍스트 접이식(Collapsible) 섹션 (기본 접힘: 펼쳐서 편집)
  Widget _buildContextSection({
    required int contextLen,
    required int contextMaxLength,
  }) {
    final l10n = AppLocalizations.of(context);

    return Container(
      margin: const EdgeInsets.only(top: 16, bottom: 8),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _isContextExpanded = !_isContextExpanded;
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Row(
                children: [
                  Icon(
                    Icons.text_snippet_outlined,
                    color: context.colors.accent,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.ugcContextLabel,
                          style: TextStyle(
                            color: context.colors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          contextLen > 0
                              ? '$contextLen자 입력됨 · ${_isContextExpanded ? "접기" : "펼쳐서 편집"}'
                              : '펼쳐서 편집',
                          style: TextStyle(
                            color: context.colors.textTertiary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _isContextExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: context.colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_isContextExpanded) ...[
            Divider(height: 1, color: context.colors.divider),
            Padding(
              padding: const EdgeInsets.all(14.0),
              child: _buildTextField(
                context,
                label: l10n.ugcContextLabel,
                hint: l10n.ugcContextHint(_kContextMinLength),
                controller: _contextCtrl,
                maxLines: 6,
                maxLength: contextMaxLength,
                counter: _buildCounter(context, contextLen, _kContextMinLength),
                onChanged: _onContextDirectEdit,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // 구조 자동 추출 버튼(무료/유료) 및 안내 문구
  List<Widget> _buildStructureExtractionFields() {
    return [
      const SizedBox(height: 12),
      Text(
        AppLocalizations.of(context).ugcStructureExtractionSubtitle,
        style: TextStyle(
          color: context.colors.textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 8),
      if (_isPaidExtracting)
        _buildPaidExtractionProgress()
      else
        Column(
          children: [
            if (_paidExtractionComplete) _buildPaidExtractionComplete(),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed:
                          (_isLoading ||
                              _isExtractingStructure ||
                              _isPaidExtracting)
                          ? null
                          : _extractStructureFromContext,
                      icon: _isExtractingStructure
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                color: context.colors.info,
                                strokeWidth: 2,
                              ),
                            )
                          : Icon(
                              Icons.auto_fix_high,
                              color: context.colors.info,
                              size: 18,
                            ),
                      label: Text(
                        _isExtractingStructure
                            ? AppLocalizations.of(context).ugcExtractingButton
                            : AppLocalizations.of(context).ugcFreeExtractButton,
                        style: TextStyle(
                          color: context.colors.info,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: context.colors.info),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed:
                          (_isLoading ||
                              _isExtractingStructure ||
                              _isPaidExtracting)
                          ? null
                          : _extractStructurePaid,
                      icon: Icon(
                        Icons.diamond_outlined,
                        color: context.colors.warning,
                        size: 18,
                      ),
                      label: Text(
                        AppLocalizations.of(context).ugcPaidExtractButton,
                        style: TextStyle(
                          color: context.colors.warning,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: context.colors.warning),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).ugcExtractionFastDesc,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.colors.textDisabled,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).ugcExtractionPrecisionDesc,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.colors.textDisabled,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      const SizedBox(height: 24),
    ];
  }

  // 참가자/게임 진행 설정
  List<Widget> _buildGameSettingsFields() {
    return [
      // ── 참가자 설정 ──
      const SizedBox(height: 20),
      Text(
        AppLocalizations.of(context).ugcParticipantsHeader,
        style: TextStyle(
          color: context.colors.textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Text(
            AppLocalizations.of(context).ugcMaxPlayersLabel,
            style: TextStyle(color: context.colors.textTertiary, fontSize: 13),
          ),
          const Spacer(),
          IconButton(
            icon: Icon(
              Icons.remove_circle_outline,
              color: context.colors.textTertiary,
              size: 20,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: _maxPlayers > 1
                ? () => setState(() {
                    _maxPlayers--;
                    _scheduleSave();
                  })
                : null,
          ),
          const SizedBox(width: 8),
          Text(
            _maxPlayers == 1
                ? AppLocalizations.of(context).gameMultiStatusSingle
                : '$_maxPlayers${AppLocalizations.of(context).ugcPlayersSuffix}',
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(
              Icons.add_circle_outline,
              color: context.colors.textTertiary,
              size: 20,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: _maxPlayers < 10
                ? () => setState(() {
                    _maxPlayers++;
                    _scheduleSave();
                  })
                : null,
          ),
        ],
      ),
      if (_maxPlayers >= 2) ...[
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              AppLocalizations.of(context).ugcGameModeLabel,
              style: TextStyle(
                color: context.colors.textTertiary,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'sync',
                  label: Text(
                    AppLocalizations.of(context).ugcGameModeTurn,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                ButtonSegment(
                  value: 'async',
                  label: Text(
                    AppLocalizations.of(context).ugcGameModeRealtime,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
              selected: {_gameMode},
              onSelectionChanged: (s) {
                final newMode = s.first;
                setState(() {
                  _gameMode = newMode;
                  if (newMode == 'sync' && _turnTimeLimit < 5) {
                    _turnTimeLimit = 5;
                  }
                  _scheduleSave();
                });
              },
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        if (_gameMode == 'sync') ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                AppLocalizations.of(context).ugcTurnLimitLabel,
                style: TextStyle(
                  color: context.colors.textTertiary,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: 180,
                child: Slider(
                  value: _timeLimitToIndex(_turnTimeLimit).toDouble(),
                  min: 0,
                  max: (_activeTicks.length - 1).toDouble(),
                  divisions: _activeTicks.length - 1,
                  label: _formatTimeLimit(_turnTimeLimit),
                  onChanged: (v) => setState(() {
                    _turnTimeLimit = _activeTicks[v.round()];
                    _scheduleSave();
                  }),
                ),
              ),
              Text(
                _formatTimeLimit(_turnTimeLimit),
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          if (_turnTimeLimit > 0) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  AppLocalizations.of(context).ugcTimeoutChangeLabel,
                  style: TextStyle(
                    color: context.colors.textTertiary,
                    fontSize: 13,
                  ),
                ),
                const Spacer(),
                DropdownButton<String>(
                  value: _timeoutChange,
                  dropdownColor: context.colors.cardBg,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 13,
                  ),
                  underline: const SizedBox(),
                  items: [
                    DropdownMenuItem(
                      value: 'none',
                      child: Text(
                        AppLocalizations.of(context).ugcTimeoutChangeNone,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'minor',
                      child: Text(
                        AppLocalizations.of(context).ugcTimeoutChangeMinor,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'moderate',
                      child: Text(
                        AppLocalizations.of(context).ugcTimeoutChangeModerate,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'drastic',
                      child: Text(
                        AppLocalizations.of(context).ugcTimeoutChangeDrastic,
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null)
                      setState(() {
                        _timeoutChange = v;
                        _scheduleSave();
                      });
                  },
                ),
              ],
            ),
          ],
        ],
        const SizedBox(height: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  AppLocalizations.of(context).ugcGameRulesLabel,
                  style: TextStyle(
                    color: context.colors.textTertiary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${_gameRulesCtrl.text.length}/500',
                  style: TextStyle(
                    color: context.colors.textDisabled,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _gameRulesCtrl,
              maxLength: 500,
              maxLines: 3,
              onChanged: (_) => setState(() {
                _scheduleSave();
              }),
              style: TextStyle(color: context.colors.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).ugcGameRulesHint,
                hintStyle: TextStyle(
                  color: context.colors.border,
                  fontSize: 12,
                ),
                counterText: '',
                filled: true,
                fillColor: context.colors.cardBg,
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
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(context).ugcFreeExtractLimit,
              style: TextStyle(
                color: context.colors.textDisabled,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 게임 개시 후 입장 가능여부
        Row(
          children: [
            Text(
              AppLocalizations.of(context).ugcLateJoinLabel,
              style: TextStyle(
                color: context.colors.textTertiary,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            Switch(
              value: _allowLateJoin,
              onChanged: (v) => setState(() {
                _allowLateJoin = v;
                _scheduleSave();
              }),
              activeColor: context.colors.info,
            ),
            Text(
              _allowLateJoin
                  ? AppLocalizations.of(context).possible
                  : AppLocalizations.of(context).impossible,
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 파티제한
        Row(
          children: [
            Text(
              AppLocalizations.of(context).ugcPartyLimitLabel,
              style: TextStyle(
                color: context.colors.textTertiary,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            DropdownButton<int>(
              value: _partySizeLimit,
              dropdownColor: context.colors.cardBg,
              style: TextStyle(color: context.colors.textPrimary, fontSize: 13),
              underline: const SizedBox(),
              items: [
                DropdownMenuItem(
                  value: 1,
                  child: Text(AppLocalizations.of(context).ugcPartySoloPlay),
                ),
                ...List.generate(
                  4,
                  (i) => DropdownMenuItem(
                    value: i + 2,
                    child: Text(
                      '${i + 2}${AppLocalizations.of(context).ugcPartyMembersSuffix}',
                    ),
                  ),
                ),
              ],
              onChanged: (v) {
                if (v != null)
                  setState(() {
                    _partySizeLimit = v;
                    _scheduleSave();
                  });
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 게임중 파티변경 가능여부
        Row(
          children: [
            Text(
              AppLocalizations.of(context).ugcPartyChangeLabel,
              style: TextStyle(
                color: context.colors.textTertiary,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            Switch(
              value: _allowPartyChange,
              onChanged: (v) => setState(() {
                _allowPartyChange = v;
                _scheduleSave();
              }),
              activeColor: context.colors.info,
            ),
            Text(
              _allowPartyChange
                  ? AppLocalizations.of(context).possible
                  : AppLocalizations.of(context).impossible,
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 개별 활동 허용 (party_size_limit >= 2 시 활성)
        Opacity(
          opacity: _partySizeLimit >= 2 ? 1.0 : 0.35,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.of(
                            context,
                          ).ugcIndividualActivityLabel,
                          style: TextStyle(
                            color: context.colors.textTertiary,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          AppLocalizations.of(
                            context,
                          ).ugcIndividualActivityDesc,
                          style: TextStyle(
                            color: context.colors.textDisabled,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _individualActivityAllowed,
                    onChanged: _partySizeLimit >= 2
                        ? (v) => setState(() {
                            _individualActivityAllowed = v;
                            if (!v) _tempSoloAllowed = false;
                            _scheduleSave();
                          })
                        : null,
                    activeColor: context.colors.info,
                  ),
                  Text(
                    _individualActivityAllowed
                        ? AppLocalizations.of(context).possible
                        : AppLocalizations.of(context).impossible,
                    style: TextStyle(
                      color: context.colors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              // 일시 솔로 전환 허용 (individual_activity_allowed = true 시 활성)
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 8),
                child: Opacity(
                  opacity: _individualActivityAllowed ? 1.0 : 0.35,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppLocalizations.of(context).ugcTempSoloLabel,
                              style: TextStyle(
                                color: context.colors.textTertiary,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              AppLocalizations.of(context).ugcTempSoloDesc,
                              style: TextStyle(
                                color: context.colors.textDisabled,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _tempSoloAllowed,
                        onChanged: _individualActivityAllowed
                            ? (v) => setState(() {
                                _tempSoloAllowed = v;
                                _scheduleSave();
                              })
                            : null,
                        activeColor: context.colors.info,
                      ),
                      Text(
                        _tempSoloAllowed
                            ? AppLocalizations.of(context).possible
                            : AppLocalizations.of(context).impossible,
                        style: TextStyle(
                          color: context.colors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 캐릭터 선택방식
        Row(
          children: [
            Text(
              AppLocalizations.of(context).ugcCharacterSelectionLabel,
              style: TextStyle(
                color: context.colors.textTertiary,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'player',
                  label: Text(
                    AppLocalizations.of(context).ugcCharacterSelectionPlayer,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                ButtonSegment(
                  value: 'random',
                  label: Text(
                    AppLocalizations.of(context).ugcCharacterSelectionRandom,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
              selected: {_characterSelection},
              onSelectionChanged: (s) => setState(() {
                _characterSelection = s.first;
                _scheduleSave();
              }),
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 닉네임 공개 여부
        Row(
          children: [
            Text(
              AppLocalizations.of(context).ugcCharacterPublicLabel,
              style: TextStyle(
                color: context.colors.textTertiary,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            Switch(
              value: _characterSelectionPublic,
              onChanged: (v) => setState(() {
                _characterSelectionPublic = v;
                _scheduleSave();
              }),
              activeThumbColor: context.colors.info,
            ),
            Text(
              _characterSelectionPublic
                  ? AppLocalizations.of(context).public
                  : AppLocalizations.of(context).private,
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final maxChars = user.maxCharacters;
    final contextLen = _contextCtrl.text.trim().length;
    final synopsisLen = _synopsisCtrl.text.trim().length;
    final isEditing = widget.contentId != null;
    final evalInCooldown =
        _nextEvaluationAt != null && _nextEvaluationAt!.isAfter(DateTime.now());
    final evalPassed =
        _evalResult != null &&
        (_evalResult!['total'] as int? ?? 0) >= 60 &&
        _isAppropriate != false;

    void scrollTo(GlobalKey key) {
      final ctx = key.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    }

    Widget _buildFloatingIndex() {
      final l10n = AppLocalizations.of(context);
      return Positioned(
        top: 8,
        right: 8,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _FloatingIndexButton(
              icon: Icons.menu,
              label: 'Menu',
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
                      children: [
                        const SizedBox(height: 6),
                        _FloatingIndexButton(
                          icon: Icons.vertical_align_top,
                          label: l10n.ugcFloatingTop,
                          onTap: () => _scrollController.animateTo(
                            0,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _FloatingIndexButton(
                          icon: Icons.person,
                          label: l10n.ugcFloatingCharacters,
                          onTap: () => scrollTo(_keyCharacters),
                        ),
                        const SizedBox(height: 6),
                        _FloatingIndexButton(
                          icon: Icons.people,
                          label: l10n.ugcFloatingRelations,
                          onTap: () => scrollTo(_keyRelationships),
                        ),
                        const SizedBox(height: 6),
                        _FloatingIndexButton(
                          icon: Icons.event_note,
                          label: l10n.ugcFloatingEvents,
                          onTap: () => scrollTo(_keyEvents),
                        ),
                        const SizedBox(height: 6),
                        _FloatingIndexButton(
                          icon: Icons.star,
                          label: l10n.ugcFloatingRegister,
                          onTap: () => scrollTo(_keyEval),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    }

    Widget _buildFloatingBgmControl() {
      final audio = ref.read(audioManagerProvider);
      return StreamBuilder<PlayerState>(
        stream: audio.bgmPlayer.playerStateStream,
        builder: (context, snapshot) {
          final state = snapshot.data;
          if (state == null || state.processingState == ProcessingState.idle) {
            return const SizedBox.shrink();
          }
          return Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: BgmPreviewFloatingBar(audioManager: audio),
          );
        },
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (didPop) return;
        if (_isPaidExtracting) {
          final action = await _confirmLeaveDuringExtraction();
          if (action == null) return;
          if (action == 'cancel' && _contentId != null) {
            unawaited(
              apiClient.cancelExtraction(_contentId!).catchError((_) {}),
            );
          }
          // action == 'background': 아무것도 하지 않고 나간다 — 추출은 서버에서
          // 계속 진행되며, 완료되면 creation hub의 is_extracting 표시가 해제된다.
          if (context.mounted) Navigator.of(context).pop();
          return;
        }
        if (_hasChanges) {
          final action = await _confirmDiscardOrRestore();
          if (action == null) return;
          if (action == 'restore' && _hasEntrySnapshot && _contentId != null) {
            final cid = _contentId!;
            unawaited(() async {
              try {
                await apiClient.restoreContentSnapshot(cid);
              } catch (_) {}
            }());
          } else if (action == 'leave') {
            unawaited(_saveBeforeLeave());
          }
        }
        if (context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            isEditing
                ? AppLocalizations.of(context).ugcAppbarTitleEdit
                : AppLocalizations.of(context).ugcAppbarTitleNew,
          ),
          backgroundColor: context.colors.appBarBg,
          actions: [
            if (_isRegistrationLocked) ...[
              IconButton(
                icon: Icon(Icons.edit_outlined, color: context.colors.info),
                tooltip: AppLocalizations.of(context).ugcUnlockEditTooltip,
                onPressed: (_isLoading || _entryExtractionLocked)
                    ? null
                    : _confirmUnlockEdit,
              ),
            ] else if (_isPublished && _hasChanges) ...[
              IconButton(
                icon: Icon(Icons.save_outlined, color: context.colors.warning),
                tooltip: AppLocalizations.of(context).ugcSavePublishedTooltip,
                onPressed: (_isLoading || _entryExtractionLocked)
                    ? null
                    : _savePublishedAsDraft,
              ),
            ] else if (!_isPublished) ...[
              IconButton(
                icon: Icon(Icons.save_outlined, color: context.colors.info),
                tooltip: AppLocalizations.of(context).ugcSaveTooltip,
                onPressed: (_isLoading || _entryExtractionLocked)
                    ? null
                    : _saveDraftToApi,
              ),
            ],
            if (_contentId != null)
              IconButton(
                icon: Icon(Icons.delete_outline, color: context.colors.error),
                tooltip: AppLocalizations.of(context).ugcDeleteTooltip,
                onPressed: (_isLoading || _entryExtractionLocked)
                    ? null
                    : _confirmDeleteContent,
              ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  AbsorbPointer(
                    absorbing: _isMerging,
                    child: Opacity(
                      opacity: _isMerging ? 0.4 : 1.0,
                      child: GestureDetector(
                        onTap: _isRegistrationLocked
                            ? _confirmUnlockEdit
                            : null,
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AbsorbPointer(
                                absorbing: _isRegistrationLocked ||
                                    _isLoading ||
                                    _entryExtractionLocked,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                // 2. 기본 정보
                                ..._buildBasicInfoFields(
                                  synopsisLen: synopsisLen,
                                ),
                                const SizedBox(height: 16),
                                // 3. 커버 이미지 및 메인 BGM
                                ..._buildCoverImageAndBgmFields(),
                                const SizedBox(height: 16),
                                // 4. 에피소드 / 씬 구성
                                ..._buildEpisodeGenerationFields(),
                                const SizedBox(height: 16),
                                // 5. 원본 텍스트 및 AI 구조 추출
                                _buildContextSection(
                                  contextLen: contextLen,
                                  contextMaxLength: user.contextMaxLength,
                                ),
                                ..._buildStructureExtractionFields(),
                                  ],
                                ),
                              ),
                              // What if·속편은 등록 잠금과 무관하게 사용 가능
                              // (등록된 콘텐츠면 복제본에서 진행).
                              // 초안/저장 상태에서는 아직 등록 전이므로 섹션 자체를 숨긴다.
                              if (_contentStatus != 'draft' &&
                                  _contentStatus != 'saved')
                                AbsorbPointer(
                                  absorbing:
                                      _isLoading || _entryExtractionLocked,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ..._buildWhatIfSequelFields(),
                                    ],
                                  ),
                                ),
                              AbsorbPointer(
                                absorbing: _isRegistrationLocked ||
                                    _isLoading ||
                                    _entryExtractionLocked,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                ..._buildGameSettingsFields(),
                                const SizedBox(height: 24),

                                // 캐릭터 섹션
                                SizedBox(key: _keyCharacters),
                                _buildSectionHeader(
                                  context,
                                  AppLocalizations.of(
                                    context,
                                  ).ugcCharactersSection,
                                  '${_characters.length}/$maxChars${AppLocalizations.of(context).ugcPlayersSuffix}',
                                  _characters.length < maxChars
                                      ? () => setState(
                                          () => _characters.add(
                                            _CharacterInput()
                                              ..expandedFields.addAll([
                                                'personality',
                                                'speechStyle',
                                              ]),
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(height: 8),
                                ListView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _characters.length,
                                  itemBuilder: (ctx, i) =>
                                      _buildCharacterCard(i),
                                ),

                                const SizedBox(height: 24),

                                // 인물관계 섹션
                                SizedBox(key: _keyRelationships),
                                _buildSectionHeader(
                                  context,
                                  AppLocalizations.of(
                                    context,
                                  ).ugcRelationshipsSection,
                                  '${_relationships.length}${AppLocalizations.of(context).ugcCountSuffix}',
                                  () => setState(
                                    () => _relationships.add(
                                      _RelationshipInput(),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ..._relationships.asMap().entries.map(
                                  (e) => _buildRelationshipCard(e.key),
                                ),

                                const SizedBox(height: 24),

                                // 사건 섹션
                                SizedBox(key: _keyEvents),
                                _buildSectionHeader(
                                  context,
                                  AppLocalizations.of(context).ugcEventsSection,
                                  '${_events.length}${AppLocalizations.of(context).ugcCountSuffix}',
                                  () => setState(
                                    () => _events.add(
                                      _EventInput()
                                        ..expandedFields.addAll([
                                          'description',
                                          'summary',
                                        ]),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ..._events.asMap().entries.map(
                          (e) => _buildEventCard(e.key),
                                ),

                                const SizedBox(height: 24),

                                const SizedBox(height: 32),
                                SizedBox(key: _keyEval),
                                if (_contentStatus != 'registered') ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SizedBox(
                                          height: 50,
                                          child: ElevatedButton(
                                            onPressed:
                                                (_isLoading || evalInCooldown)
                                                ? null
                                                : _requestEvaluation,
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: context
                                                  .colors
                                                  .accent
                                                  .withOpacity(0.6),
                                            ),
                                            child: Text(
                                              evalInCooldown
                                                  ? _formatNextEvalTime(
                                                      _nextEvaluationAt!,
                                                    )
                                                  : AppLocalizations.of(
                                                      context,
                                                    ).ugcEvalButton,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                color:
                                                    context.colors.textPrimary,
                                                fontWeight: FontWeight.bold,
                                                fontSize: evalInCooldown
                                                    ? 13
                                                    : 16,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: SizedBox(
                                          height: 50,
                                          child: ElevatedButton(
                                            onPressed: (evalPassed && !_isLoading)
                                                ? _registerContent
                                                : null,
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  context.colors.accent,
                                            ),
                                            child: _isLoading
                                                ? SizedBox(
                                                    width: 20,
                                                    height: 20,
                                                    child:
                                                        CircularProgressIndicator(
                                                          color: context
                                                              .colors
                                                              .textPrimary,
                                                          strokeWidth: 2,
                                                        ),
                                                  )
                                                : Text(
                                                    AppLocalizations.of(
                                                      context,
                                                    ).ugcEvalRegisterButton,
                                                    style: TextStyle(
                                                      color: context
                                                          .colors
                                                          .textPrimary,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_evalResult != null) ...[
                                    const SizedBox(height: 24),
                                    _buildResultCard(),
                                  ],
                                ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (_isMerging)
                    Center(
                      child: CircularProgressIndicator(
                        color: context.colors.accent,
                      ),
                    ),
                  // 로딩/저장 중 로딩 표시 (상단바) — 두 상태가 동시에 켜져도 중첩되지 않게 하나로 합침
                  if (_isLoading || _isSaving)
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
                  _buildFloatingIndex(),
                  _buildFloatingBgmControl(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onSelectCatalogItem(
    Map<String, dynamic>? item,
    void Function(Map<String, dynamic>?) onConfirm,
  ) async {
    if (item == null) {
      setState(() => onConfirm(null));
      _scheduleSave();
      ref.read(audioManagerProvider).stopBgm(); // 선택 해제 시 미리듣기 정지
      return;
    }
    if (item['owned'] == true) {
      setState(() => onConfirm(item));
      _scheduleSave();
      // 선택 즉시 미리듣기 자동 재생 → 하단 플로팅 바가 자동 노출.
      final url = item['url'] as String?;
      if (url != null && url.isNotEmpty) {
        ref.read(audioManagerProvider).playBgm(url, label: item['name'] as String?);
      }
      return;
    }
    // 미구입 항목 — 구매 팝업
    final shopItemId = item['shop_item_id'] as String?;
    final purchase = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).ugcUnownedItemsTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(
                context,
              ).ugcUnownedItemMsg(item['name'] ?? ''),
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
            if (item['gem_cost'] != null) ...[
              const SizedBox(height: 8),
              Text(
                '${AppLocalizations.of(context).ugcUnownedItemPriceLabel} ${item['gem_cost']}',
                style: TextStyle(color: context.colors.info, fontSize: 13),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          if (shopItemId != null)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: context.colors.info,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                AppLocalizations.of(context).ugcUnownedItemPurchase,
                style: TextStyle(color: context.colors.appBarBg),
              ),
            ),
        ],
      ),
    );
    if (purchase == true && shopItemId != null && mounted) {
      try {
        await apiClient.purchaseShopItem(shopItemId);
        if (!mounted) return;
        ref.invalidate(userProvider);
        final updatedItem = {...item, 'owned': true};
        setState(() {
          final idx = _audioCatalog.indexWhere(
            (i) => i['item_id'] == item['item_id'],
          );
          if (idx >= 0) _audioCatalog[idx] = updatedItem;
          onConfirm(updatedItem);
        });
        _scheduleSave();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).ugcUnownedItemPurchaseSuccess,
            ),
            backgroundColor: context.colors.success,
          ),
        );
      } on DioException catch (e) {
        if (!mounted) return;
        _showApiError(e, AppLocalizations.of(context).ugcUnownedItemPurchaseError);
      }
    }
  }

  Widget _buildBgmDropdown(
    Map<String, dynamic>? selected,
    void Function(Map<String, dynamic>?) onSelect,
  ) {
    final currentUrl = selected?['url'] as String?;
    return DropdownButton<String?>(
      value: currentUrl,
      isExpanded: true,
      dropdownColor: context.colors.cardBgElevated,
      style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
      underline: const SizedBox(),
      hint: Text(
        AppLocalizations.of(context).ugcBgmNone,
        style: TextStyle(color: context.colors.textDisabled, fontSize: 13),
      ),
      items: [
        DropdownMenuItem<String?>(
          value: null,
          child: Text(AppLocalizations.of(context).ugcBgmNone),
        ),
        if (currentUrl != null && currentUrl.isNotEmpty && !_audioCatalog.any((i) => i['url'] == currentUrl))
          DropdownMenuItem<String?>(
            value: currentUrl,
            child: Text(AppLocalizations.of(context).ugcBgmAiGenerated, style: TextStyle(color: context.colors.accent)),
          ),
        for (final item in _audioCatalog)
          DropdownMenuItem<String?>(
            value: item['url'] as String?,
            child: Row(
              children: [
                if (item['owned'] != true)
                  Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(
                      Icons.lock_outline,
                      size: 12,
                      color: context.colors.warning,
                    ),
                  ),
                Expanded(
                  child: Text(
                    item['name'] as String? ?? '',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: item['owned'] == true
                          ? context.colors.textSecondary
                          : context.colors.textDisabled,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
      onChanged: (selectedUrl) {
        final item = selectedUrl == null
            ? null
            : _audioCatalog.firstWhere(
                (i) => i['url'] == selectedUrl,
                orElse: () => <String, dynamic>{'url': selectedUrl, 'owned': true},
              );
        _onSelectCatalogItem(item?.isEmpty == true ? null : item, onSelect);
      },
    );
  }



  Widget _buildRelationshipCard(int i) {
    final r = _relationships[i];
    final subjectLabel = r.charA.isNotEmpty ? r.charA : '?';
    final targetLabel = r.charB.isNotEmpty ? r.charB : '?';
    final charNames = _characters
        .map((c) => c.name.trim())
        .where((n) => n.isNotEmpty)
        .toList();

    Widget relCharDropdown({
      required String value,
      required String hintLabel,
      required Color color,
      required ValueChanged<String?> onChanged,
    }) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: DropdownButton<String>(
        value: charNames.contains(value) ? value : null,
        hint: Text(
          hintLabel,
          style: TextStyle(
            color: context.colors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        dropdownColor: context.colors.cardBgElevated,
        style: TextStyle(
          color: context.colors.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
        underline: const SizedBox(),
        isDense: true,
        items: charNames
            .map((n) => DropdownMenuItem(value: n, child: Text(n)))
            .toList(),
        onChanged: (v) {
          if (v == null) return;
          setState(() => onChanged(v));
          _scheduleSave();
        },
      ),
    );

    return Card(
      key: ObjectKey(r),
      color: context.colors.cardBg,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 방향 표시 헤더
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: relCharDropdown(
                          value: r.charA,
                          hintLabel: subjectLabel,
                          color: context.colors.accent,
                          onChanged: (v) {
                            r.charA = v ?? '';
                          },
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.arrow_forward,
                          color: context.colors.textDisabled,
                          size: 14,
                        ),
                      ),
                      Flexible(
                        child: relCharDropdown(
                          value: r.charB,
                          hintLabel: targetLabel,
                          color: context.colors.info,
                          onChanged: (v) {
                            r.charB = v ?? '';
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: context.colors.error,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _relationships.removeAt(i)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildRelationshipSlider(
              label: AppLocalizations.of(context).ugcRelationshipAffection,
              value: r.affection,
              activeColor: context.colors.accent,
              onChanged: (v) => setState(() => r.affection = v),
            ),
            _buildRelationshipSlider(
              label: AppLocalizations.of(context).ugcRelationshipHostility,
              value: r.hostility,
              activeColor: context.colors.error,
              onChanged: (v) => setState(() => r.hostility = v),
            ),
            _buildRelationshipSlider(
              label: AppLocalizations.of(context).ugcRelationshipTrust,
              value: r.trust,
              activeColor: context.colors.info,
              onChanged: (v) => setState(() => r.trust = v),
            ),
            _buildRelationshipSlider(
              label: AppLocalizations.of(context).ugcRelationshipFear,
              value: r.fear,
              activeColor: context.colors.warning,
              onChanged: (v) => setState(() => r.fear = v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRelationshipSlider({
    required String label,
    required int value,
    required Color activeColor,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 100,
            divisions: 10,
            activeColor: activeColor,
            label: '$value',
            onChanged: (v) {
              onChanged(v.round());
              _scheduleSave();
            },
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(
            '$value',
            textAlign: TextAlign.right,
            style: TextStyle(color: context.colors.textSecondary, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildEventCard(int i) {
    final ev = _events[i];

    bool isActive(String key) =>
        _getEventField(ev, key).isNotEmpty || ev.expandedFields.contains(key);

    Widget optEvtField((String, String, String) f) {
      final l10n = AppLocalizations.of(context);
      if (!isActive(f.$1)) return const SizedBox.shrink();
      return Padding(
        key: ValueKey('ef_${i}_${f.$1}'),
        padding: const EdgeInsets.only(top: 8),
        child: _buildInlineField(
          context,
          onSchedule: _scheduleSave,
          label: l10n.eventFieldLabel(f.$1),
          hint: l10n.eventFieldHint(f.$1),
          initialValue: _getEventField(ev, f.$1),
          onChanged: (v) => _setEventField(ev, f.$1, v),
          onDelete: () => setState(() {
            _setEventField(ev, f.$1, '');
            ev.expandedFields.remove(f.$1);
            _scheduleSave();
          }),
        ),
      );
    }

    final inactiveEvtFields = _kEventOptionalFields
        .where((f) => !isActive(f.$1))
        .toList();

    return Card(
      key: ObjectKey(ev),
      color: context.colors.cardBg,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildInlineField(
                    context,
                    onSchedule: _scheduleSave,
                    label: AppLocalizations.of(context).ugcEventNameLabel,
                    hint: AppLocalizations.of(context).ugcEventNameHint,
                    initialValue: ev.name,
                    onChanged: (v) => ev.name = v,
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: context.colors.error,
                    size: 18,
                  ),
                  onPressed: () => setState(() => _events.removeAt(i)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            // 선택 필드 (설명, 요약)
            for (final f in _kEventOptionalFields) optEvtField(f),
            if (inactiveEvtFields.isNotEmpty) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: PopupMenuButton<String>(
                  tooltip: '',
                  position: PopupMenuPosition.under,
                  color: context.colors.cardBgElevated,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 14, color: context.colors.border),
                        const SizedBox(width: 4),
                        Text(
                          AppLocalizations.of(context).ugcAddFieldButton,
                          style: TextStyle(
                            color: context.colors.textDisabled,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  onSelected: (key) =>
                      setState(() => ev.expandedFields.add(key)),
                  itemBuilder: (ctx) => inactiveEvtFields
                      .map(
                        (f) => PopupMenuItem<String>(
                          value: f.$1,
                          child: Text(
                            AppLocalizations.of(context).eventFieldLabel(f.$1),
                            style: TextStyle(
                              color: context.colors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            if (ev.stageRange.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(
                      AppLocalizations.of(context).ugcEventStageRange,
                      style: TextStyle(
                        color: context.colors.textTertiary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Chip(
                    label: Text(
                      ev.stageRange
                          .map(
                            (s) =>
                                AppLocalizations.of(context).eventStageLabel(s),
                          )
                          .join(' → '),
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    backgroundColor: context.colors.divider,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            _buildTriggersSection(i, ev),
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    AppLocalizations.of(context).ugcEventPriority,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                    ),
                  ),
                ),
                DropdownButton<EventPriority>(
                  value: ev.priority,
                  dropdownColor: context.colors.cardBgElevated,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 13,
                  ),
                  underline: const SizedBox(),
                  items: EventPriority.values
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text('${p.index} ${p.label(AppLocalizations.of(context))}'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() => ev.priority = v!);
                    _scheduleSave();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTriggersSection(int eventIndex, _EventInput ev) {
    final charNames = _characters
        .map((c) => c.name.trim())
        .where((n) => n.isNotEmpty)
        .toList();
    final otherEvents = _events
        .asMap()
        .entries
        .where((e) => e.key != eventIndex && e.value.name.trim().isNotEmpty)
        .toList();

    final statOptions = [
      ('joy', AppLocalizations.of(context).ugcEmotionJoy),
      ('anger', AppLocalizations.of(context).ugcEmotionAnger),
      ('sadness', AppLocalizations.of(context).ugcEmotionSadness),
      ('pleasure', AppLocalizations.of(context).ugcEmotionPleasure),
      ('stamina', AppLocalizations.of(context).ugcStatStamina),
      ('reason', AppLocalizations.of(context).ugcStatReason),
      ('will', AppLocalizations.of(context).ugcStatWill),
      ('injury', AppLocalizations.of(context).ugcStatInjury),
      ('stress', AppLocalizations.of(context).ugcStatStress),
      ('fatigue', AppLocalizations.of(context).ugcStatFatigue),
    ];
    final relationOptions = [
      ('affection', AppLocalizations.of(context).ugcTriggerRelationAffection),
      ('hostility', AppLocalizations.of(context).ugcTriggerRelationHostility),
      ('trust', AppLocalizations.of(context).ugcTriggerRelationTrust),
      ('fear', AppLocalizations.of(context).ugcTriggerRelationFear),
    ];

    final stageItems = EventStage.values
        .map(
          (s) => DropdownMenuItem<int>(
            value: s.index,
            child: Text('${s.index} ${s.label(AppLocalizations.of(context))}'),
          ),
        )
        .toList();

    Widget subHeader(String title, VoidCallback onAdd) => Row(
      children: [
        Text(
          title,
          style: TextStyle(color: context.colors.textDisabled, fontSize: 11),
        ),
        const Spacer(),
        GestureDetector(
          onTap: onAdd,
          child: Icon(
            Icons.add_circle_outline,
            color: context.colors.accent,
            size: 16,
          ),
        ),
      ],
    );

    Widget noCondition() => Padding(
      padding: EdgeInsets.symmetric(vertical: 2),
      child: Text(
        AppLocalizations.of(context).ugcEventTriggersNoCondition,
        style: TextStyle(color: context.colors.border, fontSize: 11),
      ),
    );

    Widget deleteBtn(VoidCallback onDelete) => GestureDetector(
      onTap: onDelete,
      child: Icon(Icons.close, color: context.colors.error, size: 14),
    );

    DropdownButton<String> charDropdown(
      String value,
      ValueChanged<String?> onChanged,
    ) => DropdownButton<String>(
      value: charNames.contains(value) ? value : null,
      hint: Text(
        AppLocalizations.of(context).ugcTriggerCharDropdown,
        style: TextStyle(color: context.colors.border, fontSize: 12),
      ),
      dropdownColor: context.colors.cardBgElevated,
      style: TextStyle(color: context.colors.textSecondary, fontSize: 12),
      underline: const SizedBox(),
      isDense: true,
      items: charNames
          .map((n) => DropdownMenuItem(value: n, child: Text(n)))
          .toList(),
      onChanged: (v) {
        onChanged(v);
        setState(() {});
        _scheduleSave();
      },
    );

    DropdownButton<String> eventDropdown(
      String value,
      ValueChanged<String?> onChanged,
    ) => DropdownButton<String>(
      value: otherEvents.any((e) => e.value.name.trim() == value)
          ? value
          : null,
      hint: Text(
        AppLocalizations.of(context).ugcTriggerEventDropdown,
        style: TextStyle(color: context.colors.border, fontSize: 12),
      ),
      dropdownColor: context.colors.cardBgElevated,
      style: TextStyle(color: context.colors.textSecondary, fontSize: 12),
      underline: const SizedBox(),
      isDense: true,
      items: otherEvents
          .map(
            (e) => DropdownMenuItem(
              value: e.value.name.trim(),
              child: Text(e.value.name.trim()),
            ),
          )
          .toList(),
      onChanged: (v) {
        onChanged(v);
        setState(() {});
        _scheduleSave();
      },
    );

    Widget numField(int? val, String hint, ValueChanged<int?> onChanged) =>
        SizedBox(
          width: 48,
          child: TextFormField(
            initialValue: val?.toString() ?? '',
            style: TextStyle(color: context.colors.textPrimary, fontSize: 12),
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: context.colors.border, fontSize: 11),
              filled: true,
              fillColor: context.colors.inputBg,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 6,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (v) {
              onChanged(v.isEmpty ? null : int.tryParse(v));
              _scheduleSave();
            },
          ),
        );

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(left: 4),
        iconColor: context.colors.textDisabled,
        collapsedIconColor: context.colors.textDisabled,
        collapsedBackgroundColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        title: Text(
          AppLocalizations.of(context).ugcEventTriggersTitle,
          style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
        ),
        children: [
          // 1. event_stages
          subHeader(
            AppLocalizations.of(context).ugcEventTriggersEventStages,
            () => setState(() {
              ev.triggers.eventStages.add(_TriggerEventStage());
              _scheduleSave();
            }),
          ),
          if (ev.triggers.eventStages.isEmpty)
            noCondition()
          else
            ...ev.triggers.eventStages.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: eventDropdown(item.eventName, (v) {
                        item.eventName = v ?? '';
                        final match = otherEvents.firstWhere(
                          (e) => e.value.name.trim() == v,
                          orElse: () => MapEntry(-1, _EventInput()),
                        );
                        item.eventId = match.key >= 0 ? 'evt_${match.key}' : '';
                      }),
                    ),
                    const SizedBox(width: 4),
                    DropdownButton<int>(
                      value: item.minStage,
                      dropdownColor: context.colors.cardBgElevated,
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 12,
                      ),
                      underline: const SizedBox(),
                      isDense: true,
                      items: stageItems,
                      onChanged: (v) {
                        setState(() => item.minStage = v ?? 0);
                        _scheduleSave();
                      },
                    ),
                    Text(
                      '~',
                      style: TextStyle(
                        color: context.colors.textDisabled,
                        fontSize: 11,
                      ),
                    ),
                    DropdownButton<int>(
                      value: item.maxStage,
                      dropdownColor: context.colors.cardBgElevated,
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 12,
                      ),
                      underline: const SizedBox(),
                      isDense: true,
                      items: stageItems,
                      onChanged: (v) {
                        setState(() => item.maxStage = v ?? 6);
                        _scheduleSave();
                      },
                    ),
                    const SizedBox(width: 4),
                    deleteBtn(
                      () => setState(() {
                        ev.triggers.eventStages.removeAt(idx);
                        _scheduleSave();
                      }),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 6),

          // 2. event_results
          subHeader(
            AppLocalizations.of(context).ugcEventTriggersEventResults,
            () => setState(() {
              ev.triggers.eventResults.add(_TriggerEventResult());
              _scheduleSave();
            }),
          ),
          if (ev.triggers.eventResults.isEmpty)
            noCondition()
          else
            ...ev.triggers.eventResults.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: eventDropdown(item.eventName, (v) {
                            item.eventName = v ?? '';
                            final match = otherEvents.firstWhere(
                              (e) => e.value.name.trim() == v,
                              orElse: () => MapEntry(-1, _EventInput()),
                            );
                            item.eventId = match.key >= 0
                                ? 'evt_${match.key}'
                                : '';
                          }),
                        ),
                        const SizedBox(width: 4),
                        DropdownButton<int>(
                          value: item.stage,
                          dropdownColor: context.colors.cardBgElevated,
                          style: TextStyle(
                            color: context.colors.textSecondary,
                            fontSize: 12,
                          ),
                          underline: const SizedBox(),
                          isDense: true,
                          items: stageItems,
                          onChanged: (v) {
                            setState(() => item.stage = v ?? 0);
                            _scheduleSave();
                          },
                        ),
                        const SizedBox(width: 4),
                        deleteBtn(
                          () => setState(() {
                            ev.triggers.eventResults.removeAt(idx);
                            _scheduleSave();
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    TextFormField(
                      initialValue: item.result,
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: 12,
                      ),
                      maxLength: 200,
                      maxLines: 1,
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(
                          context,
                        ).ugcTriggerResultHint,
                        hintStyle: TextStyle(
                          color: context.colors.border,
                          fontSize: 11,
                        ),
                        filled: true,
                        fillColor: context.colors.inputBg,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(6)),
                          borderSide: BorderSide.none,
                        ),
                        counterText: '',
                      ),
                      onChanged: (v) {
                        item.result = v;
                        _scheduleSave();
                      },
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 6),

          // 3. character_states
          subHeader(
            AppLocalizations.of(context).ugcEventTriggersCharStates,
            () => setState(() {
              ev.triggers.characterStates.add(_TriggerCharacterState());
              _scheduleSave();
            }),
          ),
          if (ev.triggers.characterStates.isEmpty)
            noCondition()
          else
            ...ev.triggers.characterStates.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    charDropdown(
                      item.characterName,
                      (v) => item.characterName = v ?? '',
                    ),
                    const SizedBox(width: 4),
                    DropdownButton<String>(
                      value: item.stat,
                      dropdownColor: context.colors.cardBgElevated,
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 12,
                      ),
                      underline: const SizedBox(),
                      isDense: true,
                      items:
                          [
                                ...statOptions,
                                if (!statOptions.any((s) => s.$1 == item.stat))
                                  (item.stat, item.stat),
                              ]
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.$1,
                                  child: Text(s.$2),
                                ),
                              )
                              .toList(),
                      onChanged: (v) {
                        setState(() => item.stat = v ?? 'joy');
                        _scheduleSave();
                      },
                    ),
                    const SizedBox(width: 4),
                    numField(
                      item.minValue,
                      AppLocalizations.of(context).ugcTriggerMinLabel,
                      (v) => setState(() => item.minValue = v),
                    ),
                    const SizedBox(width: 2),
                    numField(
                      item.maxValue,
                      AppLocalizations.of(context).ugcTriggerMaxLabel,
                      (v) => setState(() => item.maxValue = v),
                    ),
                    const SizedBox(width: 4),
                    deleteBtn(
                      () => setState(() {
                        ev.triggers.characterStates.removeAt(idx);
                        _scheduleSave();
                      }),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 6),

          // 4. character_relations
          subHeader(
            AppLocalizations.of(context).ugcEventTriggersCharRelations,
            () => setState(() {
              ev.triggers.characterRelations.add(_TriggerCharacterRelation());
              _scheduleSave();
            }),
          ),
          if (ev.triggers.characterRelations.isEmpty)
            noCondition()
          else
            ...ev.triggers.characterRelations.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    charDropdown(item.charA, (v) => item.charA = v ?? ''),
                    const SizedBox(width: 2),
                    charDropdown(item.charB, (v) => item.charB = v ?? ''),
                    const SizedBox(width: 4),
                    DropdownButton<String>(
                      value: item.relation,
                      dropdownColor: context.colors.cardBgElevated,
                      style: TextStyle(
                        color: context.colors.textSecondary,
                        fontSize: 12,
                      ),
                      underline: const SizedBox(),
                      isDense: true,
                      items:
                          [
                                ...relationOptions,
                                if (!relationOptions.any(
                                  (r) => r.$1 == item.relation,
                                ))
                                  (item.relation, item.relation),
                              ]
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r.$1,
                                  child: Text(r.$2),
                                ),
                              )
                              .toList(),
                      onChanged: (v) {
                        setState(() => item.relation = v ?? 'affection');
                        _scheduleSave();
                      },
                    ),
                    const SizedBox(width: 4),
                    numField(
                      item.minValue,
                      AppLocalizations.of(context).ugcTriggerMinLabel,
                      (v) => setState(() => item.minValue = v),
                    ),
                    const SizedBox(width: 2),
                    numField(
                      item.maxValue,
                      AppLocalizations.of(context).ugcTriggerMaxLabel,
                      (v) => setState(() => item.maxValue = v),
                    ),
                    const SizedBox(width: 4),
                    deleteBtn(
                      () => setState(() {
                        ev.triggers.characterRelations.removeAt(idx);
                        _scheduleSave();
                      }),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 6),

          // 5. character_locations
          subHeader(
            AppLocalizations.of(context).ugcEventTriggersCharLocations,
            () => setState(() {
              ev.triggers.characterLocations.add(_TriggerCharacterLocation());
              _scheduleSave();
            }),
          ),
          if (ev.triggers.characterLocations.isEmpty)
            noCondition()
          else
            ...ev.triggers.characterLocations.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    charDropdown(
                      item.characterName,
                      (v) => item.characterName = v ?? '',
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextFormField(
                        initialValue: item.locationKeyword,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 12,
                        ),
                        decoration: InputDecoration(
                          hintText: AppLocalizations.of(
                            context,
                          ).ugcTriggerLocationHint,
                          hintStyle: TextStyle(
                            color: context.colors.border,
                            fontSize: 11,
                          ),
                          filled: true,
                          fillColor: context.colors.inputBg,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(6)),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (v) {
                          item.locationKeyword = v;
                          _scheduleSave();
                        },
                      ),
                    ),
                    const SizedBox(width: 4),
                    deleteBtn(
                      () => setState(() {
                        ev.triggers.characterLocations.removeAt(idx);
                        _scheduleSave();
                      }),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 6),

          // 6. current_time
          Row(
            children: [
              Text(
                AppLocalizations.of(context).ugcEventTriggersTime,
                style: TextStyle(
                  color: context.colors.textDisabled,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  initialValue: ev.triggers.currentTime,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 12,
                  ),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).ugcTriggerTimeHint,
                    hintStyle: TextStyle(
                      color: context.colors.border,
                      fontSize: 11,
                    ),
                    filled: true,
                    fillColor: context.colors.inputBg,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(6)),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (v) {
                    ev.triggers.currentTime = v;
                    _scheduleSave();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // 7. required_characters / forbidden_characters (trigger)
          if (charNames.isNotEmpty) ...[
            Text(
              AppLocalizations.of(context).ugcEventTriggersRequiredChars,
              style: TextStyle(
                color: context.colors.textDisabled,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 2),
            Wrap(
              spacing: 4,
              children: charNames.map((name) {
                final selected = ev.triggers.requiredCharacters.contains(name);
                return FilterChip(
                  label: Text(name, style: const TextStyle(fontSize: 11)),
                  selected: selected,
                  onSelected: (on) {
                    setState(() {
                      if (on)
                        ev.triggers.requiredCharacters.add(name);
                      else
                        ev.triggers.requiredCharacters.remove(name);
                    });
                    _scheduleSave();
                  },
                  selectedColor: context.colors.success.withOpacity(0.2),
                  backgroundColor: context.colors.cardBgElevated,
                  labelStyle: TextStyle(
                    color: selected
                        ? context.colors.success
                        : context.colors.textTertiary,
                  ),
                  side: BorderSide(
                    color: selected
                        ? context.colors.success
                        : context.colors.border,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(context).ugcEventTriggersForbiddenChars,
              style: TextStyle(
                color: context.colors.textDisabled,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 2),
            Wrap(
              spacing: 4,
              children: charNames.map((name) {
                final selected = ev.triggers.forbiddenCharacters.contains(name);
                return FilterChip(
                  label: Text(name, style: const TextStyle(fontSize: 11)),
                  selected: selected,
                  onSelected: (on) {
                    setState(() {
                      if (on)
                        ev.triggers.forbiddenCharacters.add(name);
                      else
                        ev.triggers.forbiddenCharacters.remove(name);
                    });
                    _scheduleSave();
                  },
                  selectedColor: context.colors.error.withOpacity(0.2),
                  backgroundColor: context.colors.cardBgElevated,
                  labelStyle: TextStyle(
                    color: selected
                        ? context.colors.error
                        : context.colors.textTertiary,
                  ),
                  side: BorderSide(
                    color: selected
                        ? context.colors.error
                        : context.colors.border,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  // ── 캐릭터 필드 get/set 헬퍼 ─────────────────────────────────────────────────
  String _getCharField(_CharacterInput c, String key) {
    switch (key) {
      case 'intro':
        return c.intro;
      case 'race':
        return c.race;
      case 'personality':
        return c.personality;
      case 'speechStyle':
        return c.speechStyle;
      case 'appearance':
        return c.appearance;
      case 'face':
        return c.face;
      case 'bodyType':
        return c.bodyType;
      case 'skinTone':
        return c.skinTone;
      case 'atmosphere':
        return c.atmosphere;
      case 'job':
        return c.job;
      case 'secret':
        return c.secret;
      case 'hidden':
        return c.hidden;
      case 'forbidden':
        return c.forbidden;
      case 'talent':
        return c.talent;
      case 'background':
        return c.background;
      case 'goals':
        return c.goals;
      case 'plans':
        return c.plans;
      case 'values':
        return c.values;
      case 'restrictions':
        return c.restrictions;
      case 'desires':
        return c.desires;
      case 'abilities':
        return c.abilities;
      case 'trauma':
        return c.trauma;
      default:
        return '';
    }
  }

  void _setCharField(_CharacterInput c, String key, String value) {
    switch (key) {
      case 'intro':
        c.intro = value;
        break;
      case 'race':
        c.race = value;
        break;
      case 'personality':
        c.personality = value;
        break;
      case 'speechStyle':
        c.speechStyle = value;
        break;
      case 'appearance':
        c.appearance = value;
        break;
      case 'face':
        c.face = value;
        break;
      case 'bodyType':
        c.bodyType = value;
        break;
      case 'skinTone':
        c.skinTone = value;
        break;
      case 'atmosphere':
        c.atmosphere = value;
        break;
      case 'job':
        c.job = value;
        break;
      case 'secret':
        c.secret = value;
        break;
      case 'hidden':
        c.hidden = value;
        break;
      case 'forbidden':
        c.forbidden = value;
        break;
      case 'talent':
        c.talent = value;
        break;
      case 'background':
        c.background = value;
        break;
      case 'goals':
        c.goals = value;
        break;
      case 'plans':
        c.plans = value;
        break;
      case 'values':
        c.values = value;
        break;
      case 'restrictions':
        c.restrictions = value;
        break;
      case 'desires':
        c.desires = value;
        break;
      case 'abilities':
        c.abilities = value;
        break;
      case 'trauma':
        c.trauma = value;
        break;
    }
  }

  String _getEventField(_EventInput ev, String key) {
    switch (key) {
      case 'description':
        return ev.description;
      case 'summary':
        return ev.summary;
      default:
        return '';
    }
  }

  void _setEventField(_EventInput ev, String key, String value) {
    switch (key) {
      case 'description':
        ev.description = value;
        break;
      case 'summary':
        ev.summary = value;
        break;
    }
  }

  Future<void> _confirmDeleteTitle(_CharacterInput c, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        content: Text(
          AppLocalizations.of(context).ugcDeleteTitleConfirm(c.name, title),
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).delete,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      setState(() => c.titles.remove(title));
      _scheduleSave();
    }
  }

  Widget _buildCharacterCard(int i) {
    final c = _characters[i];

    bool isActive(String key) =>
        _getCharField(c, key).isNotEmpty || c.expandedFields.contains(key);

    Widget optField((String, String, String) f) {
      final l10n = AppLocalizations.of(context);
      if (!isActive(f.$1)) return const SizedBox.shrink();
      return Padding(
        key: ValueKey('cf_${i}_${f.$1}'),
        padding: const EdgeInsets.only(top: 8),
        child: _buildInlineField(
          context,
          onSchedule: _scheduleSave,
          label: l10n.charFieldLabel(f.$1),
          hint: l10n.charFieldHint(f.$1),
          initialValue: _getCharField(c, f.$1),
          onChanged: (v) => _setCharField(c, f.$1, v),
          onDelete: () => setState(() {
            _setCharField(c, f.$1, '');
            c.expandedFields.remove(f.$1);
            _scheduleSave();
          }),
        ),
      );
    }

    final inactiveFields = [
      ..._kCharStaticFields,
      ..._kCharBehavioralFields,
    ].where((f) => !isActive(f.$1)).toList();

    return Card(
      key: ObjectKey(c),
      color: context.colors.cardBg,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  c.name.trim().isEmpty
                      ? AppLocalizations.of(context).ugcCharDefaultName((i + 1).toString())
                      : c.name.trim(),
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                // 종족 라벨 (인간이 아닌 경우만 표시)
                if (_normalizeRace(c.race).isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: context.colors.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _normalizeRace(c.race),
                      style: TextStyle(
                        color: context.colors.accent,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                if (_characters.length > 1)
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert,
                      color: context.colors.textTertiary,
                      size: 20,
                    ),
                    color: context.colors.cardBgElevated,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onSelected: (action) {
                      if (action == 'delete') {
                        _deleteCharacter(i);
                      } else if (action == 'merge') {
                        _mergeCharacter(i);
                      }
                    },
                    itemBuilder: (_) => [
                      if (c.characterId != null &&
                          c.characterId!.isNotEmpty &&
                          _characters.any(
                            (other) =>
                                other != c &&
                                other.characterId != null &&
                                other.characterId!.isNotEmpty,
                          ))
                        PopupMenuItem(
                          value: 'merge',
                          child: Row(
                            children: [
                              Icon(
                                Icons.merge_type,
                                size: 18,
                                color: context.colors.info,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppLocalizations.of(context).ugcCharMergeAction,
                                style: TextStyle(
                                  color: context.colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: context.colors.error,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppLocalizations.of(context).ugcCharDeleteAction,
                              style: TextStyle(color: context.colors.error),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.view_in_ar),
              label: Text(AppLocalizations.of(context).model3d('title')),
              onPressed: _isLoading || _contentId == null || c.characterId == null ? null : () {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => CharacterModel3DScreen(
                  contentId: _contentId!, characterId: c.characterId!, characterName: c.name,
                )));
              },
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: _isLoading
                      ? null
                      : () => _openMediaLibraryForCharacter(i),
                  child: Container(
                    width: 72,
                    height: 96,
                    decoration: BoxDecoration(
                      color: context.colors.inputBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (c.imageUrl != null && c.imageUrl!.isNotEmpty)
                            ? context.colors.info.withOpacity(0.4)
                            : context.colors.divider,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: c.imageUrl == null || c.imageUrl!.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person,
                                  color: context.colors.border,
                                  size: 32,
                                ),
                                SizedBox(height: 4),
                                Icon(
                                  Icons.add_circle_outline,
                                  color: context.colors.border,
                                  size: 14,
                                ),
                              ],
                            ),
                          )
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedNetworkImage(
                                imageUrl: c.imageUrl!,
                                cacheKey:
                                    '${c.characterId}_${c.imageUrl.hashCode}',
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => Icon(
                                  Icons.broken_image,
                                  color: context.colors.border,
                                  size: 36,
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  color: context.colors.scaffoldBg.withValues(
                                    alpha: 0.45,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: Icon(
                                    Icons.edit,
                                    color: context.colors.textSecondary,
                                    size: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _isLoading
                      ? null
                      : () => _openMediaLibraryForCharacter(i, isCloseup: true),
                  child: Container(
                    width: 72,
                    height: 96,
                    decoration: BoxDecoration(
                      color: context.colors.inputBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color:
                            (c.closeupImageUrl != null &&
                                c.closeupImageUrl!.isNotEmpty)
                            ? context.colors.info.withOpacity(0.4)
                            : context.colors.divider,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: c.closeupImageUrl == null || c.closeupImageUrl!.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.crop_free,
                                  color: context.colors.border,
                                  size: 28,
                                ),
                                const SizedBox(height: 4),
                                Icon(
                                  Icons.add_circle_outline,
                                  color: context.colors.border,
                                  size: 14,
                                ),
                              ],
                            ),
                          )
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              CachedNetworkImage(
                                imageUrl: c.closeupImageUrl!,
                                cacheKey:
                                    '${c.characterId}_closeup_${c.closeupImageUrl.hashCode}',
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => Icon(
                                  Icons.broken_image,
                                  color: context.colors.border,
                                  size: 36,
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  color: context.colors.scaffoldBg.withValues(
                                    alpha: 0.45,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: Icon(
                                    Icons.edit,
                                    color: context.colors.textSecondary,
                                    size: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            (_isLoading ||
                                _generatingCharacterIndices.contains(i) ||
                                _generatingCloseupIndices.contains(i))
                            ? null
                            : () => _openImageGen(i),
                        icon: Icon(
                          Icons.auto_awesome,
                          color: context.colors.info,
                          size: 16,
                        ),
                        label: Text(
                          c.imageUrl == null || c.imageUrl!.isEmpty
                              ? AppLocalizations.of(
                                  context,
                                ).ugcCharImageGenButtonNew
                              : AppLocalizations.of(
                                  context,
                                ).ugcCharImageGenButtonRegen,
                          style: TextStyle(
                            color: context.colors.info,
                            fontSize: 12,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: context.colors.info),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                        ),
                      ),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed:
                            (_isLoading ||
                                _generatingCharacterIndices.contains(i) ||
                                _generatingCloseupIndices.contains(i) ||
                                c.imageUrl == null ||
                                c.imageUrl!.isEmpty)
                            ? null
                            : () => _openCloseupImageGen(i),
                        icon: Icon(
                          Icons.crop_free,
                          color: context.colors.info,
                          size: 16,
                        ),
                        label: Text(
                          c.closeupImageUrl == null ||
                                  c.closeupImageUrl!.isEmpty
                              ? AppLocalizations.of(
                                  context,
                                ).ugcCharCloseupGenButtonNew
                              : AppLocalizations.of(
                                  context,
                                ).ugcCharCloseupGenButtonRegen,
                          style: TextStyle(
                            color: context.colors.info,
                            fontSize: 12,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: context.colors.info),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
                        ),
                      ),
                      if (_maxPlayers == 1) ...[
                        const SizedBox(height: 8),
                        GestureDetector(
                          // Row 내부의 투명한 빈 공간을 눌러도 터치가 완벽하게 인식되도록 설정
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (!c.isProtagonist) {
                              setState(() {
                                // 모든 캐릭터의 주인공 플래그를 해제하고 현재 캐릭터만 지정
                                for (final ch in _characters) {
                                  ch.isProtagonist = false;
                                }
                                c.isProtagonist = true;
                              });
                              _scheduleSave();
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 체크박스가 자체적으로 터치 이벤트를 먹어버리는 현상을 방지
                              IgnorePointer(
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: Checkbox(
                                    value: c.isProtagonist,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    activeColor: context.colors.accent,
                                    side: BorderSide(
                                      color: context.colors.textDisabled,
                                    ),
                                    onChanged: (_) {},
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                AppLocalizations.of(context).ugcCharProtagonistLabel,
                                style: TextStyle(
                                  color: context.colors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                setState(() {
                                  c.isPlayable = !c.isPlayable;
                                });
                                _scheduleSave();
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IgnorePointer(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: Checkbox(
                                        value: c.isPlayable,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        activeColor: context.colors.info,
                                        side: BorderSide(
                                          color: context.colors.textDisabled,
                                        ),
                                        onChanged: (_) {},
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppLocalizations.of(
                                      context,
                                    ).ugcPlayableLabel,
                                    style: TextStyle(
                                      color: context.colors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                setState(() {
                                  c.requiredAppearance = !c.requiredAppearance;
                                });
                                _scheduleSave();
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IgnorePointer(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: Checkbox(
                                        value: c.requiredAppearance,
                                        materialTapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        activeColor: context.colors.warning,
                                        side: BorderSide(
                                          color: context.colors.textDisabled,
                                        ),
                                        onChanged: (_) {},
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppLocalizations.of(
                                      context,
                                    ).ugcRequiredAppearanceLabel,
                                    style: TextStyle(
                                      color: context.colors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // ── 필수 필드 ──
            _buildInlineField(
              context,
              onSchedule: _scheduleSave,
              label: '${AppLocalizations.of(context).ugcCharNameHint} *',
              hint: AppLocalizations.of(context).ugcCharNameHint,
              initialValue: c.name,
              onChanged: (v) => setState(() => c.name = v),
            ),
            if (c.titles.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: c.titles
                    .map(
                      (t) => GestureDetector(
                        onTap: () => _confirmDeleteTitle(c, t),
                        child: Chip(
                          label: Text(
                            t,
                            style: TextStyle(
                              color: context.colors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          backgroundColor: context.colors.divider,
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    AppLocalizations.of(context).ugcGenderLabel,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                    ),
                  ),
                ),
                DropdownButton<String>(
                  value: c.gender,
                  dropdownColor: context.colors.cardBgElevated,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 13,
                  ),
                  underline: const SizedBox(),
                  items: [
                    DropdownMenuItem(
                      value: 'unknown',
                      child: Text(
                        AppLocalizations.of(context).ugcGenderUnknown,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'male',
                      child: Text(AppLocalizations.of(context).ugcGenderMale),
                    ),
                    DropdownMenuItem(
                      value: 'female',
                      child: Text(AppLocalizations.of(context).ugcGenderFemale),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => c.gender = v!);
                    _scheduleSave();
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    AppLocalizations.of(context).ugcAgeGroupLabel,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                    ),
                  ),
                ),
                DropdownButton<String>(
                  value: c.ageGroup,
                  dropdownColor: context.colors.cardBgElevated,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 13,
                  ),
                  underline: const SizedBox(),
                  items: [
                    DropdownMenuItem(
                      value: '불명',
                      child: Text(
                        AppLocalizations.of(context).ugcAgeGroupUnknown,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '아동',
                      child: Text(
                        AppLocalizations.of(context).ugcAgeGroupChild,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '청소년',
                      child: Text(AppLocalizations.of(context).ugcAgeGroupTeen),
                    ),
                    DropdownMenuItem(
                      value: '청년',
                      child: Text(
                        AppLocalizations.of(context).ugcAgeGroupYoungAdult,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '성인',
                      child: Text(
                        AppLocalizations.of(context).ugcAgeGroupAdult,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '중년',
                      child: Text(
                        AppLocalizations.of(context).ugcAgeGroupMiddle,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '고령',
                      child: Text(AppLocalizations.of(context).ugcAgeGroupOld),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => c.ageGroup = v!);
                    _scheduleSave();
                  },
                ),
              ],
            ),
            // ── 선택 필드 (데이터 있는 것만 표시) ──
            for (final f in _kCharStaticFields) optField(f),
            if (_kCharBehavioralFields.any((f) => isActive(f.$1))) ...[
              const SizedBox(height: 12),
              Text(
                AppLocalizations.of(context).ugcBehavioralInfo,
                style: TextStyle(
                  color: context.colors.textDisabled,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              for (final f in _kCharBehavioralFields) optField(f),
            ],
            // ── 항목 추가 버튼 ──
            if (inactiveFields.isNotEmpty) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: PopupMenuButton<String>(
                  tooltip: '',
                  position: PopupMenuPosition.under,
                  color: context.colors.cardBgElevated,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 14, color: context.colors.border),
                        const SizedBox(width: 4),
                        Text(
                          AppLocalizations.of(context).ugcAddFieldButton,
                          style: TextStyle(
                            color: context.colors.textDisabled,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  onSelected: (key) =>
                      setState(() => c.expandedFields.add(key)),
                  itemBuilder: (ctx) => inactiveFields
                      .map(
                        (f) => PopupMenuItem<String>(
                          value: f.$1,
                          child: Text(
                            AppLocalizations.of(context).charFieldLabel(f.$1),
                            style: TextStyle(
                              color: context.colors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            const SizedBox(height: 16),
            // 음성 설정
            Text(
              AppLocalizations.of(context).ugcVoiceSettingsTitle,
              style: TextStyle(
                color: context.colors.textDisabled,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            // 톤
            Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    AppLocalizations.of(context).ugcVoiceToneLabel,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                    ),
                  ),
                ),
                DropdownButton<String>(
                  value: c.voiceSettings.tone,
                  dropdownColor: context.colors.cardBgElevated,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 13,
                  ),
                  underline: const SizedBox(),
                  items: [
                    DropdownMenuItem(
                      value: '활발',
                      child: Text(
                        AppLocalizations.of(context).ugcVoiceToneEnergetic,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '냉정',
                      child: Text(
                        AppLocalizations.of(context).ugcVoiceToneCold,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '다정',
                      child: Text(
                        AppLocalizations.of(context).ugcVoiceToneAffectionate,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '병약',
                      child: Text(
                        AppLocalizations.of(context).ugcVoiceToneSickly,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '차분',
                      child: Text(
                        AppLocalizations.of(context).ugcVoiceToneCalm,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '거침',
                      child: Text(
                        AppLocalizations.of(context).ugcVoiceToneRough,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '고상',
                      child: Text(
                        AppLocalizations.of(context).ugcVoiceToneNoble,
                      ),
                    ),
                    DropdownMenuItem(
                      value: '신비',
                      child: Text(
                        AppLocalizations.of(context).ugcVoiceToneMysterious,
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    setState(() => c.voiceSettings.tone = v!);
                    _scheduleSave();
                  },
                ),
              ],
            ),
            // 피치 슬라이더 (-3 ~ +3)
            Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    AppLocalizations.of(context).ugcVoicePitchLabel,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                    ),
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: c.voiceSettings.pitch,
                    min: -3.0,
                    max: 3.0,
                    divisions: 60,
                    label: c.voiceSettings.pitch > 0
                        ? '+${c.voiceSettings.pitch.toStringAsFixed(1)}'
                        : c.voiceSettings.pitch.toStringAsFixed(1),
                    activeColor: context.colors.accent,
                    inactiveColor: context.colors.border,
                    onChanged: (v) {
                      final p = double.parse(v.toStringAsFixed(1));
                      setState(() => c.voiceSettings.pitch = p);
                      _scheduleSave();
                      ref
                          .read(audioManagerProvider)
                          .setPreviewPitch(p)
                          .then((applied) {
                        if (!applied) _notifyPitchUnsupported();
                      });
                    },
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    c.voiceSettings.pitch > 0
                        ? '+${c.voiceSettings.pitch.toStringAsFixed(1)}'
                        : c.voiceSettings.pitch.toStringAsFixed(1),
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
            // 속도 슬라이더 (0.85 ~ 1.15)
            Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Text(
                    AppLocalizations.of(context).ugcVoiceSpeedLabel,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                    ),
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: c.voiceSettings.speed,
                    min: 0.85,
                    max: 1.15,
                    divisions: 30,
                    label: c.voiceSettings.speed.toStringAsFixed(2),
                    activeColor: context.colors.info,
                    inactiveColor: context.colors.border,
                    onChanged: (v) {
                      final s = double.parse(v.toStringAsFixed(2));
                      setState(() => c.voiceSettings.speed = s);
                      _scheduleSave();
                      ref.read(audioManagerProvider).setPreviewSpeed(s);
                    },
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    c.voiceSettings.speed.toStringAsFixed(2),
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
            // 음성 미리듣기 (BGM과 동일한 하단 플로팅 바로 재생)
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _previewingVoiceIndices.contains(i)
                    ? null
                    : () => _previewVoice(i),
                icon: _previewingVoiceIndices.contains(i)
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.colors.accent,
                        ),
                      )
                    : Icon(Icons.play_arrow, size: 16, color: context.colors.accent),
                label: Text(
                  AppLocalizations.of(context).ugcVoicePreviewButton,
                  style: TextStyle(color: context.colors.accent, fontSize: 12),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: context.colors.border),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            // 감정별 BGM
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).ugcEmotionBgmTitle,
              style: TextStyle(
                color: context.colors.textDisabled,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            for (final emotion in ['희', '노', '애', '락'])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: Text(
                        {
                          '희': AppLocalizations.of(context).ugcEmotionJoy,
                          '노': AppLocalizations.of(context).ugcEmotionAnger,
                          '애': AppLocalizations.of(context).ugcEmotionSadness,
                          '락': AppLocalizations.of(context).ugcEmotionPleasure,
                        }[emotion]!,
                        style: TextStyle(
                          color: context.colors.textDisabled,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _buildBgmDropdown(c.emotionBgmItems[emotion], (v) {
                        c.emotionBgmItems[emotion] = v;
                      }),
                    ),
                    const SizedBox(width: 8),
                    if (_generatingCharBgmKeys.contains('${c.characterId}_$emotion'))
                      const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: _isLoading
                            ? null
                            : () => _generateBgmFlow(
                                  bgmType: 'character',
                                  charInput: c,
                                  emotion: emotion,
                                ),
                        icon: Icon(
                          Icons.auto_awesome,
                          color: context.colors.accent,
                          size: 16,
                        ),
                        label: Text(
                          (c.emotionBgmItems[emotion]?['url'] as String?)?.isNotEmpty == true
                              ? AppLocalizations.of(context).ugcCharBgmGenButtonRegen
                              : AppLocalizations.of(context).ugcCharBgmGenButtonNew,
                          style: TextStyle(
                            color: context.colors.accent,
                            fontSize: 12,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: context.colors.accent),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 32),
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

  Widget _buildResultCard() {
    final int total = _evalResult!['total'] as int? ?? 0;
    final bool isPass = total >= 60;
    final bool isMasterpiece = total >= 90;
    final bool isAppropriate = _isAppropriate != false;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.colors.scaffoldBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMasterpiece
              ? context.colors.info
              : (isPass ? context.colors.accent : context.colors.error),
          width: 2,
        ),
      ),
      child: Column(
        children: [
          Text(
            isMasterpiece
                ? AppLocalizations.of(context).ugcEvalResultMasterpiece
                : (isPass
                      ? AppLocalizations.of(context).ugcEvalResultPass
                      : AppLocalizations.of(context).ugcEvalResultFail),
            style: TextStyle(
              color: isMasterpiece
                  ? context.colors.info
                  : (isPass ? context.colors.success : context.colors.error),
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '$total / 100',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: context.colors.textPrimary,
            ),
          ),
          const SizedBox(height: 24),
          _buildScoreRow(
            AppLocalizations.of(context).ugcEvalScoreOriginality,
            _evalResult!['originality'] as int?,
          ),
          _buildScoreRow(
            AppLocalizations.of(context).ugcEvalScoreImmersion,
            _evalResult!['immersion'] as int?,
          ),
          _buildScoreRow(
            AppLocalizations.of(context).ugcEvalScoreCharacter,
            _evalResult!['character_appeal'] as int?,
          ),
          _buildScoreRow(
            AppLocalizations.of(context).ugcEvalScoreInteractivity,
            _evalResult!['interactivity'] as int?,
          ),
          const SizedBox(height: 24),
          if (_evalResult!['is_nsfw'] != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.of(context).ugcEvalNsfwLabel,
                  style: TextStyle(color: context.colors.textSecondary),
                ),
                Row(
                  children: [
                    Icon(
                      (_evalResult!['is_nsfw'] == true)
                          ? Icons.warning_amber
                          : Icons.check_circle,
                      color: (_evalResult!['is_nsfw'] == true)
                          ? context.colors.warning
                          : context.colors.success,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      (_evalResult!['is_nsfw'] == true)
                          ? 'NSFW'
                          : AppLocalizations.of(context).ugcEvalNsfwNormal,
                      style: TextStyle(
                        color: (_evalResult!['is_nsfw'] == true)
                            ? context.colors.warning
                            : context.colors.success,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          // 저작권 위반 검토 (경고 표시 — 등록 차단 아님)
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context).ugcEvalCopyrightLabel,
                style: TextStyle(color: context.colors.textSecondary),
              ),
              Row(
                children: [
                  Icon(
                    (_evalResult!['copyright_flagged'] == true)
                        ? Icons.warning_amber
                        : Icons.check_circle,
                    color: (_evalResult!['copyright_flagged'] == true)
                        ? context.colors.error
                        : context.colors.success,
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    (_evalResult!['copyright_flagged'] == true)
                        ? AppLocalizations.of(context).ugcEvalCopyrightFlagged
                        : AppLocalizations.of(context).ugcEvalCopyrightClear,
                    style: TextStyle(
                      color: (_evalResult!['copyright_flagged'] == true)
                          ? context.colors.error
                          : context.colors.success,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_evalResult!['copyright_flagged'] == true &&
              (_evalResult!['copyright_note'] as String?)?.isNotEmpty ==
                  true) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _evalResult!['copyright_note'] as String,
                style: TextStyle(color: context.colors.error, fontSize: 12),
              ),
            ),
          ],
          if ((_evalResult!['reason'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                AppLocalizations.of(context).ugcEvalReasonLabel,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _evalResult!['reason'] as String,
              style: TextStyle(color: context.colors.textPrimary, fontSize: 13),
            ),
          ],
          if (!isAppropriate) ...[
            const SizedBox(height: 24),
            Text(
              AppLocalizations.of(context).ugcEvalNsfwBlockedWarning,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.error,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScoreRow(String label, int? score) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: context.colors.textSecondary)),
          Text(
            '${score ?? 0}${AppLocalizations.of(context).ugcEvalScoreSuffix}',
            style: TextStyle(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
