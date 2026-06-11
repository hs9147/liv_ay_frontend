import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../core/ugc_pref_keys.dart';
import '../l10n/app_localizations.dart';
import '../models/event_enums.dart';
import '../providers/image_styles_provider.dart';
import '../providers/user_provider.dart';
import '../widgets/fullscreen_media_overlay.dart';

const _kContextMinLength = 50;
const _kSynopsisMinLength = 20;

const _kPrefTitle = kPrefUgcTitle;
const _kPrefSynopsis = kPrefUgcSynopsis;
const _kPrefContext = kPrefUgcContext;
const _kPrefContentId = kPrefUgcContentId;
const _kPrefCharacters = kPrefUgcCharacters;
const _kPrefRelationships = kPrefUgcRelationships;
const _kPrefEvents = kPrefUgcEvents;

class _VoiceSettings {
  String tone = '활발'; // 활발|냉정|다정|병약|차분|거침|고상|신비
  double pitch = 0.0; // -3 ~ +3
  double speed = 1.0; // 0.85 ~ 1.15
}

class _CharacterInput {
  // Static fields
  List<String> titles = []; // 호칭 목록 (예: ["공주님", "전하"])
  String name;
  String race;
  String personality;
  String speechStyle;
  String gender;
  String ageGroup;
  int? age;
  String appearance;
  String face;
  String bodyType;
  String skinTone;
  String atmosphere;
  String job;
  String secret;
  String hidden;
  String forbidden;
  String talent;
  String? imageUrl;
  String? characterId;
  // Behavioral fields
  String background;
  String goals;
  String plans;
  String values;
  String restrictions;
  String desires;
  String abilities;
  String trauma;
  // Audio
  final _VoiceSettings voiceSettings = _VoiceSettings();
  final Map<String, Map<String, dynamic>?> emotionBgmItems = {
    '희': null,
    '노': null,
    '애': null,
    '락': null,
  };
  // Multiplayer fields
  bool requiredAppearance = false;
  bool isPlayable = true;
  bool isProtagonist = false;
  final Set<String> expandedFields = {};

  _CharacterInput({
    this.name = '',
    this.race = '',
    this.personality = '',
    this.speechStyle = '',
    this.gender = 'unknown',
    this.ageGroup = '불명',
    this.age,
    this.appearance = '',
    this.face = '',
    this.bodyType = '',
    this.skinTone = '',
    this.atmosphere = '',
    this.job = '',
    this.secret = '',
    this.hidden = '',
    this.forbidden = '',
    this.talent = '',
    this.imageUrl,
    this.characterId,
    this.background = '',
    this.goals = '',
    this.plans = '',
    this.values = '',
    this.restrictions = '',
    this.desires = '',
    this.abilities = '',
    this.trauma = '',
  });
}

class _RelationshipInput {
  String charA = '';
  String charB = '';
  int affection = 0; // 호의 0-100
  int hostility = 0; // 적대 0-100
  int trust = 0; // 신뢰 0-100
  int fear = 0; // 두려움 0-100
}

class _TriggerEventStage {
  String eventId = '';
  String eventName = '';
  int minStage = 0;
  int maxStage = 6;
}

class _TriggerEventResult {
  String eventId = '';
  String eventName = '';
  int stage = 0;
  String result = '';
}

class _TriggerCharacterState {
  String characterName = '';
  String stat = 'joy';
  int? minValue;
  int? maxValue;
}

class _TriggerCharacterRelation {
  String charA = '';
  String charB = '';
  String relation = 'affection'; // affection|hostility|trust|fear
  int? minValue;
  int? maxValue;
}

class _TriggerCharacterLocation {
  String characterName = '';
  String locationKeyword = '';
}

class _EventTriggers {
  List<_TriggerEventStage> eventStages = [];
  List<_TriggerEventResult> eventResults = [];
  List<_TriggerCharacterState> characterStates = [];
  List<_TriggerCharacterRelation> characterRelations = [];
  List<_TriggerCharacterLocation> characterLocations = [];
  String currentTime = '';
  List<String> requiredCharacters = [];
  List<String> forbiddenCharacters = [];
}

class _EventInput {
  String eventId = '';
  String name = '';
  String description = '';
  String summary = '';
  List<String> stageRange = []; // 예) ['도입', '결말']
  _EventTriggers triggers = _EventTriggers();
  EventPriority priority = EventPriority.main; // 0=긴급 1=메인 2=서브 3=일상
  bool allowRepeat = false;
  List<String> onstageCharacters = [];
  final Set<String> expandedFields = {};
}

// ── 캐릭터 선택 가능 필드 목록 (key, label, hint) ────────────────────────────────
const _kCharStaticFields = [
  ('race', '종족', '예: 인간, 엘프, 드래곤'),
  ('personality', '성격', '예: 냉소하고 분석적, 따뜻하고 열정적'),
  ('speechStyle', '말투', '예: 존댓말, 반말, 전문용어 자주 사용'),
  ('appearance', '외형', '예: 빨간 머리카락, 큰 키, 검은 눈동자'),
  ('face', '얼굴', '예: 날카로운 눈매, 부드러운 인상'),
  ('bodyType', '체형', '예: 날씬하고 키가 큰 편'),
  ('skinTone', '피부톤', '예: 밝은 살구색, 다크 브라운'),
  ('atmosphere', '분위기', '예: 차갑고 귀족적인 인상'),
  ('job', '직업', '예: 형사, 의사, 학생'),
  ('secret', '비밀(서사)', '스토리 속 숨겨진 비밀'),
  ('hidden', '비밀(AI)', 'AI만 인지하는 숨겨진 사실'),
  ('forbidden', '절대금지', 'AI가 절대 시키지 않을 행동/발언'),
  ('talent', '재능', '특기, 재능, 특수한 능력'),
];
const _kCharBehavioralFields = [
  ('background', '배경', '캐릭터의 과거와 출신'),
  ('goals', '목표', '현재 추구하는 목적'),
  ('plans', '계획', '추진 중인 계획'),
  ('values', '가치관', '중요하게 여기는 가치'),
  ('restrictions', '제약', '행동을 제한하는 요소'),
  ('desires', '욕망', '깊은 욕구 또는 집착'),
  ('abilities', '능력', '스킬, 능력, 특수 기술'),
  ('trauma', '트라우마', '마음의 상처 또는 트라우마'),
];
const _kEventOptionalFields = [
  ('description', '설명', '사건 내용'),
  ('summary', '요약', '간결한 사건 요약 (100자 이내)'),
];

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

  final List<_CharacterInput> _characters = [_CharacterInput()..isProtagonist = true];
  final List<_RelationshipInput> _relationships = [];
  final List<_EventInput> _events = [];

  bool _isLoading = false;
  bool _isGeneratingCover = false;
  final Set<int> _generatingCharacterIndices = {};
  bool _isExtractingStructure = false;
  bool _isPaidExtracting = false;
  String _paidExtractStage =
      ''; // '' | 'scene_extraction' | 'event_determination' | 'event_relationship'
  int _paidExtractProcessed = 0;
  int _paidExtractTotal = 0;
  bool _paidExtractionComplete = false;
  int _paidExtractEventCount = 0;
  int _paidExtractCharCount = 0;
  bool _isAdult = false;
  bool? _isAppropriate;
  bool _isPublished = false;
  bool _hasChanges = false;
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
  bool _isAdult = false;
  String _conflictResolution = 'host';
  String _backgroundTimeOfDay = 'midnight';
  String _backgroundSpecial = 'none';
  String _backgroundDescription = '기본 배경';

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
      _loadExistingContent();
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
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          AppLocalizations.of(context).ugcUnownedItemsTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).ugcUnownedItemsDesc,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            ...unowned.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      color: Colors.orangeAccent,
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      // 수정 후 (큰따옴표 활용)
                      child: Text(
                        "${item['_label']}: ${item['name'] ?? ''}",
                        style: const TextStyle(
                          color: Colors.white54,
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
              style: const TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purpleAccent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcUnownedItemsExclude,
              style: const TextStyle(color: Colors.white),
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
    _titleCtrl.dispose();
    _synopsisCtrl.dispose();
    _contextCtrl.dispose();
    _eraCtrl.dispose();
    _gameRulesCtrl.dispose();
    super.dispose();
  }

  // ── 임시저장 ──────────────────────────────────────────────

  void _scheduleSave() {
    if (widget.contentId != null) return;
    _hasChanges = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), _saveDraft);
  }

  void _onContentChanged() {
    if (!_hasChanges) {
      setState(() => _hasChanges = true);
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
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          AppLocalizations.of(ctx).ugcDraftFoundTitle,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          AppLocalizations.of(ctx).ugcDraftFoundDesc,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(ctx).ugcDraftFoundNew,
              style: const TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(ctx).ugcDraftFoundResume,
              style: const TextStyle(color: Colors.white),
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

  Future<void> _loadExistingContent({String? contentId}) async {
    final id = contentId ?? widget.contentId!;
    setState(() => _isLoading = true);
    try {
      final data = await apiClient.getMyContentDetail(id);
      if (!mounted) return;
      _titleCtrl.text = data['title'] as String? ?? '';
      _synopsisCtrl.text = data['synopsis'] as String? ?? '';
      _contextCtrl.text = _capLength(
        data['context'] as String? ?? '',
        ref.read(userProvider).contextMaxLength,
      );
      _contentId = id;
      _contentStatus =
          data['status'] as String? ??
          ((data['is_published'] as bool? ?? false) ? 'published' : 'saved');
      _isPublished = _contentStatus == 'published';
      final adultVerified = ref.read(userProvider).isAdultVerified;
      _isAdult = adultVerified && (data['is_adult'] as bool? ?? false);
      _isAppropriate = data['is_appropriate'] as bool?;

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
                  race: _asString(st['race']).isEmpty
                      ? 'human'
                      : _asString(st['race']),
                  gender: st['gender'] as String? ?? 'unknown',
                  age: st['age'] as int?,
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
                  imageUrl: st['base_image_url'] as String?,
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
        final charBgm =
            audioSettings['character_bgm'] as Map<String, dynamic>?;
        if (charBgm != null) {
          for (final c in _characters) {
            final key = c.characterId ?? c.name.trim();
            final emotions = charBgm[key] as Map<String, dynamic>?;
            for (final emotion in c.emotionBgmItems.keys.toList()) {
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
        for (final ev in evts) {
          final evt = _EventInput();
          evt.eventId = ev['event_id'] as String? ?? '';
          evt.name = ev['name'] as String? ?? '';
          evt.description = ev['description'] as String? ?? '';
          evt.summary = ev['summary'] as String? ?? '';
          evt.stageRange =
              (ev['stage_range'] as List?)?.map((e) => e.toString()).toList() ??
              [];
          final triggersData = ev['triggers'] as Map<String, dynamic>?;
          if (triggersData != null) {
            evt.triggers = _parseTriggers(triggersData);
          }
          final rawPriority =
              (ev['priority'] as int?)?.clamp(0, 3) ??
              (ev['is_key_event'] == true ? 2 : 1);
          evt.priority = EventPriority.values[rawPriority];
          evt.allowRepeat = ev['allow_repeat'] as bool? ?? false;
          evt.onstageCharacters =
              (ev['onstage_characters'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [];
          _events.add(evt);
        }
      }
      final bg = data['background'] as Map<String, dynamic>?;
      _coverImageUrl =
          data['thumbnail_url'] as String? ?? bg?['image_url'] as String?;
      _maxPlayers = ((data['max_players'] as int?) ?? 1).clamp(1, 10);
      final rawMode = data['game_mode'] as String? ?? 'sync';
      _gameMode = const {'sync', 'async'}.contains(rawMode) ? rawMode : 'sync';
      _turnTimeLimit = ((data['turn_time_limit'] as int?) ?? 0).clamp(0, 1440);
      final rawTimeout = data['timeout_change'] as String? ?? 'none';
      _timeoutChange =
          const {'none', 'minor', 'moderate', 'drastic'}.contains(rawTimeout)
          ? rawTimeout
          : 'none';
      _gameRulesCtrl.text = _capLength(
        (data['game_rules'] as String?) ?? '',
        300,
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
          'gender': c.gender,
          'age': c.age,
          'height': null,
          'weight': null,
          'race': c.race.trim().isEmpty ? 'human' : c.race.trim(),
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
            'static': {
              'name': c.name.trim(),
              'race': c.race.trim().isEmpty ? 'human' : c.race.trim(),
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
              'voice_profile': {
                'tone': c.voiceSettings.tone,
                'pitch': c.voiceSettings.pitch,
                'speed': c.voiceSettings.speed,
              },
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
            'onstage_characters': e.value.onstageCharacters,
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
        await apiClient.updateContent(_contentId!, _buildUpdatePayload());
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
      if (_contentId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, _contentId!);
      }
      return true;
    } on DioException catch (e) {
      if (mounted) {
        final msg = (e.error is ApiException)
            ? (e.error as ApiException).message
            : AppLocalizations.of(context).ugcAutoSaveError;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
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
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).ugcSaveError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      return false;
    }
  }

  Future<void> _openImageGen(int index) async {
    final c = _characters[index];

    // 버튼을 누르는 즉시 비활성화하고, 콘텐츠 저장은 백그라운드로 진행합니다.
    if (mounted) setState(() => _generatingCharacterIndices.add(index));
    final syncReady = ValueNotifier<bool?>(null);
    var syncReadyDisposed = false;
    unawaited(_syncBeforeImageGen().then((ok) {
      if (!syncReadyDisposed) syncReady.value = ok;
    }));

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
        setState(() => c.imageUrl = url);
        await _refreshContent();
      }
    } finally {
      syncReadyDisposed = true;
      syncReady.dispose();
      if (mounted) setState(() => _generatingCharacterIndices.remove(index));
    }
  }

  Future<void> _requestEvaluation() async {
    if (_isLoading) return;
    // 미구입 항목 확인
    final canProceed = await _confirmUnownedItems();
    if (!canProceed || !mounted) return;
    setState(() => _isLoading = true);
    try {
      final ok = await _saveForEvaluation();
      if (!ok || !mounted) return;
      final evalRes = await apiClient.evaluateContent(_contentId!);
      if (mounted) {
        setState(() {
          _evalResult = evalRes;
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
          if (nextAt != null && mounted) {
            setState(
              () => _nextEvaluationAt = DateTime.tryParse(nextAt)?.toLocal(),
            );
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
        .where((c) => c != source &&
            c.characterId != null &&
            c.characterId!.isNotEmpty)
        .toList();
    if (targets.isEmpty) return;

    // Step 1: B 캐릭터 선택
    final l10n = AppLocalizations.of(context);
    final target = await showDialog<_CharacterInput>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          l10n.ugcCharMergeSelectTitle,
          style: const TextStyle(color: Colors.white),
        ),
        children: targets
            .map(
              (c) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, c),
                child: Text(
                  c.name.trim().isEmpty ? '(이름 없음)' : c.name.trim(),
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            )
            .toList(),
      ),
    );
    if (target == null || !mounted) return;

    final aName = source.name.trim().isEmpty ? '(이름 없음)' : source.name.trim();
    final bName = target.name.trim().isEmpty ? '(이름 없음)' : target.name.trim();

    // Step 2: 확인 다이얼로그
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          l10n.ugcCharMergeConfirmTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          l10n.ugcCharMergeConfirmBody(aName, bName),
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel,
                style: const TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepOrangeAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.ugcCharMergeConfirmButton,
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // Step 3: API 호출
    setState(() => _isLoading = true);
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.ugcCharMergeSuccess)),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final code = e.response?.statusCode;
      final msg = code == 400
          ? l10n.ugcCharMergeError400
          : code == 403
              ? l10n.ugcCharMergeError403
              : (e.error is ApiException)
                  ? (e.error as ApiException).message
                  : l10n.ugcCharMergeErrorNetwork;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _registerContent() async {
    if (_contentId == null) return;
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
        // 첫 등록 보상(코인 지급) 및 first_content_posted 갱신을 반영해
        // 홈 화면의 첫 콘텐츠 안내 배너가 즉시 사라지도록 동기화
        ref.read(userProvider.notifier).fetchMe();
        // 등록 성공 시 홈 화면으로 이동
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).ugcRegisterError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmDeleteContent() async {
    if (_contentId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          AppLocalizations.of(context).ugcDeleteTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).ugcDeleteContent,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context).ugcDeleteWarning,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: Colors.white54),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).delete,
              style: const TextStyle(color: Colors.redAccent),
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
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).authGenericError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  bool get _isRegistrationLocked => _contentStatus == 'registered' && !_editUnlocked;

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

  Future<void> _openCoverImagePicker() async {
    final future = apiClient.getMediaLibrary();
    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E2C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, controller) => Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                AppLocalizations.of(context).ugcCoverPickerTitle,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>>(
                future: future,
                builder: (_, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: Colors.amberAccent,
                      ),
                    );
                  }
                  final allItems = List<Map<String, dynamic>>.from(
                    (snap.data?['items'] as List?) ?? [],
                  );
                  final imageItems = allItems
                      .where(
                        (item) => (item['type'] as String? ?? '') == 'cover',
                      )
                      .toList();
                  if (imageItems.isEmpty) {
                    return Center(
                      child: Text(
                        AppLocalizations.of(context).ugcCoverPickerEmpty,
                        style: TextStyle(color: Colors.white54),
                      ),
                    );
                  }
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
                    itemCount: imageItems.length,
                    itemBuilder: (_, i) {
                      final item = imageItems[i];
                      final url = item['url'] as String? ?? '';
                      return GestureDetector(
                        onTap: () {
                          setState(() => _coverImageUrl = url);
                          Navigator.pop(ctx);
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: CachedNetworkImage(
                            imageUrl: url,
                            cacheKey: item['id'] as String?,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => const Icon(
                              Icons.broken_image,
                              color: Colors.white24,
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
    );
  }

  Future<void> _openCoverImageGen() async {
    // 버튼을 누르는 즉시 비활성화하고, 콘텐츠 저장은 백그라운드로 진행합니다.
    if (mounted) setState(() => _isGeneratingCover = true);
    final syncReady = ValueNotifier<bool?>(null);
    var syncReadyDisposed = false;
    unawaited(_syncBeforeImageGen().then((ok) {
      if (!syncReadyDisposed) syncReady.value = ok;
    }));

    // 이미지/이름이 있는 캐릭터만 선택 대상
    final selectableChars = _characters
        .where((c) => c.characterId != null && c.characterId!.isNotEmpty)
        .toList();

    final l10nStyles = AppLocalizations.of(context);
    final _fallback = [
      {'id': 'anime', 'label': l10nStyles.gameStyleAnime},
      {'id': 'webtoon', 'label': l10nStyles.gameStyleWebtoon},
      {'id': 'comics', 'label': l10nStyles.gameStyleComics},
      {'id': 'semi_realistic', 'label': l10nStyles.gameStyleSemiRealistic},
      {'id': 'realistic', 'label': l10nStyles.gameStyleRealistic},
    ];
    final _loaded = ref.read(imageStylesProvider).value ?? [];
    final List<Map<String, dynamic>> styles = _loaded.isNotEmpty
        ? _loaded
        : _fallback;

    String selectedStyle = 'anime';
    final Set<String> selectedIds = {};

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF1E1E2C),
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
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppLocalizations.of(context).ugcCoverGenTitle,
                style: TextStyle(
                  color: Colors.white,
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
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppLocalizations.of(context).ugcCoverGenMaxChars,
                      style: TextStyle(
                        color: selectedIds.length >= 3
                            ? Colors.purpleAccent
                            : Colors.white38,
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
                    final canSelect = isSelected || selectedIds.length < 3;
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
                                          ? Colors.purpleAccent
                                          : Colors.white24,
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
                                            errorWidget: (_, __, ___) =>
                                                const Icon(
                                                  Icons.person,
                                                  color: Colors.white38,
                                                ),
                                          )
                                        : const Icon(
                                            Icons.person,
                                            color: Colors.white38,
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
                                      decoration: const BoxDecoration(
                                        color: Colors.purpleAccent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.check,
                                        size: 12,
                                        color: Colors.white,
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
                                      ? Colors.white
                                      : Colors.white54,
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
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: styles.map((s) {
                  final id = s['id'] as String? ?? '';
                  final label = s['label'] as String? ?? id;
                  final isSelected = selectedStyle == id;
                  return ChoiceChip(
                    label: Text(
                      label,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: Colors.purpleAccent,
                    backgroundColor: const Color(0xFF2A2A3C),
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
                              side: const BorderSide(color: Colors.white24),
                            ),
                            child: Text(
                              AppLocalizations.of(context).cancel,
                              style: const TextStyle(color: Colors.white54),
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
                              backgroundColor: Colors.purpleAccent,
                            ),
                            child: ready == null
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    AppLocalizations.of(context).ugcCoverGenGenerate,
                                    style: const TextStyle(color: Colors.white),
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
                          style: const TextStyle(color: Colors.redAccent, fontSize: 12),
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
          backgroundColor: const Color(0xFF1E1E2C),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Colors.purpleAccent),
              const SizedBox(height: 20),
              Text(
                AppLocalizations.of(context).ugcCharImageGenLoading,
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
              const SizedBox(height: 6),
              Text(
                AppLocalizations.of(context).ugcCoverGenTitle,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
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
        final msg = (e.error is ApiException)
            ? (e.error as ApiException).message
            : AppLocalizations.of(context).ugcImageGenError;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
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
    final applied = await FullscreenMediaOverlay.show(
      context: context,
      url: generatedUrl,
      isVideo: false,
      showApply: true,
    );

    if (mounted) setState(() => _isGeneratingCover = false);
    if (applied == true && mounted) {
      setState(() => _coverImageUrl = generatedUrl);
      await _refreshContent();
    }
  }

  Future<String?> _showStylePickerAndGenerate({
    required String title,
    required Future<Map<String, dynamic>> Function(String style) onGenerate,
    required ValueNotifier<bool?> syncReady,
  }) async {
    final l10nStyles = AppLocalizations.of(context);
    final _fallback2 = [
      {'id': 'anime', 'label': l10nStyles.gameStyleAnime},
      {'id': 'webtoon', 'label': l10nStyles.gameStyleWebtoon},
      {'id': 'comics', 'label': l10nStyles.gameStyleComics},
      {'id': 'semi_realistic', 'label': l10nStyles.gameStyleSemiRealistic},
      {'id': 'realistic', 'label': l10nStyles.gameStyleRealistic},
    ];
    final _loaded2 = ref.read(imageStylesProvider).value ?? [];
    final List<Map<String, dynamic>> styles = _loaded2.isNotEmpty
        ? _loaded2
        : _fallback2;
    String selectedStyle = 'anime';

    if (!mounted) return null;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF1E1E2C),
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
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context).ugcCharImageGenStyleSelect,
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: styles.map((s) {
                    final id = s['id'] as String? ?? '';
                    final label = s['label'] as String? ?? id;
                    final isSelected = selectedStyle == id;
                    return ChoiceChip(
                      label: Text(
                        label,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.white70,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: Colors.purpleAccent,
                      backgroundColor: const Color(0xFF2A2A3C),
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
                                side: const BorderSide(color: Colors.white24),
                              ),
                              child: Text(
                                AppLocalizations.of(context).cancel,
                                style: const TextStyle(color: Colors.white54),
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
                                backgroundColor: Colors.purpleAccent,
                              ),
                              child: ready == null
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      AppLocalizations.of(context).ugcCoverGenGenerate,
                                      style: const TextStyle(color: Colors.white),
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
                            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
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
          backgroundColor: const Color(0xFF1E1E2C),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Colors.purpleAccent),
              const SizedBox(height: 20),
              Text(
                AppLocalizations.of(context).ugcCharImageGenLoading,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: const TextStyle(color: Colors.white54, fontSize: 13),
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
        final msg = (e.error is ApiException)
            ? (e.error as ApiException).message
            : AppLocalizations.of(context).ugcImageGenError;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
      return null;
    }
    if (mounted) Navigator.of(context, rootNavigator: true).pop();

    if (generatedUrl == null || !mounted) return null;

    // 전체화면 오버레이로 결과 표시 — 적용(true) or 닫기(null)
    final applied = await FullscreenMediaOverlay.show(
      context: context,
      url: generatedUrl,
      isVideo: false,
      showApply: true,
    );

    return applied == true ? generatedUrl : null;
  }

  Future<void> _openMediaLibraryForCharacter(int charIndex) async {
    final c = _characters[charIndex];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          AppLocalizations.of(context).ugcCharImageModTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          AppLocalizations.of(context).ugcCharImageModQuestion,
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: const TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purpleAccent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcCharImageModButton,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);
    try {
      final data = await apiClient.getMediaLibrary();
      if (!mounted) return;
      final items = (data['items'] as List? ?? []).cast<Map<String, dynamic>>();
      final charImages = items
          .where((item) => (item['type'] as String? ?? '') == 'character')
          .toList();
      if (!mounted) return;
      final selectedUrl = await showDialog<String>(
        context: context,
        builder: (ctx) => _MediaPickerDialog(images: charImages),
      );
      if (selectedUrl != null && selectedUrl.isNotEmpty && mounted) {
        setState(() => c.imageUrl = selectedUrl);
      }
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
          backgroundColor: const Color(0xFF1E1E2C),
          title: Text(
            AppLocalizations.of(context).ugcExtractOverlapTitle,
            style: const TextStyle(color: Colors.white),
          ),
          content: Text(
            AppLocalizations.of(context).ugcExtractOverlapContent,
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                AppLocalizations.of(context).cancel,
                style: const TextStyle(color: Colors.white54),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                AppLocalizations.of(context).ugcExtractButton,
                style: const TextStyle(color: Colors.purpleAccent),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isExtractingStructure = true);
    try {
      final user = ref.read(userProvider);
      final maxChars = user.maxCharacters;
      final maxEvts = user.maxEvents;
      final res = await apiClient.extractContentStructure({
        'title': _titleCtrl.text.trim(),
        'synopsis': _synopsisCtrl.text.trim(),
        'context': _contextCtrl.text.trim(),
        'max_characters': maxChars,
        'max_events': maxEvts,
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
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).ugcExtractError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isExtractingStructure = false);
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
    if (user.gems < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).ugcGemInsufficient),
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
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          AppLocalizations.of(context).ugcExtractPaidTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          confirmMsg,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: const TextStyle(color: Colors.white54),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcExtractPaidButton,
              style: TextStyle(color: Colors.amberAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isPaidExtracting = true;
      _paidExtractStage = 'scene_extraction';
      _paidExtractProcessed = 0;
      _paidExtractTotal = 0;
    });

    try {
      await for (final event in apiClient.extractContentStructureStream({
        'title': _titleCtrl.text.trim(),
        'synopsis': _synopsisCtrl.text.trim(),
        'context': _contextCtrl.text.trim(),
        'max_characters': user.maxCharacters,
        'max_events': user.maxEvents,
        if (_contentId != null) 'content_id': _contentId,
      })) {
        if (!mounted) break;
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
          final resultContentId = event['content_id'] as String?;
          if (resultContentId != null) {
            _contentId = resultContentId;
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(_kPrefContentId, resultContentId);
          }
          final eventCount = (event['event_count'] as num?)?.toInt() ?? 0;
          final charCount =
              (event['character_count'] as num?)?.toInt() ??
              (event['char_count'] as num?)?.toInt() ??
              0;
          if (mounted) {
            setState(() {
              _evalResult = null;
              _paidExtractionComplete = true;
              _paidExtractEventCount = eventCount;
              _paidExtractCharCount = charCount;
            });
            await _refreshContent();
          }
        } else if (type == 'error') {
          throw ApiException(
            500,
            event['detail']?.toString() ??
                AppLocalizations.of(context).ugcExtractError,
          );
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).ugcExtractPaidError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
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

  List<_CharacterInput> _parseExtractedCharacters(
    dynamic raw, {
    int maxChars = 3,
  }) {
    final list = raw is List ? raw : const [];
    return list
        .take(maxChars)
        .map((item) {
          final c = item is Map ? item : const {};
          final st = (c['static'] ?? c['external']) is Map
              ? (c['static'] ?? c['external']) as Map
              : const {};
          final beh = (c['behavioral'] ?? c['internal']) is Map
              ? (c['behavioral'] ?? c['internal']) as Map
              : const {};
          final dyn = c['dynamic'] is Map ? c['dynamic'] as Map : const {};
          final parsed = _CharacterInput(
            name: _asString(st['name'], fallback: _asString(c['name'])),
            gender: _asString(st['gender'], fallback: 'unknown'),
            personality: _asString(
              st['personality'],
              fallback: _asString(c['personality']),
            ),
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
            imageUrl: _nullableString(st['base_image_url']),
            characterId: c['character_id'] as String?,
            ageGroup: _validAgeGroup(st['age_group']),
            background: _asString(beh['background']),
            goals: _asString(beh['goals'] ?? beh['purpose']),
            plans: _asString(beh['plans']),
            values: _asString(beh['values'] ?? dyn['values']),
            restrictions: _asString(beh['restrictions']),
            desires: _asString(beh['desires']),
            abilities: _asString(beh['abilities']),
            trauma: _asString(beh['trauma']),
          );
          parsed.titles =
              (c['titles'] as List?)?.map((e) => e.toString()).toList() ?? [];
          return parsed;
        })
        .where((c) => c.name.trim().isNotEmpty)
        .toList();
  }

  List<_RelationshipInput> _parseExtractedRelationships(dynamic raw) {
    final list = raw is List ? raw : const [];
    return list
        .map((item) {
          final data = item is Map ? item : const {};
          return _RelationshipInput()
            ..charA = _asString(data['char_a'])
            ..charB = _asString(data['char_b'])
            ..affection = _asInt(
              data['affection'] ?? data['favor'],
              fallback: 50,
            ).clamp(0, 100)
            ..hostility = _asInt(data['hostility'], fallback: 0).clamp(0, 100)
            ..trust = _asInt(
              data['trust'] ?? data['credity'],
              fallback: 0,
            ).clamp(0, 100)
            ..fear = _asInt(data['fear'], fallback: 0).clamp(0, 100);
        })
        .where(
          (r) =>
              r.charA.trim().isNotEmpty &&
              r.charB.trim().isNotEmpty &&
              r.charA.trim() != r.charB.trim(),
        )
        .toList();
  }

  List<_EventInput> _parseExtractedEvents(dynamic raw, {int maxEvents = 9}) {
    final list = raw is List ? raw : const [];
    return list
        .take(maxEvents)
        .map((item) {
          final data = item is Map
              ? Map<String, dynamic>.from(item)
              : <String, dynamic>{};
          final rawPriority = data['priority'];
          final isKey = data['is_key_event'] == true;
          final priority = rawPriority != null
              ? _asInt(rawPriority, fallback: 1).clamp(0, 3)
              : (isKey ? 2 : 1);
          return _EventInput()
            ..eventId = _asString(data['event_id'])
            ..name = _asString(data['name'])
            ..description = _asString(data['description'])
            ..summary = _asString(data['summary'])
            ..stageRange =
                (data['stage_range'] as List?)
                    ?.map((e) => e.toString())
                    .toList() ??
                []
            ..triggers = data.containsKey('second_occurrence_condition')
                ? _parseExtractedEventTriggers(data)
                : _parseTriggers(
                    (data['triggers'] as Map<String, dynamic>?) ?? {},
                  )
            ..priority = EventPriority.values[priority]
            ..allowRepeat = data['allow_repeat'] as bool? ?? false
            ..onstageCharacters =
                (data['onstage_characters'] as List?)
                    ?.map((e) => e.toString())
                    .toList() ??
                [];
        })
        .where((e) => e.name.trim().isNotEmpty)
        .toList();
  }

  String _asString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    if (value is Map || value is List) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  /// 입력 필드의 최대 글자 수를 넘는 내용을 잘라낸다 (불러오기 시 초과 데이터 방지)
  String _capLength(String value, int maxLength) =>
      value.length > maxLength ? value.substring(0, maxLength) : value;

  static const _kValidAgeGroups = {'불명', '아동', '청소년', '청년', '성인', '중년', '고령'};

  String _validAgeGroup(dynamic value) {
    final raw = _asString(value, fallback: '불명');
    return _kValidAgeGroups.contains(raw) ? raw : '불명';
  }

  String? _nullableString(dynamic value) {
    final text = _asString(value);
    return text.isEmpty ? null : text;
  }

  int _asInt(dynamic value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  // 저장된 콘텐츠(Firestore)에서 로드 시 사용 — triggers 키 기준
  _EventTriggers _parseTriggers(Map<String, dynamic> data) {
    return _EventTriggers()
      ..eventStages = ((data['event_stages'] as List?) ?? []).map((item) {
        final m = item is Map
            ? Map<String, dynamic>.from(item)
            : <String, dynamic>{};
        return _TriggerEventStage()
          ..eventId = m['event_id']?.toString() ?? ''
          ..eventName = m['event_name']?.toString() ?? ''
          ..minStage =
              (m['min_stage'] as num?)?.toInt() ??
              (m['stage'] as num?)?.toInt() ??
              0
          ..maxStage =
              (m['max_stage'] as num?)?.toInt() ??
              (m['stage'] as num?)?.toInt() ??
              6;
      }).toList()
      ..eventResults = ((data['event_results'] as List?) ?? []).map((item) {
        final m = item is Map
            ? Map<String, dynamic>.from(item)
            : <String, dynamic>{};
        return _TriggerEventResult()
          ..eventId = m['event_id']?.toString() ?? ''
          ..eventName = m['event_name']?.toString() ?? ''
          ..stage = (m['stage'] as int?) ?? 0
          ..result = _capLength(m['result']?.toString() ?? '', 200);
      }).toList()
      ..characterStates = ((data['character_states'] as List?) ?? []).map((
        item,
      ) {
        final m = item is Map
            ? Map<String, dynamic>.from(item)
            : <String, dynamic>{};
        return _TriggerCharacterState()
          ..characterName = m['character_name']?.toString() ?? ''
          ..stat = m['stat']?.toString() ?? 'joy'
          ..minValue = m['min_value'] as int?
          ..maxValue = m['max_value'] as int?;
      }).toList()
      ..characterRelations = ((data['character_relations'] as List?) ?? []).map(
        (item) {
          final m = item is Map
              ? Map<String, dynamic>.from(item)
              : <String, dynamic>{};
          return _TriggerCharacterRelation()
            ..charA = m['char_a']?.toString() ?? ''
            ..charB = m['char_b']?.toString() ?? ''
            ..relation = m['relation']?.toString() ?? 'affection'
            ..minValue = m['min_value'] as int?
            ..maxValue = m['max_value'] as int?;
        },
      ).toList()
      ..characterLocations = ((data['character_locations'] as List?) ?? []).map(
        (item) {
          final m = item is Map
              ? Map<String, dynamic>.from(item)
              : <String, dynamic>{};
          return _TriggerCharacterLocation()
            ..characterName = m['character_name']?.toString() ?? ''
            ..locationKeyword = m['location_keyword']?.toString() ?? '';
        },
      ).toList()
      ..currentTime = data['current_time']?.toString() ?? ''
      ..requiredCharacters = ((data['required_characters'] as List?) ?? [])
          .map((e) => e.toString())
          .toList()
      ..forbiddenCharacters = ((data['forbidden_characters'] as List?) ?? [])
          .map((e) => e.toString())
          .toList();
  }

  // 추출 결과(SceneExtractedEvent) 파싱 — v2.6 신 형식, triggers 키 없이 직접 필드
  _EventTriggers _parseExtractedEventTriggers(Map<String, dynamic> data) {
    final soc = data['second_occurrence_condition'] as Map? ?? {};
    final foc = data['first_occurrence_condition'] as Map? ?? {};
    return _EventTriggers()
      ..eventStages = ((soc['event_stages'] as List?) ?? []).map((item) {
        final m = item is Map
            ? Map<String, dynamic>.from(item)
            : <String, dynamic>{};
        return _TriggerEventStage()
          ..eventId = m['event_id']?.toString() ?? ''
          ..eventName = m['event_name']?.toString() ?? ''
          ..minStage = (m['min_stage'] as num?)?.toInt() ?? 0
          ..maxStage = (m['max_stage'] as num?)?.toInt() ?? 6;
      }).toList()
      ..eventResults = ((soc['event_results'] as List?) ?? []).map((item) {
        final m = item is Map
            ? Map<String, dynamic>.from(item)
            : <String, dynamic>{};
        return _TriggerEventResult()
          ..eventId = m['event_id']?.toString() ?? ''
          ..eventName = m['event_name']?.toString() ?? ''
          ..stage = (m['stage'] as num?)?.toInt() ?? 0
          ..result = _capLength(m['result']?.toString() ?? '', 200);
      }).toList()
      ..characterStates = ((data['character_states'] as List?) ?? []).map((
        item,
      ) {
        final m = item is Map
            ? Map<String, dynamic>.from(item)
            : <String, dynamic>{};
        return _TriggerCharacterState()
          ..characterName = m['character_name']?.toString() ?? ''
          ..stat = m['stat']?.toString() ?? 'joy'
          ..minValue = (m['min_value'] as num?)?.toInt()
          ..maxValue = (m['max_value'] as num?)?.toInt();
      }).toList()
      ..characterRelations = ((data['character_relations'] as List?) ?? []).map(
        (item) {
          final m = item is Map
              ? Map<String, dynamic>.from(item)
              : <String, dynamic>{};
          return _TriggerCharacterRelation()
            ..charA = m['char_a']?.toString() ?? ''
            ..charB = m['char_b']?.toString() ?? ''
            ..relation = m['relation']?.toString() ?? 'affection'
            ..minValue = (m['min_value'] as num?)?.toInt()
            ..maxValue = (m['max_value'] as num?)?.toInt();
        },
      ).toList()
      ..characterLocations = ((data['character_locations'] as List?) ?? []).map(
        (item) {
          final m = item is Map
              ? Map<String, dynamic>.from(item)
              : <String, dynamic>{};
          return _TriggerCharacterLocation()
            ..characterName = m['character_name']?.toString() ?? ''
            ..locationKeyword = m['location_keyword']?.toString() ?? '';
        },
      ).toList()
      ..currentTime = (foc['time'] as String?) ?? ''
      ..requiredCharacters = ((data['required_characters'] as List?) ?? [])
          .map((e) => e.toString())
          .toList()
      ..forbiddenCharacters = ((data['forbidden_characters'] as List?) ?? [])
          .map((e) => e.toString())
          .toList();
  }

  Map<String, dynamic> _buildTriggersMap(_EventTriggers t) {
    return {
      'event_stages': t.eventStages
          .map(
            (s) => {
              'event_id': s.eventId,
              'event_name': s.eventName,
              'min_stage': s.minStage,
              'max_stage': s.maxStage,
            },
          )
          .toList(),
      'event_results': t.eventResults
          .map(
            (r) => {
              'event_id': r.eventId,
              'event_name': r.eventName,
              'stage': r.stage,
              'result': r.result,
            },
          )
          .toList(),
      'character_states': t.characterStates
          .map(
            (s) => {
              'character_name': s.characterName,
              'stat': s.stat,
              if (s.minValue != null) 'min_value': s.minValue,
              if (s.maxValue != null) 'max_value': s.maxValue,
            },
          )
          .toList(),
      'character_relations': t.characterRelations
          .map(
            (r) => {
              'char_a': r.charA,
              'char_b': r.charB,
              'relation': r.relation,
              if (r.minValue != null) 'min_value': r.minValue,
              if (r.maxValue != null) 'max_value': r.maxValue,
            },
          )
          .toList(),
      'character_locations': t.characterLocations
          .map(
            (l) => {
              'character_name': l.characterName,
              'location_keyword': l.locationKeyword,
            },
          )
          .toList(),
      'current_time': t.currentTime,
      'required_characters': t.requiredCharacters,
      'forbidden_characters': t.forbiddenCharacters,
    };
  }

  Widget _buildPaidExtractionComplete() {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2C1A),
        border: Border.all(color: Colors.greenAccent.withOpacity(0.4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle,
                color: Colors.greenAccent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                AppLocalizations.of(context).ugcExtractCompleteTitle,
                style: const TextStyle(
                  color: Colors.white,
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
            style: const TextStyle(color: Colors.white70, fontSize: 13),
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
        color: const Color(0xFF1E1E2C),
        border: Border.all(color: Colors.amberAccent.withOpacity(0.4)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).ugcExtractProgressTitle,
            style: const TextStyle(
              color: Colors.white,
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
                            ? Colors.greenAccent
                            : (isCurrent ? Colors.amberAccent : Colors.white30),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        label,
                        style: TextStyle(
                          color: isDone
                              ? Colors.white54
                              : (isCurrent ? Colors.white : Colors.white30),
                          fontSize: 13,
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      if (isCurrent && _paidExtractTotal == 0) ...[
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            color: Colors.amberAccent,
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
                            backgroundColor: Colors.white12,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Colors.amberAccent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${(progress * 100).toStringAsFixed(0)}%  $progressText',
                            style: const TextStyle(
                              color: Colors.white54,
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
                    const Padding(
                      padding: EdgeInsets.only(left: 26),
                      child: LinearProgressIndicator(
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.amberAccent,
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
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          AppLocalizations.of(context).ugcExtractWarningTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).ugcExtractWarningDesc,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 12),
            ...warnings.map(
              (w) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '- $w',
                  style: const TextStyle(
                    color: Colors.amberAccent,
                    fontSize: 13,
                  ),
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
              style: const TextStyle(color: Colors.purpleAccent),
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

  Future<void> _saveDraftToApi() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final res = await apiClient.saveContentDraft(
        _buildContentPayload(draft: true),
      );
      _contentId = res['content_id'] as String? ?? _contentId;
      _contentStatus = res['status'] as String? ?? 'draft';
      _applyCharacterIdsFromResponse(res);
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
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).ugcSaveError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _savePublishedAsDraft() async {
    if (_contentId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(
          AppLocalizations.of(context).ugcSavePublishedTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          AppLocalizations.of(context).ugcSavePublishedDesc,
          style: const TextStyle(color: Colors.white70),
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
              backgroundColor: Colors.orangeAccent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcSavePublishedButton,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);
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
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).ugcSaveError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmUnlockEdit() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(
          AppLocalizations.of(context).ugcUnlockEditTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          AppLocalizations.of(context).ugcUnlockEditDesc,
          style: const TextStyle(color: Colors.white70),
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
              backgroundColor: Colors.orangeAccent,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).ugcUnlockEditButton,
              style: const TextStyle(color: Colors.white),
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
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).ugcRegisterError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final maxChars = user.maxCharacters;
    final contextLen = _contextCtrl.text.trim().length;
    final synopsisLen = _synopsisCtrl.text.trim().length;
    final isEditing = widget.contentId != null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (didPop) return;
        if (_contentId != null) {
          try {
            if (_contentStatus == 'draft') {
              await apiClient.saveContentDraft(
                _buildContentPayload(draft: true),
              );
            } else if (_contentStatus == 'saved') {
              await apiClient.updateContent(_contentId!, _buildUpdatePayload());
            }
          } catch (_) {}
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
          backgroundColor: Colors.black,
          actions: [
            if (_isRegistrationLocked) ...[
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: Colors.cyanAccent),
                tooltip: AppLocalizations.of(context).ugcUnlockEditTooltip,
                onPressed: _isLoading ? null : _confirmUnlockEdit,
              ),
            ] else if (_isPublished && _hasChanges) ...[
              IconButton(
                icon: const Icon(
                  Icons.save_outlined,
                  color: Colors.orangeAccent,
                ),
                tooltip: AppLocalizations.of(context).ugcSavePublishedTooltip,
                onPressed: _isLoading ? null : _savePublishedAsDraft,
              ),
            ] else if (!_isPublished) ...[
              IconButton(
                icon: const Icon(Icons.save_outlined, color: Colors.cyanAccent),
                tooltip: AppLocalizations.of(context).ugcSaveTooltip,
                onPressed: _isLoading ? null : _saveDraftToApi,
              ),
            ],
            if (_contentId != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                tooltip: AppLocalizations.of(context).ugcDeleteTooltip,
                onPressed: _isLoading ? null : _confirmDeleteContent,
              ),
          ],
        ),
        body: _isLoading && widget.contentId != null && _titleCtrl.text.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: Colors.purpleAccent),
              )
            : GestureDetector(
                // 등록 상태에서 아무 항목을 탭하면 수정 잠금 해제 다이얼로그 표시
                onTap: _isRegistrationLocked ? _confirmUnlockEdit : null,
                child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                child: AbsorbPointer(
                  absorbing: _isRegistrationLocked,
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTextField(
                      label: AppLocalizations.of(context).ugcTitleLabel,
                      hint: AppLocalizations.of(context).ugcTitleHint,
                      controller: _titleCtrl,
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      label: AppLocalizations.of(context).ugcSynopsisLabel,
                      hint: AppLocalizations.of(context).ugcSynopsisHint,
                      controller: _synopsisCtrl,
                      counter: _buildCounter(synopsisLen, _kSynopsisMinLength),
                    ),
                    const SizedBox(height: 12),
                    if (user.isAdultVerified)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'NSFW (성인용 작품)',
                                style: TextStyle(color: Colors.white70, fontSize: 14),
                              ),
                              const Text(
                                '성인 전용 내용이 포함된 경우 활성화하세요.',
                                style: TextStyle(color: Colors.white38, fontSize: 11),
                              ),
                            ],
                          ),
                          Switch(
                            value: _isAdult,
                            onChanged: _editUnlocked || _contentStatus == 'draft' || _contentStatus == 'saved'
                                ? (v) => setState(() { _isAdult = v; _hasChanges = true; })
                                : null,
                            activeColor: Colors.redAccent,
                          ),
                        ],
                      ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      label: AppLocalizations.of(context).ugcContextLabel,
                      hint: AppLocalizations.of(
                        context,
                      ).ugcContextHint(_kContextMinLength),
                      controller: _contextCtrl,
                      maxLines: 6,
                      maxLength: user.contextMaxLength,
                      counter: _buildCounter(contextLen, _kContextMinLength),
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
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppLocalizations.of(context).ugcNsfwDesc,
                                style: const TextStyle(
                                  color: Colors.white54,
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
                          activeColor: Colors.redAccent,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(
                      label: AppLocalizations.of(context).ugcEraLabel,
                      hint: AppLocalizations.of(context).ugcEraHint,
                      controller: _eraCtrl,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        // 이제 if 문 없이 항상 GestureDetector와 SizedBox를 렌더링합니다.
                        GestureDetector(
                          onTap: _openCoverImagePicker, // 기본 이미지를 눌러도 이미지 피커가 열리도록 유지
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: _coverImageUrl != null
                                ? CachedNetworkImage(
                                    imageUrl: _coverImageUrl!,
                                    cacheKey: _coverImageUrl.hashCode.toString(),
                                    width: 80,
                                    height: 120,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => const Icon(
                                      Icons.broken_image,
                                      color: Colors.white24,
                                    ),
                                  )
                                : const SizedBox(
                                    width: 80,
                                    height: 120,
                                    // [방법 1] 별도 이미지 파일 없이 깔끔한 다크톤 아이콘 상자 표시
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(color: Colors.white10),
                                      child: Icon(
                                        Icons.image,
                                        color: Colors.white38,
                                        size: 24,
                                      ),
                                    ),
                                    
                                    // [방법 2] 만약 준비된 기본 이미지 파일이 있다면 아래 코드를 사용하세요.
                                    // Image.asset(
                                    //   'assets/images/default_cover.png', // 실제 에셋 경로
                                    //   width: 80,
                                    //   height: 120,
                                    //   fit: BoxFit.cover,
                                    // ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 10), // 이미지와 버튼 사이 여백 상시 유지
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: (_isLoading || _isGeneratingCover || _contentId == null)
                                ? null
                                : _openCoverImageGen,
                            icon: const Icon(
                              Icons.image_outlined,
                              color: Colors.amberAccent,
                              size: 18,
                            ),
                            label: Text(
                              _coverImageUrl != null
                                  ? AppLocalizations.of(context).ugcCoverImageExistingButton
                                  : AppLocalizations.of(context).ugcCoverImageNewButton,
                              style: const TextStyle(color: Colors.amberAccent),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.amberAccent),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                          ),
                        ),
                      ],                    ),
                    const SizedBox(height: 12),
                    if (_isPaidExtracting)
                      _buildPaidExtractionProgress()
                    else
                      Column(
                        children: [
                          if (_paidExtractionComplete)
                            _buildPaidExtractionComplete(),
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
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              color: Colors.cyanAccent,
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.auto_fix_high,
                                            color: Colors.cyanAccent,
                                            size: 18,
                                          ),
                                    label: Text(
                                      _isExtractingStructure
                                          ? AppLocalizations.of(
                                              context,
                                            ).ugcExtractingButton
                                          : AppLocalizations.of(
                                              context,
                                            ).ugcFreeExtractButton,
                                      style: const TextStyle(
                                        color: Colors.cyanAccent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: Colors.cyanAccent,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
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
                                    icon: const Icon(
                                      Icons.diamond_outlined,
                                      color: Colors.amberAccent,
                                      size: 18,
                                    ),
                                    label: Text(
                                      AppLocalizations.of(
                                        context,
                                      ).ugcPaidExtractButton,
                                      style: const TextStyle(
                                        color: Colors.amberAccent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: Colors.amberAccent,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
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
                                  AppLocalizations.of(
                                    context,
                                  ).ugcExtractionFastDesc,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppLocalizations.of(
                                    context,
                                  ).ugcExtractionPrecisionDesc,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    const SizedBox(height: 24),

                    // ── 참가자 설정 ──
                    const SizedBox(height: 20),
                    Text(
                      AppLocalizations.of(context).ugcParticipantsHeader,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(
                          AppLocalizations.of(context).ugcMaxPlayersLabel,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            color: Colors.white54,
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
                          '$_maxPlayers${AppLocalizations.of(context).ugcPlayersSuffix}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(
                            Icons.add_circle_outline,
                            color: Colors.white54,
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
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          SegmentedButton<String>(
                            segments: [
                              ButtonSegment(
                                value: 'sync',
                                label: Text(
                                  AppLocalizations.of(
                                    context,
                                  ).ugcGameModeRealtime,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              ButtonSegment(
                                value: 'async',
                                label: Text(
                                  AppLocalizations.of(context).ugcGameModeTurn,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                            selected: {_gameMode},
                            onSelectionChanged: (s) {
                              final newMode = s.first;
                              setState(() {
                                _gameMode = newMode;
                                if (newMode == 'async') {
                                  if (_turnTimeLimit == 0)
                                    _turnTimeLimit = 1;
                                  else if (_turnTimeLimit > 60)
                                    _turnTimeLimit = 60;
                                } else if (_turnTimeLimit > 1440) {
                                  _turnTimeLimit = 1440;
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
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            AppLocalizations.of(context).ugcTurnLimitLabel,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          SizedBox(
                            width: 180,
                            child: Slider(
                              value: _turnTimeLimit.toDouble(),
                              min: _gameMode == 'async' ? 1.0 : 0.0,
                              max: _gameMode == 'async' ? 60.0 : 1440.0,
                              divisions: _gameMode == 'async' ? 59 : 48,
                              label: _formatTimeLimit(_turnTimeLimit),
                              onChanged: (v) => setState(() {
                                _turnTimeLimit = v.round();
                                _scheduleSave();
                              }),
                            ),
                          ),
                          Text(
                            _formatTimeLimit(_turnTimeLimit),
                            style: const TextStyle(
                              color: Colors.white70,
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
                              AppLocalizations.of(
                                context,
                              ).ugcTimeoutChangeLabel,
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 13,
                              ),
                            ),
                            const Spacer(),
                            DropdownButton<String>(
                              value: _timeoutChange,
                              dropdownColor: const Color(0xFF1E1E2C),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                              underline: const SizedBox(),
                              items: [
                                DropdownMenuItem(
                                  value: 'none',
                                  child: Text(
                                    AppLocalizations.of(
                                      context,
                                    ).ugcTimeoutChangeNone,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'minor',
                                  child: Text(
                                    AppLocalizations.of(
                                      context,
                                    ).ugcTimeoutChangeMinor,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'moderate',
                                  child: Text(
                                    AppLocalizations.of(
                                      context,
                                    ).ugcTimeoutChangeModerate,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'drastic',
                                  child: Text(
                                    AppLocalizations.of(
                                      context,
                                    ).ugcTimeoutChangeDrastic,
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
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                AppLocalizations.of(context).ugcGameRulesLabel,
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${_gameRulesCtrl.text.length}/300',
                                style: const TextStyle(
                                  color: Colors.white38,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _gameRulesCtrl,
                            maxLength: 300,
                            maxLines: 3,
                            onChanged: (_) => setState(() {
                              _scheduleSave();
                            }),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            decoration: InputDecoration(
                              hintText: AppLocalizations.of(
                                context,
                              ).ugcGameRulesHint,
                              hintStyle: const TextStyle(
                                color: Colors.white24,
                                fontSize: 12,
                              ),
                              counterText: '',
                              filled: true,
                              fillColor: const Color(0xFF1E1E2C),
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
                        ],
                      ),
                      const SizedBox(height: 12),
                      // 게임 개시 후 입장 가능여부
                      Row(
                        children: [
                          Text(
                            AppLocalizations.of(context).ugcLateJoinLabel,
                            style: const TextStyle(
                              color: Colors.white54,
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
                            activeColor: Colors.cyanAccent,
                          ),
                          Text(
                            _allowLateJoin
                                ? AppLocalizations.of(context).possible
                                : AppLocalizations.of(context).impossible,
                            style: const TextStyle(
                              color: Colors.white70,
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
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          DropdownButton<int>(
                            value: _partySizeLimit,
                            dropdownColor: const Color(0xFF1E1E2C),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                            underline: const SizedBox(),
                            items: [
                              DropdownMenuItem(
                                value: 1,
                                child: Text(
                                  AppLocalizations.of(context).ugcPartySoloPlay,
                                ),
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
                            style: const TextStyle(
                              color: Colors.white54,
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
                            activeColor: Colors.cyanAccent,
                          ),
                          Text(
                            _allowPartyChange
                                ? AppLocalizations.of(context).possible
                                : AppLocalizations.of(context).impossible,
                            style: const TextStyle(
                              color: Colors.white70,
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppLocalizations.of(
                                          context,
                                        ).ugcIndividualActivityLabel,
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        AppLocalizations.of(
                                          context,
                                        ).ugcIndividualActivityDesc,
                                        style: TextStyle(
                                          color: Colors.white38,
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
                                  activeColor: Colors.cyanAccent,
                                ),
                                Text(
                                  _individualActivityAllowed
                                      ? AppLocalizations.of(context).possible
                                      : AppLocalizations.of(context).impossible,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            // 일시 솔로 전환 허용 (individual_activity_allowed = true 시 활성)
                            Padding(
                              padding: const EdgeInsets.only(left: 16, top: 8),
                              child: Opacity(
                                opacity: _individualActivityAllowed
                                    ? 1.0
                                    : 0.35,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppLocalizations.of(
                                              context,
                                            ).ugcTempSoloLabel,
                                            style: TextStyle(
                                              color: Colors.white54,
                                              fontSize: 13,
                                            ),
                                          ),
                                          Text(
                                            AppLocalizations.of(
                                              context,
                                            ).ugcTempSoloDesc,
                                            style: TextStyle(
                                              color: Colors.white38,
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
                                      activeColor: Colors.cyanAccent,
                                    ),
                                    Text(
                                      _tempSoloAllowed
                                          ? AppLocalizations.of(
                                              context,
                                            ).possible
                                          : AppLocalizations.of(
                                              context,
                                            ).impossible,
                                      style: const TextStyle(
                                        color: Colors.white70,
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
                            AppLocalizations.of(
                              context,
                            ).ugcCharacterSelectionLabel,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          SegmentedButton<String>(
                            segments: [
                              ButtonSegment(
                                value: 'player',
                                label: Text(
                                  AppLocalizations.of(
                                    context,
                                  ).ugcCharacterSelectionPlayer,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              ButtonSegment(
                                value: 'random',
                                label: Text(
                                  AppLocalizations.of(
                                    context,
                                  ).ugcCharacterSelectionRandom,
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
                      // 캐릭터 선택 공개여부
                      Row(
                        children: [
                          Text(
                            AppLocalizations.of(
                              context,
                            ).ugcCharacterPublicLabel,
                            style: const TextStyle(
                              color: Colors.white54,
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
                            activeThumbColor: Colors.cyanAccent,
                          ),
                          Text(
                            _characterSelectionPublic
                                ? AppLocalizations.of(context).public
                                : AppLocalizations.of(context).private,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 24),

                    // 캐릭터 섹션
                    _buildSectionHeader(
                      AppLocalizations.of(context).ugcCharactersSection,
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
                      itemBuilder: (ctx, i) => _buildCharacterCard(i),
                    ),

                    const SizedBox(height: 24),

                    // 인물관계 섹션
                    _buildSectionHeader(
                      AppLocalizations.of(context).ugcRelationshipsSection,
                      '${_relationships.length}${AppLocalizations.of(context).ugcCountSuffix}',
                      () => setState(
                        () => _relationships.add(_RelationshipInput()),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._relationships.asMap().entries.map(
                      (e) => _buildRelationshipCard(e.key),
                    ),

                    const SizedBox(height: 24),

                    // 사건 섹션
                    _buildSectionHeader(
                      AppLocalizations.of(context).ugcEventsSection,
                      '${_events.length}${AppLocalizations.of(context).ugcCountSuffix}',
                      () => setState(
                        () => _events.add(
                          _EventInput()
                            ..expandedFields.addAll(['description', 'summary']),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._events.asMap().entries.map(
                      (e) => _buildEventCard(e.key),
                    ),

                    const SizedBox(height: 24),

                    // 오디오 설정 섹션
                    _buildAudioSettingsSection(),

                    const SizedBox(height: 32),
                    if (_evalResult == null)
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _requestEvaluation,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.purpleAccent.withOpacity(
                              0.6,
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  AppLocalizations.of(context).ugcEvalButton,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      )
                    else
                      _buildResultCard(),
                  ],
                ),
                ),
              ),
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
      return;
    }
    if (item['owned'] == true) {
      setState(() => onConfirm(item));
      _scheduleSave();
      return;
    }
    // 미구입 항목 — 구매 팝업
    final shopItemId = item['shop_item_id'] as String?;
    final purchase = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: Text(
          AppLocalizations.of(context).ugcUnownedItemsTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(
                context,
              ).ugcUnownedItemMsg(item['name'] ?? ''),
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            if (item['gem_cost'] != null) ...[
              const SizedBox(height: 8),
              Text(
                '${AppLocalizations.of(context).ugcUnownedItemPriceLabel} ${item['gem_cost']}',
                style: const TextStyle(color: Colors.cyanAccent, fontSize: 13),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: const TextStyle(color: Colors.white54),
            ),
          ),
          if (shopItemId != null)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyanAccent,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                AppLocalizations.of(context).ugcUnownedItemPurchase,
                style: const TextStyle(color: Colors.black),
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
            backgroundColor: Colors.green.shade700,
          ),
        );
      } on DioException catch (e) {
        if (!mounted) return;
        final msg = (e.error is ApiException)
            ? (e.error as ApiException).message
            : AppLocalizations.of(context).ugcUnownedItemPurchaseError;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Widget _buildBgmDropdown(
    Map<String, dynamic>? selected,
    void Function(Map<String, dynamic>?) onSelect,
  ) {
    final currentId = selected?['item_id'] as String?;
    return DropdownButton<String?>(
      value: currentId,
      isExpanded: true,
      dropdownColor: const Color(0xFF2A2A3C),
      style: const TextStyle(color: Colors.white70, fontSize: 13),
      underline: const SizedBox(),
      hint: Text(
        AppLocalizations.of(context).ugcBgmNone,
        style: const TextStyle(color: Colors.white38, fontSize: 13),
      ),
      items: [
        DropdownMenuItem<String?>(
          value: null,
          child: Text(AppLocalizations.of(context).ugcBgmNone),
        ),
        for (final item in _audioCatalog)
          DropdownMenuItem<String?>(
            value: item['item_id'] as String?,
            child: Row(
              children: [
                if (item['owned'] != true)
                  const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(
                      Icons.lock_outline,
                      size: 12,
                      color: Colors.orangeAccent,
                    ),
                  ),
                Expanded(
                  child: Text(
                    item['name'] as String? ?? '',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: item['owned'] == true
                          ? Colors.white70
                          : Colors.white38,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
      onChanged: (selectedId) {
        final item = selectedId == null
            ? null
            : _audioCatalog.firstWhere(
                (i) => i['item_id'] == selectedId,
                orElse: () => <String, dynamic>{},
              );
        _onSelectCatalogItem(item?.isEmpty == true ? null : item, onSelect);
      },
    );
  }

  Widget _buildAudioSettingsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppLocalizations.of(context).ugcAudioSection,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E2C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).ugcMainThemeBgm,
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 4),
              _buildBgmDropdown(_themeBgmItem, (v) => _themeBgmItem = v),
              if (_audioCatalog.isEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    AppLocalizations.of(context).ugcBgmShopNote,
                    style: TextStyle(color: Colors.white24, fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, String count, VoidCallback? onAdd) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const Spacer(),
        Text(
          count,
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        if (onAdd != null)
          IconButton(
            icon: const Icon(
              Icons.add_circle_outline,
              color: Colors.purpleAccent,
              size: 20,
            ),
            onPressed: onAdd,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
      ],
    );
  }

  Widget _buildRelationshipCard(int i) {
    final r = _relationships[i];
    final subjectLabel = r.charA.isNotEmpty ? r.charA : '?';
    final targetLabel = r.charB.isNotEmpty
        ? r.charB
        : '?';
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
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        dropdownColor: const Color(0xFF2A2A3C),
        style: const TextStyle(
          color: Colors.white,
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
      color: const Color(0xFF1E1E2C),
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
                          color: Colors.purpleAccent,
                          onChanged: (v) {
                            r.charA = v ?? '';
                          },
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.arrow_forward,
                          color: Colors.white38,
                          size: 14,
                        ),
                      ),
                      Flexible(
                        child: relCharDropdown(
                          value: r.charB,
                          hintLabel: targetLabel,
                          color: Colors.cyanAccent,
                          onChanged: (v) {
                            r.charB = v ?? '';
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: Colors.redAccent,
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
              activeColor: Colors.purpleAccent,
              onChanged: (v) => setState(() => r.affection = v),
            ),
            _buildRelationshipSlider(
              label: AppLocalizations.of(context).ugcRelationshipHostility,
              value: r.hostility,
              activeColor: Colors.redAccent,
              onChanged: (v) => setState(() => r.hostility = v),
            ),
            _buildRelationshipSlider(
              label: AppLocalizations.of(context).ugcRelationshipTrust,
              value: r.trust,
              activeColor: Colors.cyanAccent,
              onChanged: (v) => setState(() => r.trust = v),
            ),
            _buildRelationshipSlider(
              label: AppLocalizations.of(context).ugcRelationshipFear,
              value: r.fear,
              activeColor: Colors.orangeAccent,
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
            style: const TextStyle(color: Colors.white54, fontSize: 12),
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
            style: const TextStyle(color: Colors.white70, fontSize: 12),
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
      color: const Color(0xFF1E1E2C),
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
                    label: AppLocalizations.of(context).ugcEventNameLabel,
                    hint: AppLocalizations.of(context).ugcEventNameHint,
                    initialValue: ev.name,
                    onChanged: (v) => ev.name = v,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close,
                    color: Colors.redAccent,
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
                  color: const Color(0xFF2A2A3C),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add, size: 14, color: Colors.white24),
                        const SizedBox(width: 4),
                        Text(
                          AppLocalizations.of(context).ugcAddFieldButton,
                          style: const TextStyle(
                            color: Colors.white38,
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
                            style: const TextStyle(
                              color: Colors.white70,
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
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Chip(
                    label: Text(
                      ev.stageRange.join(' → '),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                    backgroundColor: Colors.white10,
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
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
                DropdownButton<EventPriority>(
                  value: ev.priority,
                  dropdownColor: const Color(0xFF2A2A3C),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                  underline: const SizedBox(),
                  items: EventPriority.values
                      .map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text('${p.index} ${p.label}'),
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
            Builder(
              builder: (context) {
                final charNames = _characters
                    .map((c) => c.name.trim())
                    .where((n) => n.isNotEmpty)
                    .toList();
                if (charNames.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Text(
                      AppLocalizations.of(context).ugcEventOnstageChars,
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: charNames.map((name) {
                        final selected = ev.onstageCharacters.contains(name);
                        return FilterChip(
                          label: Text(
                            name,
                            style: const TextStyle(fontSize: 12),
                          ),
                          selected: selected,
                          onSelected: (on) {
                            setState(() {
                              if (on) {
                                ev.onstageCharacters.add(name);
                              } else {
                                ev.onstageCharacters.remove(name);
                              }
                            });
                            _scheduleSave();
                          },
                          selectedColor: Colors.purpleAccent.withOpacity(0.3),
                          backgroundColor: const Color(0xFF2A2A3C),
                          labelStyle: TextStyle(
                            color: selected
                                ? Colors.purpleAccent
                                : Colors.white54,
                          ),
                          side: BorderSide(
                            color: selected
                                ? Colors.purpleAccent
                                : Colors.white24,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                );
              },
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
      ('stress', '스트레스'),
      ('madness', '광기'),
      ('lethargy', '무기력'),
      ('stamina', '체력'),
      ('fatigue', '피로'),
      ('injury', '부상'),
    ];
    const relationOptions = [
      ('affection', '호의'),
      ('hostility', '악의'),
      ('trust', '신뢰'),
      ('fear', '두려움'),
    ];

    final stageItems = EventStage.values
        .map(
          (s) => DropdownMenuItem<int>(
            value: s.index,
            child: Text('${s.index} ${s.label}'),
          ),
        )
        .toList();

    Widget subHeader(String title, VoidCallback onAdd) => Row(
      children: [
        Text(
          title,
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
        const Spacer(),
        GestureDetector(
          onTap: onAdd,
          child: const Icon(
            Icons.add_circle_outline,
            color: Colors.purpleAccent,
            size: 16,
          ),
        ),
      ],
    );

    Widget noCondition() => Padding(
      padding: EdgeInsets.symmetric(vertical: 2),
      child: Text(
        AppLocalizations.of(context).ugcEventTriggersNoCondition,
        style: const TextStyle(color: Colors.white24, fontSize: 11),
      ),
    );

    Widget deleteBtn(VoidCallback onDelete) => GestureDetector(
      onTap: onDelete,
      child: const Icon(Icons.close, color: Colors.redAccent, size: 14),
    );

    DropdownButton<String> charDropdown(
      String value,
      ValueChanged<String?> onChanged,
    ) => DropdownButton<String>(
      value: charNames.contains(value) ? value : null,
      hint: Text(
        AppLocalizations.of(context).ugcTriggerCharDropdown,
        style: const TextStyle(color: Colors.white24, fontSize: 12),
      ),
      dropdownColor: const Color(0xFF2A2A3C),
      style: const TextStyle(color: Colors.white70, fontSize: 12),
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
        style: const TextStyle(color: Colors.white24, fontSize: 12),
      ),
      dropdownColor: const Color(0xFF2A2A3C),
      style: const TextStyle(color: Colors.white70, fontSize: 12),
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
            style: const TextStyle(color: Colors.white, fontSize: 12),
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Colors.white24, fontSize: 11),
              filled: true,
              fillColor: const Color(0xFF2A2A2A),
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
        iconColor: Colors.white38,
        collapsedIconColor: Colors.white38,
        collapsedBackgroundColor: Colors.transparent,
        backgroundColor: Colors.transparent,
        title: Text(
          AppLocalizations.of(context).ugcEventTriggersTitle,
          style: const TextStyle(color: Colors.white54, fontSize: 12),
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
                      dropdownColor: const Color(0xFF2A2A3C),
                      style: const TextStyle(
                        color: Colors.white70,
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
                    const Text(
                      '~',
                      style: TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                    DropdownButton<int>(
                      value: item.maxStage,
                      dropdownColor: const Color(0xFF2A2A3C),
                      style: const TextStyle(
                        color: Colors.white70,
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
                          dropdownColor: const Color(0xFF2A2A3C),
                          style: const TextStyle(
                            color: Colors.white70,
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
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      maxLength: 200,
                      maxLines: 1,
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(
                          context,
                        ).ugcTriggerResultHint,
                        hintStyle: TextStyle(
                          color: Colors.white24,
                          fontSize: 11,
                        ),
                        filled: true,
                        fillColor: Color(0xFF2A2A2A),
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
                      dropdownColor: const Color(0xFF2A2A3C),
                      style: const TextStyle(
                        color: Colors.white70,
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
                      dropdownColor: const Color(0xFF2A2A3C),
                      style: const TextStyle(
                        color: Colors.white70,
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
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                        decoration: InputDecoration(
                          hintText: AppLocalizations.of(
                            context,
                          ).ugcTriggerLocationHint,
                          hintStyle: TextStyle(
                            color: Colors.white24,
                            fontSize: 11,
                          ),
                          filled: true,
                          fillColor: Color(0xFF2A2A2A),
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
                style: const TextStyle(color: Colors.white38, fontSize: 11),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  initialValue: ev.triggers.currentTime,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).ugcTriggerTimeHint,
                    hintStyle: TextStyle(color: Colors.white24, fontSize: 11),
                    filled: true,
                    fillColor: Color(0xFF2A2A2A),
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
              style: const TextStyle(color: Colors.white38, fontSize: 11),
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
                  selectedColor: Colors.greenAccent.withOpacity(0.2),
                  backgroundColor: const Color(0xFF2A2A3C),
                  labelStyle: TextStyle(
                    color: selected ? Colors.greenAccent : Colors.white54,
                  ),
                  side: BorderSide(
                    color: selected ? Colors.greenAccent : Colors.white24,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
            const SizedBox(height: 4),
            Text(
              AppLocalizations.of(context).ugcEventTriggersForbiddenChars,
              style: const TextStyle(color: Colors.white38, fontSize: 11),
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
                  selectedColor: Colors.redAccent.withOpacity(0.2),
                  backgroundColor: const Color(0xFF2A2A3C),
                  labelStyle: TextStyle(
                    color: selected ? Colors.redAccent : Colors.white54,
                  ),
                  side: BorderSide(
                    color: selected ? Colors.redAccent : Colors.white24,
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
      color: const Color(0xFF1E1E2C),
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
                      ? '캐릭터 ${i + 1}'
                      : c.name.trim(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                if (_characters.length > 1)
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert,
                      color: Colors.white54,
                      size: 20,
                    ),
                    color: const Color(0xFF2A2A3C),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onSelected: (action) {
                      if (action == 'delete') {
                        setState(() => _characters.removeAt(i));
                      } else if (action == 'merge') {
                        _mergeCharacter(i);
                      }
                    },
                    itemBuilder: (_) => [
                      if (c.characterId != null &&
                          c.characterId!.isNotEmpty &&
                          _characters.any((other) =>
                              other != c &&
                              other.characterId != null &&
                              other.characterId!.isNotEmpty))
                        PopupMenuItem(
                          value: 'merge',
                          child: Row(
                            children: [
                              const Icon(Icons.merge_type,
                                  size: 18, color: Colors.cyanAccent),
                              const SizedBox(width: 8),
                              Text(
                                AppLocalizations.of(context).ugcCharMergeAction,
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(Icons.delete_outline,
                                size: 18, color: Colors.redAccent),
                            const SizedBox(width: 8),
                            Text(
                              AppLocalizations.of(context).ugcCharDeleteAction,
                              style: const TextStyle(color: Colors.redAccent),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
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
                      color: const Color(0xFF2A2A2A),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (c.imageUrl != null && c.imageUrl!.isNotEmpty)
                            ? Colors.cyanAccent.withOpacity(0.4)
                            : Colors.white12,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: c.imageUrl == null || c.imageUrl!.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person,
                                  color: Colors.white24,
                                  size: 32,
                                ),
                                SizedBox(height: 4),
                                Icon(
                                  Icons.add_circle_outline,
                                  color: Colors.white24,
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
                                errorWidget: (_, __, ___) => const Icon(
                                  Icons.broken_image,
                                  color: Colors.white24,
                                  size: 36,
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  color: Colors.black45,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                  ),
                                  child: const Icon(
                                    Icons.edit,
                                    color: Colors.white70,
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
                        onPressed: (_isLoading || _generatingCharacterIndices.contains(i))
                            ? null
                            : () => _openImageGen(i),
                        icon: const Icon(
                          Icons.auto_awesome,
                          color: Colors.cyanAccent,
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
                          style: const TextStyle(
                            color: Colors.cyanAccent,
                            fontSize: 12,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.cyanAccent),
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
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    activeColor: Colors.purpleAccent,
                                    side: const BorderSide(color: Colors.white38),
                                    onChanged: (_) {},
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                '주인공',
                                style: TextStyle(
                                  color: Colors.white70,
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
                                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        activeColor: Colors.cyanAccent,
                                        side: const BorderSide(color: Colors.white38),
                                        onChanged: (_) {},
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppLocalizations.of(context).ugcPlayableLabel,
                                    style: const TextStyle(
                                      color: Colors.white70,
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
                                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        activeColor: Colors.orangeAccent,
                                        side: const BorderSide(color: Colors.white38),
                                        onChanged: (_) {},
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppLocalizations.of(context).ugcRequiredAppearanceLabel,
                                    style: const TextStyle(
                                      color: Colors.white70,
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
                      (t) => Chip(
                        label: Text(
                          t,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                        backgroundColor: Colors.white10,
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
                DropdownButton<String>(
                  value: c.gender,
                  dropdownColor: const Color(0xFF2A2A3C),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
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
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
                DropdownButton<String>(
                  value: c.ageGroup,
                  dropdownColor: const Color(0xFF2A2A3C),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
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
                  color: Colors.white38,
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
                  color: const Color(0xFF2A2A3C),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add, size: 14, color: Colors.white24),
                        const SizedBox(width: 4),
                        Text(
                          AppLocalizations.of(context).ugcAddFieldButton,
                          style: const TextStyle(
                            color: Colors.white38,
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
                            style: const TextStyle(
                              color: Colors.white70,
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
                color: Colors.white38,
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
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
                DropdownButton<String>(
                  value: c.voiceSettings.tone,
                  dropdownColor: const Color(0xFF2A2A3C),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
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
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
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
                    activeColor: Colors.purpleAccent,
                    inactiveColor: Colors.white24,
                    onChanged: (v) {
                      setState(
                        () => c.voiceSettings.pitch = double.parse(
                          v.toStringAsFixed(1),
                        ),
                      );
                      _scheduleSave();
                    },
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    c.voiceSettings.pitch > 0
                        ? '+${c.voiceSettings.pitch.toStringAsFixed(1)}'
                        : c.voiceSettings.pitch.toStringAsFixed(1),
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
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
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: c.voiceSettings.speed,
                    min: 0.85,
                    max: 1.15,
                    divisions: 30,
                    label: c.voiceSettings.speed.toStringAsFixed(2),
                    activeColor: Colors.cyanAccent,
                    inactiveColor: Colors.white24,
                    onChanged: (v) {
                      setState(
                        () => c.voiceSettings.speed = double.parse(
                          v.toStringAsFixed(2),
                        ),
                      );
                      _scheduleSave();
                    },
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text(
                    c.voiceSettings.speed.toStringAsFixed(2),
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
            // 감정별 BGM
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).ugcEmotionBgmTitle,
              style: const TextStyle(
                color: Colors.white38,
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
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _buildBgmDropdown(c.emotionBgmItems[emotion], (v) {
                        c.emotionBgmItems[emotion] = v;
                      }),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineField({
    required String label,
    required String hint,
    required String initialValue,
    required ValueChanged<String> onChanged,
    VoidCallback? onDelete,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: onDelete != null ? 68 : 80,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ),
        Expanded(
          child: TextFormField(
            initialValue: initialValue,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
              filled: true,
              fillColor: const Color(0xFF2A2A2A),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (value) {
              onChanged(value);
              _scheduleSave();
            },
          ),
        ),
        if (onDelete != null)
          GestureDetector(
            onTap: onDelete,
            child: const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(Icons.close, color: Colors.white24, size: 16),
            ),
          ),
      ],
    );
  }

  Widget _buildCounter(int current, int minimum) {
    final ok = current >= minimum;
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        '$current / $minimum${AppLocalizations.of(context).ugcTimeLimitMinSuffix} 이상',
        style: TextStyle(
          color: ok ? Colors.greenAccent : Colors.redAccent,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    int maxLines = 1,
    int? maxLength,
    Widget? counter,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: maxLines,
          maxLength: maxLength,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
            filled: true,
            fillColor: const Color(0xFF1E1E1E),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (counter != null) ...[const SizedBox(height: 4), counter],
      ],
    );
  }

  Widget _buildResultCard() {
    final int total = _evalResult!['total'] as int? ?? 0;
    final bool isPass = total >= 60;
    final bool isMasterpiece = total >= 90;
    final bool isAppropriate = _isAppropriate != false;
    final bool canRegister = isPass && isAppropriate;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMasterpiece
              ? Colors.cyanAccent
              : (isPass ? Colors.purpleAccent : Colors.redAccent),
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
                  ? Colors.cyanAccent
                  : (isPass ? Colors.greenAccent : Colors.redAccent),
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '$total / 100',
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.bold,
              color: Colors.white,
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
          if (_isAppropriate != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('콘텐츠 적합성', style: TextStyle(color: Colors.white70)),
                Row(
                  children: [
                    Icon(
                      isAppropriate ? Icons.check_circle : Icons.cancel,
                      color: isAppropriate ? Colors.greenAccent : Colors.redAccent,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isAppropriate ? '적합' : '부적합',
                      style: TextStyle(
                        color: isAppropriate ? Colors.greenAccent : Colors.redAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          const SizedBox(height: 24),
          if (canRegister) ...[
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _registerContent,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purpleAccent,
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        AppLocalizations.of(context).ugcEvalRegisterButton,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ] else
            Column(
              children: [
                const SizedBox(height: 8),
                if (!isAppropriate)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      '비성인작에 성인 전용 내용이 포함되어 등록할 수 없습니다.\nNSFW 설정을 확인해 주세요.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.redAccent, fontSize: 12),
                    ),
                  ),
                if (_nextEvaluationAt != null) ...[
                  Text(
                    AppLocalizations.of(context).ugcEvalReevalTimeLabel,
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatNextEvalTime(_nextEvaluationAt!),
                    style: const TextStyle(
                      color: Colors.amberAccent,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ] else
                  Text(
                    AppLocalizations.of(context).ugcEvalReevalLater,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
              ],
            ),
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
          Text(label, style: const TextStyle(color: Colors.white70)),
          Text(
            '${score ?? 0}${AppLocalizations.of(context).ugcEvalScoreSuffix}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaPickerDialog extends StatelessWidget {
  final List<Map<String, dynamic>> images;
  const _MediaPickerDialog({required this.images});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1E1E2C),
      insetPadding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              AppLocalizations.of(context).ugcMediaPickerTitle,
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (images.isEmpty)
            Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                AppLocalizations.of(context).ugcMediaPickerEmpty,
                style: TextStyle(color: Colors.white54),
              ),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.5,
              ),
              child: GridView.builder(
                padding: const EdgeInsets.all(12),
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 0.75,
                ),
                itemCount: images.length,
                itemBuilder: (ctx, idx) {
                  final url = images[idx]['url'] as String? ?? '';
                  return GestureDetector(
                    onTap: () => Navigator.pop(ctx, url),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: url,
                        cacheKey: images[idx]['id'] as String?,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(
                          color: Colors.black26,
                          child: const Icon(
                            Icons.broken_image,
                            color: Colors.white24,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                AppLocalizations.of(context).cancel,
                style: const TextStyle(color: Colors.white54),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
