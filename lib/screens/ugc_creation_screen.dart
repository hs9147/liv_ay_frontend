import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../core/ugc_pref_keys.dart';
import '../models/event_enums.dart';
import '../providers/user_provider.dart';
import 'image_generation_screen.dart';

const _kContextMinLength = 50;
const _kSynopsisMinLength = 20;
const _kContextGemThreshold = 5000;

const _kPrefTitle = kPrefUgcTitle;
const _kPrefSynopsis = kPrefUgcSynopsis;
const _kPrefContext = kPrefUgcContext;
const _kPrefContentId = kPrefUgcContentId;
const _kPrefCharacters = kPrefUgcCharacters;
const _kPrefRelationships = kPrefUgcRelationships;
const _kPrefEvents = kPrefUgcEvents;

class _VoiceSettings {
  String tone = '활발'; // 활발|냉정|다정|병약|차분|거침|고상|신비
  double pitch = 0.0;   // -3 ~ +3
  double speed = 1.0;   // 0.85 ~ 1.15
}

class _CharacterInput {
  // Static fields
  String name;
  String personality;
  String speechStyle;
  String gender;
  String ageGroup;
  String appearance;
  String face;
  String bodyType;
  String skinTone;
  String atmosphere;
  String hidden;
  String forbidden;
  String talent;
  String? imageUrl;
  String? characterId;
  // Behavioral fields
  String background;
  String goals;
  String plans;
  String tasks;
  String values;
  String restrictions;
  String desires;
  String abilities;
  String trauma;
  // Audio
  final _VoiceSettings voiceSettings = _VoiceSettings();
  final Map<String, Map<String, dynamic>?> emotionBgmItems = {
    '희': null, '노': null, '애': null, '락': null,
  };
  // Multiplayer fields
  bool requiredAppearance = false;
  bool isPlayable = true;

  _CharacterInput({
    this.name = '',
    this.personality = '',
    this.speechStyle = '',
    this.gender = 'unknown',
    this.ageGroup = '성인',
    this.appearance = '',
    this.face = '',
    this.bodyType = '',
    this.skinTone = '',
    this.atmosphere = '',
    this.hidden = '',
    this.forbidden = '',
    this.talent = '',
    this.imageUrl,
    this.characterId,
    this.background = '',
    this.goals = '',
    this.plans = '',
    this.tasks = '',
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
  int affection = 50;  // 호의 0-100
  int hostility = 0;   // 악의 0-100
  int trust = 0;       // 신뢰 0-100
  int fear = 0;        // 두려움 0-100
}

class _TriggerEventStage {
  String eventId = '';
  String eventName = '';
  int stage = 0;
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
  String relation = '호의';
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
  String name = '';
  String description = '';
  _EventTriggers triggers = _EventTriggers();
  EventPriority priority = EventPriority.main;  // 0=긴급 1=메인 2=서브 3=일상
  List<String> requiredCharacters = [];
}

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
  final _gameRulesCtrl = TextEditingController();

  final List<_CharacterInput> _characters = [_CharacterInput()];
  final List<_RelationshipInput> _relationships = [];
  final List<_EventInput> _events = [];

  bool _isLoading = false;
  bool _isExtractingStructure = false;
  bool _isPublished = false;
  bool _hasChanges = false;
  String? _draftContentId;
  String _contentStatus = 'draft';
  Map<String, dynamic>? _evalResult;
  Timer? _saveTimer;
  int _structureRevision = 0;
  int _maxPlayers = 1;
  String _gameMode = 'sync';
  int _turnTimeLimit = 0;
  String _timeoutChange = 'none';
  bool _allowLateJoin = false;
  int _partySizeLimit = 1;
  bool _allowPartyChange = false;
  String _characterSelection = 'player';
  bool _characterSelectionPublic = true;
  String? _coverImageUrl;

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
    } catch (_) {}
  }

  void _applyAudioRecommendations(Map<String, dynamic> recs) {
    final themeItemId = recs['theme_bgm_item_id'] as String?;
    if (themeItemId != null) {
      final item = _audioCatalog.where(
          (i) => (i['shop_item_id'] as String?) == themeItemId).firstOrNull;
      if (item != null) _themeBgmItem = item;
    }
    // character voice settings
    const validTones = ['활발', '냉정', '다정', '병약', '차분', '거침', '고상', '신비'];
    const validAges = ['소년', '청년', '성인', '고령'];
    final voices = recs['character_voices'] as Map? ?? {};
    for (final entry in voices.entries) {
      final idx = _characters.indexWhere((c) => c.name == entry.key);
      if (idx >= 0) {
        final v = entry.value;
        final tone = v is Map ? (v['tone'] as String? ?? '활발') : (v as String? ?? '활발');
        final age = v is Map ? (v['age_group'] as String? ?? '성인') : '성인';
        _characters[idx].voiceSettings.tone = validTones.contains(tone) ? tone : '활발';
        _characters[idx].ageGroup = validAges.contains(age) ? age : '성인';
      }
    }
  }

  /// 미구입 선택 항목 존재 시 사용자에게 확인. true → 계속 진행, false → 취소
  Future<bool> _confirmUnownedItems() async {
    final unowned = _selectedUnownedItems();
    if (unowned.isEmpty) return true;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('미구입 상품 포함', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '선택한 오디오 항목 중 구매하지 않은 상품이 있습니다.\n사용 불가 항목을 제외하고 진행하시겠습니까?',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            ...unowned.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline, color: Colors.orangeAccent, size: 14),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${item[\'_label\']}: ${item[\'name\'] ?? \'\'}',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ),
                ],
              ),
            )),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('제외하고 진행', style: TextStyle(color: Colors.white)),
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
    if (_draftContentId != null) {
      await prefs.setString(_kPrefContentId, _draftContentId!);
    }
  }

  Future<void> _loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final title = prefs.getString(_kPrefTitle);
    if (title == null || title.isEmpty) return;
    if (!mounted) return;

    _titleCtrl.text = title;
    _synopsisCtrl.text = prefs.getString(_kPrefSynopsis) ?? '';
    _contextCtrl.text = prefs.getString(_kPrefContext) ?? '';
    _draftContentId = prefs.getString(_kPrefContentId);
    _restoreDraftStructure(
      charactersJson: prefs.getString(_kPrefCharacters),
      relationshipsJson: prefs.getString(_kPrefRelationships),
      eventsJson: prefs.getString(_kPrefEvents),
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

  Future<void> _loadExistingContent() async {
    setState(() => _isLoading = true);
    try {
      final data = await apiClient.getMyContentDetail(widget.contentId!);
      if (!mounted) return;
      _titleCtrl.text = data['title'] as String? ?? '';
      _synopsisCtrl.text = data['synopsis'] as String? ?? '';
      _contextCtrl.text = data['context'] as String? ?? '';
      _draftContentId = widget.contentId;
      _contentStatus = data['status'] as String? ??
          ((data['is_published'] as bool? ?? false) ? 'published' : 'saved');
      _isPublished = _contentStatus == 'published';

      final chars =
          (data['characters'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      if (chars.isNotEmpty) {
        _characters.clear();
        for (final c in chars) {
          final st = (c['static'] ?? c['external']) as Map<String, dynamic>? ?? {};
          final beh = (c['behavioral'] ?? c['internal']) as Map<String, dynamic>? ?? {};
          final dyn = (c['dynamic'] ?? c['internal']) as Map<String, dynamic>? ?? {};
          _characters.add(_CharacterInput(
            name: _asString(st['name']),
            gender: st['gender'] as String? ?? 'unknown',
            personality: _asString(st['personality']),
            speechStyle: _asString(st['speech_style']),
            appearance: _asString(st['appearance']),
            face: _asString(st['face']),
            bodyType: _asString(st['body_type']),
            skinTone: _asString(st['skin_tone']),
            atmosphere: _asString(st['atmosphere']),
            hidden: _asString(st['hidden']),
            forbidden: _asString(st['forbidden']),
            talent: _asString(st['talent']),
            imageUrl: st['base_image_url'] as String?,
            characterId: c['character_id'] as String?,
            ageGroup: st['age_group'] as String? ?? '성인',
            background: _asString(beh['background']),
            goals: _asString(beh['goals'] ?? beh['purpose']),
            plans: _asString(beh['plans']),
            tasks: _asString(beh['tasks']),
            values: _asString(beh['values'] ?? dyn['values']),
            restrictions: _asString(beh['restrictions']),
            desires: _asString(beh['desires']),
            abilities: _asString(beh['abilities']),
            trauma: _asString(beh['trauma']),
          ));
        }
      }

      final rels =
          (data['character_relationships'] as List?)
                  ?.cast<Map<String, dynamic>>() ??
              [];
      if (rels.isNotEmpty) {
        _relationships.clear();
        for (final r in rels) {
          final rel = _RelationshipInput();
          rel.charA = r['char_a'] as String? ?? '';
          rel.charB = r['char_b'] as String? ?? '';
          rel.affection = (r['affection'] ?? r['favor']) as int? ?? 50;
          rel.hostility = r['hostility'] as int? ?? 0;
          rel.trust = (r['trust'] ?? r['credity']) as int? ?? 0;
          rel.fear = r['fear'] as int? ?? 0;
          _relationships.add(rel);
        }
      }

      final evts =
          (data['events'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      if (evts.isNotEmpty) {
        _events.clear();
        for (final ev in evts) {
          final evt = _EventInput();
          evt.name = ev['name'] as String? ?? '';
          evt.description = ev['description'] as String? ?? '';
          final triggersData = ev['triggers'] as Map<String, dynamic>?;
          if (triggersData != null) {
            evt.triggers = _parseTriggers(triggersData);
          }
          final rawPriority = (ev['priority'] as int?)?.clamp(0, 3) ??
              (ev['is_key_event'] == true ? 2 : 1);
          evt.priority = EventPriority.values[rawPriority];
          evt.requiredCharacters =
              (ev['required_characters'] as List?)?.map((e) => e.toString()).toList() ?? [];
          _events.add(evt);
        }
      }
      _coverImageUrl = data['thumbnail_url'] as String?;
      _maxPlayers = (data['max_players'] as int?) ?? 1;
      _gameMode = (data['game_mode'] as String?) ?? 'sync';
      _turnTimeLimit = (data['turn_time_limit'] as int?) ?? 0;
      _timeoutChange = (data['timeout_change'] as String?) ?? 'none';
      _gameRulesCtrl.text = (data['game_rules'] as String?) ?? '';
      _allowLateJoin = (data['allow_late_join'] as bool?) ?? false;
      _partySizeLimit = (data['party_size_limit'] as int?) ?? 1;
      _allowPartyChange = (data['allow_party_change'] as bool?) ?? false;
      _characterSelection = (data['character_selection'] as String?) ?? 'player';
      _characterSelectionPublic = (data['character_selection_public'] as bool?) ?? true;

      setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('콘텐츠를 불러오지 못했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── 유효성 검사 ──────────────────────────────────────────────

  String? _validate() {
    if (_titleCtrl.text.trim().isEmpty) return '콘텐츠 제목을 입력해 주세요.';
    for (int i = 0; i < _characters.length; i++) {
      if (_characters[i].name.trim().isEmpty) {
        return '캐릭터 ${i + 1}의 이름을 입력해 주세요.';
      }
    }
    if (_synopsisCtrl.text.trim().length < _kSynopsisMinLength) {
      return '시노프시스는 최소 $_kSynopsisMinLength자 이상 입력해 주세요. '
          '(현재 ${_synopsisCtrl.text.trim().length}자)';
    }
    if (_contextCtrl.text.trim().length < _kContextMinLength) {
      return '세계란 설정은 최소 $_kContextMinLength자 이상 입력해 주세요. '
          '(현재 ${_contextCtrl.text.trim().length}자)';
    }
    return null;
  }

  String _formatTimeLimit(int minutes) {
    if (minutes == 0) return '제한 없음';
    if (minutes < 60) return '$minutes분';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '$h시간' : '$h시간 $m분';
  }

  List<Map<String, dynamic>> _buildCharactersPayload() {
    return List.generate(_characters.length, (i) {
      final c = _characters[i];
      return {
        'static': {
          'name': c.name.trim(),
          'gender': c.gender,
          'age': null,
          'height': null,
          'weight': null,
          'race': 'human',
          'personality': c.personality.trim(),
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
          'tasks': c.tasks.trim(),
          'values': c.values.trim(),
          'restrictions': c.restrictions.trim(),
          'desires': c.desires.trim(),
          'abilities': c.abilities.trim(),
          'trauma': c.trauma.trim(),
        },
        'dynamic': {
          'region': '',
          'place': '',
          'outfit': '',
          'hair': '',
          'joy': 50, 'anger': 0, 'sadness': 0, 'pleasure': 50,
          'stress': 0, 'madness': 0, 'lethargy': 0,
          'stamina': 100, 'fatigue': 0, 'injury': 0,
        },
        'relationships': {},
        'is_protagonist': _maxPlayers == 1 && i == 0,
      };
    });
  }

  List<Map<String, dynamic>> _buildCharactersDraftPayload() {
    return _characters.map((c) => {
      if (c.characterId != null) 'character_id': c.characterId,
      'static': {
        'name': c.name.trim(),
        'gender': c.gender,
        'personality': c.personality.trim(),
        'speech_style': c.speechStyle.trim(),
        'age_group': c.ageGroup,
        'appearance': c.appearance.trim(),
        'face': c.face.trim(),
        'body_type': c.bodyType.trim(),
        'skin_tone': c.skinTone.trim(),
        'atmosphere': c.atmosphere.trim(),
        'hidden': c.hidden.trim(),
        'forbidden': c.forbidden.trim(),
        'talent': c.talent.trim(),
        if (c.imageUrl != null && c.imageUrl!.isNotEmpty) 'base_image_url': c.imageUrl,
      },
      'behavioral': {
        'background': c.background.trim(),
        'goals': c.goals.trim(),
        'plans': c.plans.trim(),
        'tasks': c.tasks.trim(),
        'values': c.values.trim(),
        'restrictions': c.restrictions.trim(),
        'desires': c.desires.trim(),
        'abilities': c.abilities.trim(),
        'trauma': c.trauma.trim(),
      },
    }).toList();
  }

  List<Map<String, dynamic>> _buildRelationshipsPayload() {
    return _relationships.map((r) => {
      'char_a': r.charA.trim(),
      'char_b': r.charB.trim(),
      'affection': r.affection,
      'hostility': r.hostility,
      'trust': r.trust,
      'fear': r.fear,
    }).toList();
  }

  List<Map<String, dynamic>> _buildEventsPayload() {
    return _events
        .asMap()
        .entries
        .map(
          (e) => {
            'event_id': 'evt_${e.key}_${DateTime.now().millisecondsSinceEpoch}',
            'name': e.value.name.trim(),
            'description': e.value.description.trim(),
            'triggers': _buildTriggersMap(e.value.triggers),
            'priority': e.value.priority.index,
            'required_characters': e.value.requiredCharacters,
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
      if (themeUrl != null && themeUrl.isNotEmpty) 'theme_bgm': {'url': themeUrl},
      if (charBgm.isNotEmpty) 'character_bgm': charBgm,
    };
  }

  /// 선택된 오디오 항목 중 미구입 항목 반환
  List<Map<String, dynamic>> _selectedUnownedItems() {
    final unowned = <Map<String, dynamic>>[];
    if (_themeBgmItem != null && _themeBgmItem!['owned'] != true) {
      unowned.add({..._themeBgmItem!, '_label': '메인 테마 BGM'});
    }
    for (final c in _characters) {
      for (final e in c.emotionBgmItems.entries) {
        final item = e.value;
        if (item != null && item['owned'] != true) {
          final labels = {'희': '기쁨', '노': '분노', '애': '슬픔', '락': '즐거움'};
          unowned.add({...item, '_label': '${c.name} ${labels[e.key] ?? e.key} BGM'});
        }
      }
    }
    return unowned;
  }

  Future<bool> _ensureDraftCreated() async {
    try {
      if (_draftContentId != null && _contentStatus != 'draft') return true;

      final createRes = await apiClient.saveContentDraft(
        _buildContentPayload(draft: true),
      );
      _draftContentId = createRes['content_id'] as String?;
      _contentStatus = createRes['status'] as String? ?? 'draft';
      _applyCharacterIdsFromResponse(createRes);

      if (_draftContentId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, _draftContentId!);
      }
      return true;
    } on DioException catch (e) {
      if (mounted) {
        final msg = (e.error is ApiException)
            ? (e.error as ApiException).message
            : '임시저장 생성에 실패했습니다.';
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(validationError)),
      );
      return false;
    }

    try {
      final Map<String, dynamic> res;
      if (_draftContentId == null || _contentStatus == 'draft') {
        res = await apiClient.createContent(_buildContentPayload());
      } else {
        res = await apiClient.updateContent(_draftContentId!, _buildUpdatePayload());
      }
      _draftContentId = res['content_id'] as String? ?? _draftContentId;
      _contentStatus = res['status'] as String? ?? 'saved';
      _applyCharacterIdsFromResponse(res);
      if (_draftContentId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, _draftContentId!);
      }
      return true;
    } on DioException catch (e) {
      if (!mounted) return false;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '콘텐츠 저장에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      return false;
    }
  }

  Future<void> _openImageGen(int index) async {
    final c = _characters[index];
    setState(() => _isLoading = true);
    final ok = await _ensureDraftCreated();
    setState(() => _isLoading = false);
    if (!ok || !mounted) return;

    final charId = c.characterId;
    if (charId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('캐릭터 ID를 가져오지 못했습니다.')),
      );
      return;
    }

    final url = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ImageGenerationScreen(
          contentId: _draftContentId!,
          characterId: charId,
          defaultPrompt: c.appearance.isNotEmpty ? c.appearance : null,
        ),
      ),
    );
    if (url != null && url.isNotEmpty) {
      setState(() => c.imageUrl = url);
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
      final evalRes = await apiClient.evaluateContent(_draftContentId!);
      if (mounted) {
        setState(() {
          _evalResult = evalRes;
          final total = evalRes['total'] as int? ?? 0;
          if (total >= 60) _contentStatus = 'registered';
        });
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final String msg;
      if (e.error is ApiException) {
        final apiErr = e.error as ApiException;
        if (apiErr.statusCode == 429) {
          msg = '60점 미만입니다. 재평가는 1시간 후에 가능합니다.';
        } else {
          msg = apiErr.message;
        }
      } else {
        msg = '네트워크 오류가 발생했습니다.';
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _registerContentWithGem() async {
    setState(() => _isLoading = true);
    try {
      await _saveForEvaluation();
      final apiClient = ApiClient();
      await apiClient.registerContent(_draftContentId!);
      if (!mounted) return;
      setState(() => _contentStatus = 'registered');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('보석 1개를 사용하여 등록되었습니다.')),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '작품 등록에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _registerContent() async {
    if (_draftContentId == null) return;
    setState(() => _isLoading = true);
    try {
      await apiClient.registerContent(_draftContentId!);
      if (mounted) {
        setState(() => _contentStatus = 'registered');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('비공개로 등록되었습니다.')),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '등록에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmDeleteContent() async {
    if (_draftContentId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('작품 삭제', style: TextStyle(color: Colors.white)),
        content: const Text(
          '이 작품을 삭제하시겠습니까?\n삭제된 작품은 복구할 수 없습니다.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await apiClient.deleteContent(_draftContentId!);
      await _clearDraft();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('작품이 삭제되었습니다.')));
        Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '삭제에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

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

  Future<void> _openCoverImageGen() async {
    setState(() => _isLoading = true);
    final ok = await _ensureDraftCreated();
    setState(() => _isLoading = false);
    if (!ok || !mounted) return;

    final charsWithImages = _characters
        .where((c) => c.characterId != null && c.imageUrl != null && c.imageUrl!.isNotEmpty)
        .toList();
    final charIds = charsWithImages.map((c) => c.characterId!).toList();

    final url = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ImageGenerationScreen(
          contentId: _draftContentId!,
          isCover: true,
          coverCharacterIds: charIds,
        ),
      ),
    );
    if (url != null && url.isNotEmpty && mounted) {
      setState(() => _coverImageUrl = url);
    }
  }

  Future<void> _openMediaLibraryForCharacter(int charIndex) async {
    final c = _characters[charIndex];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('캐릭터 이미지 수정', style: TextStyle(color: Colors.white)),
        content: const Text('캐릭터 이미지를 수정하시겠습니까?',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('수정하기', style: TextStyle(color: Colors.white)),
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
          const SnackBar(content: Text('미디어 보관함을 불러오지 못했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _extractStructureFromContext() async {
    if (_isLoading || _isExtractingStructure) return;

    if (widget.contentId != null && _contentStatus != 'draft') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('기존 작품의 구조 재추출은 백엔드 캐릭터 수정 API 반영 후 지원됩니다.'),
        ),
      );
      return;
    }

    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('콘텐츠 제목을 먼저 입력해 주세요.')));
      return;
    }
    if (_synopsisCtrl.text.trim().length < _kSynopsisMinLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('시노프시스는 최소 $_kSynopsisMinLength자 이상 입력해 주세요.')),
      );
      return;
    }
    if (_contextCtrl.text.trim().length < _kContextMinLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('세계관 설정은 최소 $_kContextMinLength자 이상 입력해 주세요.')),
      );
      return;
    }

    if (_hasStructureInput) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E2C),
          title: const Text(
            '구조 정보 덮어쓰기',
            style: TextStyle(color: Colors.white),
          ),
          content: const Text(
            '현재 입력된 캐릭터, 인물관계, 사건을 AI 추출 결과로 교체합니다.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('취소', style: TextStyle(color: Colors.white54)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                '추출하기',
                style: TextStyle(color: Colors.purpleAccent),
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
      });
      if (!mounted) return;

      final extractedCharacters = _parseExtractedCharacters(res['characters'], maxChars: maxChars);
      final extractedRelationships = _parseExtractedRelationships(
        res['character_relationships'],
      );
      final extractedEvents = _parseExtractedEvents(res['events'], maxEvents: maxEvts);

      setState(() {
        _characters
          ..clear()
          ..addAll(
            extractedCharacters.isNotEmpty
                ? extractedCharacters
                : [_CharacterInput()],
          );
        _relationships
          ..clear()
          ..addAll(extractedRelationships);
        _events
          ..clear()
          ..addAll(extractedEvents);
        _draftContentId = null;
        _structureRevision++;
        _evalResult = null;
      });

      // 오디오 추천 적용
      final recs = res['audio_recommendations'] as Map<String, dynamic>?;
      if (recs != null) _applyAudioRecommendations(recs);

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kPrefContentId);
      if (!mounted) return;
      _scheduleSave();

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
          const SnackBar(content: Text('AI 추출 결과를 입력 폼에 반영했습니다.')),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '구조 추출에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isExtractingStructure = false);
    }
  }

  List<_CharacterInput> _parseExtractedCharacters(dynamic raw, {int maxChars = 3}) {
    final list = raw is List ? raw : const [];
    return list
        .take(maxChars)
        .map((item) {
          final c = item is Map ? item : const {};
          final st = (c['static'] ?? c['external']) is Map ? (c['static'] ?? c['external']) as Map : const {};
          final beh = (c['behavioral'] ?? c['internal']) is Map ? (c['behavioral'] ?? c['internal']) as Map : const {};
          final dyn = c['dynamic'] is Map ? c['dynamic'] as Map : const {};
          return _CharacterInput(
            name: _asString(st['name'], fallback: _asString(c['name'])),
            gender: _asString(st['gender'], fallback: 'unknown'),
            personality: _asString(st['personality'], fallback: _asString(c['personality'])),
            speechStyle: _asString(st['speech_style']),
            appearance: _asString(st['appearance']),
            face: _asString(st['face']),
            bodyType: _asString(st['body_type']),
            skinTone: _asString(st['skin_tone']),
            atmosphere: _asString(st['atmosphere']),
            hidden: _asString(st['hidden']),
            forbidden: _asString(st['forbidden']),
            talent: _asString(st['talent']),
            imageUrl: _nullableString(st['base_image_url']),
            characterId: c['character_id'] as String?,
            ageGroup: _asString(st['age_group'], fallback: '성인'),
            background: _asString(beh['background']),
            goals: _asString(beh['goals'] ?? beh['purpose']),
            plans: _asString(beh['plans']),
            tasks: _asString(beh['tasks']),
            values: _asString(beh['values'] ?? dyn['values']),
            restrictions: _asString(beh['restrictions']),
            desires: _asString(beh['desires']),
            abilities: _asString(beh['abilities']),
            trauma: _asString(beh['trauma']),
          );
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
            ..affection = _asInt(data['affection'] ?? data['favor'], fallback: 50).clamp(0, 100)
            ..hostility = _asInt(data['hostility'], fallback: 0).clamp(0, 100)
            ..trust = _asInt(data['trust'] ?? data['credity'], fallback: 0).clamp(0, 100)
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
          final data = item is Map ? item : const {};
          final rawPriority = data['priority'];
          final isKey = data['is_key_event'] == true;
          final priority = rawPriority != null
              ? _asInt(rawPriority, fallback: 1).clamp(0, 3)
              : (isKey ? 2 : 1);
          return _EventInput()
            ..name = _asString(data['name'])
            ..description = _asString(data['description'])
            ..triggers = _parseTriggers((data['triggers'] as Map<String, dynamic>?) ?? {})
            ..priority = EventPriority.values[priority]
            ..requiredCharacters = (data['required_characters'] as List?)
                ?.map((e) => e.toString())
                .toList() ?? [];
        })
        .where((e) => e.name.trim().isNotEmpty)
        .toList();
  }

  String _asString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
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

  _EventTriggers _parseTriggers(Map<String, dynamic> data) {
    return _EventTriggers()
      ..eventStages = ((data['event_stages'] as List?) ?? []).map((item) {
          final m = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{};
          return _TriggerEventStage()
            ..eventId = m['event_id']?.toString() ?? ''
            ..eventName = m['event_name']?.toString() ?? ''
            ..stage = (m['stage'] as int?) ?? 0;
        }).toList()
      ..eventResults = ((data['event_results'] as List?) ?? []).map((item) {
          final m = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{};
          return _TriggerEventResult()
            ..eventId = m['event_id']?.toString() ?? ''
            ..eventName = m['event_name']?.toString() ?? ''
            ..stage = (m['stage'] as int?) ?? 0
            ..result = m['result']?.toString() ?? '';
        }).toList()
      ..characterStates = ((data['character_states'] as List?) ?? []).map((item) {
          final m = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{};
          return _TriggerCharacterState()
            ..characterName = m['character_name']?.toString() ?? ''
            ..stat = m['stat']?.toString() ?? 'joy'
            ..minValue = m['min_value'] as int?
            ..maxValue = m['max_value'] as int?;
        }).toList()
      ..characterRelations = ((data['character_relations'] as List?) ?? []).map((item) {
          final m = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{};
          return _TriggerCharacterRelation()
            ..charA = m['char_a']?.toString() ?? ''
            ..charB = m['char_b']?.toString() ?? ''
            ..relation = m['relation']?.toString() ?? '호의'
            ..minValue = m['min_value'] as int?
            ..maxValue = m['max_value'] as int?;
        }).toList()
      ..characterLocations = ((data['character_locations'] as List?) ?? []).map((item) {
          final m = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{};
          return _TriggerCharacterLocation()
            ..characterName = m['character_name']?.toString() ?? ''
            ..locationKeyword = m['location_keyword']?.toString() ?? '';
        }).toList()
      ..currentTime = data['current_time']?.toString() ?? ''
      ..requiredCharacters = ((data['required_characters'] as List?) ?? [])
          .map((e) => e.toString()).toList()
      ..forbiddenCharacters = ((data['forbidden_characters'] as List?) ?? [])
          .map((e) => e.toString()).toList();
  }

  Map<String, dynamic> _buildTriggersMap(_EventTriggers t) {
    return {
      'event_stages': t.eventStages.map((s) => {
          'event_id': s.eventId,
          'event_name': s.eventName,
          'stage': s.stage,
        }).toList(),
      'event_results': t.eventResults.map((r) => {
          'event_id': r.eventId,
          'event_name': r.eventName,
          'stage': r.stage,
          'result': r.result,
        }).toList(),
      'character_states': t.characterStates.map((s) => {
          'character_name': s.characterName,
          'stat': s.stat,
          if (s.minValue != null) 'min_value': s.minValue,
          if (s.maxValue != null) 'max_value': s.maxValue,
        }).toList(),
      'character_relations': t.characterRelations.map((r) => {
          'char_a': r.charA,
          'char_b': r.charB,
          'relation': r.relation,
          if (r.minValue != null) 'min_value': r.minValue,
          if (r.maxValue != null) 'max_value': r.maxValue,
        }).toList(),
      'character_locations': t.characterLocations.map((l) => {
          'character_name': l.characterName,
          'location_keyword': l.locationKeyword,
        }).toList(),
      'current_time': t.currentTime,
      'required_characters': t.requiredCharacters,
      'forbidden_characters': t.forbiddenCharacters,
    };
  }

  Future<void> _showExtractionWarnings(List<String> warnings) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('추출 완료', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'AI 추출 결과를 입력 폼에 반영했습니다.',
              style: TextStyle(color: Colors.white70),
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
            child: const Text(
              '확인',
              style: TextStyle(color: Colors.purpleAccent),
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
    if (includeContentId && _draftContentId != null) 'content_id': _draftContentId,
    'title': _titleCtrl.text.trim(),
    'synopsis': _synopsisCtrl.text.trim(),
    'context': _contextCtrl.text.trim(),
    'background': {
      'era': 'modern',
      'time_of_day': 'midnight',
      'special': 'none',
      'description': '기본 배경',
    },
    'characters': draft ? _buildCharactersDraftPayload() : _buildCharactersPayload(),
    'character_relationships': _buildRelationshipsPayload(),
    'events': _buildEventsPayload(),
    'is_adult': false,
    'audio_settings': _buildAudioSettingsPayload(),
    'max_players': _maxPlayers,
    'game_mode': _gameMode,
    'turn_time_limit': _turnTimeLimit,
    'timeout_change': _timeoutChange,
    'game_rules': _gameRulesCtrl.text.trim(),
    'allow_late_join': _allowLateJoin,
    'party_size_limit': _partySizeLimit,
    'allow_party_change': _allowPartyChange,
    'character_selection': _characterSelection,
    'character_selection_public': _characterSelectionPublic,
  };

  Map<String, dynamic> _buildUpdatePayload() =>
      _buildContentPayload(includeContentId: false);

  void _applyCharacterIdsFromResponse(Map<String, dynamic> data) {
    final chars = (data['characters'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    if (chars.isNotEmpty) {
      for (int i = 0; i < chars.length && i < _characters.length; i++) {
        _characters[i].characterId = chars[i]['character_id'] as String?;
      }
      return;
    }

    final ids = (data['character_ids'] as List?)?.map((e) => e.toString()).toList() ?? [];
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
      _draftContentId = res['content_id'] as String? ?? _draftContentId;
      _contentStatus = res['status'] as String? ?? 'draft';
      _applyCharacterIdsFromResponse(res);
      if (_draftContentId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, _draftContentId!);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('임시저장되었습니다.')),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '저장에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _savePublishedAsDraft() async {
    if (_draftContentId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('수정본 저장', style: TextStyle(color: Colors.white)),
        content: const Text(
          '공개중인 작품을 수정하면 저장됨 상태로 변경되고 공개가 취소됩니다. 저장하시겠습니까?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orangeAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('저장', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isLoading = true);
    try {
      await apiClient.updateContent(_draftContentId!, _buildUpdatePayload());
      if (mounted) {
        setState(() {
          _isPublished = false;
          _contentStatus = 'saved';
          _hasChanges = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('저장되었습니다. 공개가 취소되었습니다.')),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '저장에 실패했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final maxChars = user.maxCharacters;
    final contextMaxLen = user.contextMaxLength;
    final contextLen = _contextCtrl.text.trim().length;
    final synopsisLen = _synopsisCtrl.text.trim().length;
    final isEditing = widget.contentId != null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (didPop) return;
        if (_draftContentId != null) {
          try {
            if (_contentStatus == 'draft') {
              await apiClient.saveContentDraft(_buildContentPayload(draft: true));
            } else if (_contentStatus == 'saved') {
              await apiClient.updateContent(
                  _draftContentId!, _buildUpdatePayload());
            }
          } catch (_) {}
        }
        if (context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? '작품 편집' : '새로운 이야기 생성'),
        backgroundColor: Colors.black,
        actions: [
          if (_isPublished && _hasChanges) ...[
            IconButton(
              icon: const Icon(Icons.save_outlined, color: Colors.orangeAccent),
              tooltip: '수정본 저장',
              onPressed: _isLoading ? null : _savePublishedAsDraft,
            ),
          ] else if (!_isPublished) ...[
            IconButton(
              icon: const Icon(Icons.save_outlined, color: Colors.cyanAccent),
              tooltip: '임시저장',
              onPressed: _isLoading ? null : _saveDraftToApi,
            ),
          ],
          if (_draftContentId != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: '작품 삭제',
              onPressed: _isLoading ? null : _confirmDeleteContent,
            ),
        ],
      ),
      body: _isLoading && widget.contentId != null && _titleCtrl.text.isEmpty
          ? const Center(
              child: CircularProgressIndicator(color: Colors.purpleAccent))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTextField(
                    label: '콘텐츠 제목',
                    hint: '예: 달빛 아래 검사',
                    controller: _titleCtrl,
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: '시노프시스 (한 줄 요약)',
                    hint: '흥미를 유발할 짧은 설명을 입력해 주세요.',
                    controller: _synopsisCtrl,
                    counter: _buildCounter(synopsisLen, _kSynopsisMinLength),
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: '세계관 및 설정 (Context)',
                    hint:
                        '전체 이야기와 배경 설정을 자세히 적어주세요. '
                        'AI 평가의 핵심 데이터입니다. (최소 $_kContextMinLength자 / 최대 $contextMaxLen자)',
                    controller: _contextCtrl,
                    maxLines: 6,
                    counter: _buildCounter(contextLen, _kContextMinLength),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (_coverImageUrl != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            _coverImageUrl!,
                            width: 56,
                            height: 84,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (_isLoading || _draftContentId == null)
                              ? null
                              : _openCoverImageGen,
                          icon: const Icon(Icons.image_outlined, color: Colors.amberAccent, size: 18),
                          label: Text(
                            _coverImageUrl != null ? '커버 이미지 다시 생성하기' : '커버 이미지 생성 (1💎)',
                            style: const TextStyle(color: Colors.amberAccent),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.amberAccent),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: (_isLoading || _isExtractingStructure)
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
                            ? 'AI가 구조를 추출하는 중...'
                            : 'AI로 캐릭터/관계/사건 추출',
                        style: const TextStyle(
                          color: Colors.cyanAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.cyanAccent),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                // ── 참가자 설정 ──
                const SizedBox(height: 20),
                const Text(
                  '참가자 설정',
                  style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('참가자 수', style: TextStyle(color: Colors.white54, fontSize: 13)),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline, color: Colors.white54, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: _maxPlayers > 1
                          ? () => setState(() { _maxPlayers--; _scheduleSave(); })
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Text('$_maxPlayers명', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, color: Colors.white54, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: _maxPlayers < 10
                          ? () => setState(() { _maxPlayers++; _scheduleSave(); })
                          : null,
                    ),
                  ],
                ),
                if (_maxPlayers >= 2) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('게임방식', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      const Spacer(),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'sync', label: Text('실시간', style: TextStyle(fontSize: 12))),
                          ButtonSegment(value: 'async', label: Text('턴제', style: TextStyle(fontSize: 12))),
                        ],
                        selected: {_gameMode},
                        onSelectionChanged: (s) {
                          final newMode = s.first;
                          setState(() {
                            _gameMode = newMode;
                            if (newMode == 'async') {
                              if (_turnTimeLimit == 0) _turnTimeLimit = 1;
                              else if (_turnTimeLimit > 60) _turnTimeLimit = 60;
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
                      const Text('턴 제한시간', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      const Spacer(),
                      SizedBox(
                        width: 180,
                        child: Slider(
                          value: _turnTimeLimit.toDouble(),
                          min: _gameMode == 'async' ? 1.0 : 0.0,
                          max: _gameMode == 'async' ? 60.0 : 1440.0,
                          divisions: _gameMode == 'async' ? 59 : 48,
                          label: _formatTimeLimit(_turnTimeLimit),
                          onChanged: (v) => setState(() { _turnTimeLimit = v.round(); _scheduleSave(); }),
                        ),
                      ),
                      Text(
                        _formatTimeLimit(_turnTimeLimit),
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                  if (_turnTimeLimit > 0) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text('제한시간 초과시 변화', style: TextStyle(color: Colors.white54, fontSize: 13)),
                        const Spacer(),
                        DropdownButton<String>(
                          value: _timeoutChange,
                          dropdownColor: const Color(0xFF1E1E2C),
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          underline: const SizedBox(),
                          items: const [
                            DropdownMenuItem(value: 'none', child: Text('없음')),
                            DropdownMenuItem(value: 'minor', child: Text('경미')),
                            DropdownMenuItem(value: 'moderate', child: Text('일반')),
                            DropdownMenuItem(value: 'drastic', child: Text('급격')),
                          ],
                          onChanged: (v) { if (v != null) setState(() { _timeoutChange = v; _scheduleSave(); }); },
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
                          const Text('진행규칙', style: TextStyle(color: Colors.white54, fontSize: 13)),
                          const SizedBox(width: 8),
                          Text(
                            '\${_gameRulesCtrl.text.length}/300자',
                            style: const TextStyle(color: Colors.white38, fontSize: 11),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _gameRulesCtrl,
                        maxLength: 300,
                        maxLines: 3,
                        onChanged: (_) => setState(() { _scheduleSave(); }),
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: '멀티플레이 진행 방식, 금지 행동, 특별 규칙 등을 입력하세요.',
                          hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                          counterText: '',
                          filled: true,
                          fillColor: const Color(0xFF1E1E2C),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 게임 개시 후 입장 가능여부
                  Row(
                    children: [
                      const Text('게임 개시 후 입장', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      const Spacer(),
                      Switch(
                        value: _allowLateJoin,
                        onChanged: (v) => setState(() { _allowLateJoin = v; _scheduleSave(); }),
                        activeColor: Colors.cyanAccent,
                      ),
                      Text(
                        _allowLateJoin ? '가능' : '불가',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 파티제한
                  Row(
                    children: [
                      const Text('파티제한', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      const Spacer(),
                      DropdownButton<int>(
                        value: _partySizeLimit,
                        dropdownColor: const Color(0xFF1E1E2C),
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        underline: const SizedBox(),
                        items: [
                          const DropdownMenuItem(value: 1, child: Text('개인플레이')),
                          ...List.generate(4, (i) => DropdownMenuItem(
                            value: i + 2,
                            child: Text('${i + 2}명'),
                          )),
                        ],
                        onChanged: (v) { if (v != null) setState(() { _partySizeLimit = v; _scheduleSave(); }); },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 게임중 파티변경 가능여부
                  Row(
                    children: [
                      const Text('게임중 파티변경', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      const Spacer(),
                      Switch(
                        value: _allowPartyChange,
                        onChanged: (v) => setState(() { _allowPartyChange = v; _scheduleSave(); }),
                        activeColor: Colors.cyanAccent,
                      ),
                      Text(
                        _allowPartyChange ? '가능' : '불가',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 캐릭터 선택방식
                  Row(
                    children: [
                      const Text('캐릭터 선택', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      const Spacer(),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'player', label: Text('플레이어', style: TextStyle(fontSize: 12))),
                          ButtonSegment(value: 'random', label: Text('랜덤', style: TextStyle(fontSize: 12))),
                        ],
                        selected: {_characterSelection},
                        onSelectionChanged: (s) => setState(() { _characterSelection = s.first; _scheduleSave(); }),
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
                      const Text('캐릭터 선택 공개', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      const Spacer(),
                      Switch(
                        value: _characterSelectionPublic,
                        onChanged: (v) => setState(() { _characterSelectionPublic = v; _scheduleSave(); }),
                        activeThumbColor: Colors.cyanAccent,
                      ),
                      Text(
                        _characterSelectionPublic ? '공개' : '비공개',
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ],

                  const SizedBox(height: 24),

                  // 캐릭터 섹션
                  _buildSectionHeader(
                    '캐릭터',
                    '${_characters.length}/$maxChars명',
                    _characters.length < maxChars
                        ? () =>
                              setState(() => _characters.add(_CharacterInput()))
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
                    '인물관계',
                    '${_relationships.length}개',
                    () => setState(
                        () => _relationships.add(_RelationshipInput())),
                  ),
                  const SizedBox(height: 8),
                  ..._relationships.asMap().entries
                      .map((e) => _buildRelationshipCard(e.key)),

                  const SizedBox(height: 24),

                  // 사건 섹션
                  _buildSectionHeader(
                    '사건',
                    '${_events.length}개',
                    () => setState(() => _events.add(_EventInput())),
                  ),
                  const SizedBox(height: 8),
                  ..._events.asMap().entries
                      .map((e) => _buildEventCard(e.key)),

                  const SizedBox(height: 24),

                  // 오디오 설정 섹션
                  _buildAudioSettingsSection(),

                  const SizedBox(height: 32),
                  if (contextLen >= _kContextGemThreshold)
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _registerContentWithGem,
                        style: ElevatedButton.styleFrom(