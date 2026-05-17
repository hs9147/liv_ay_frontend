import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import 'image_generation_screen.dart';

const _kContextMinLength = 50;
const _kSynopsisMinLength = 20;
const _kMaxCharacters = 5;
const _kMaxEventsForExtraction = 8;

const _kPrefTitle = 'ugc_draft_title';
const _kPrefSynopsis = 'ugc_draft_synopsis';
const _kPrefContext = 'ugc_draft_context';
const _kPrefContentId = 'ugc_draft_content_id';
const _kPrefCharacters = 'ugc_draft_characters';
const _kPrefRelationships = 'ugc_draft_relationships';
const _kPrefEvents = 'ugc_draft_events';

class _CharacterInput {
  String name;
  String personality;
  String speechStyle;
  String? imageDescription;
  String? imageUrl;
  String? characterId;

  _CharacterInput({
    this.name = '',
    this.personality = '',
    this.speechStyle = '',
    this.imageDescription,
    this.imageUrl,
    this.characterId,
  });
}

class _RelationshipInput {
  String charA = '';
  String charB = '';
  int favor = 50;      // 호의 0-100
  int hostility = 0;   // 악의 0-100
}

class _EventInput {
  String name = '';
  String description = '';
  String triggerHint = '';
  int progressMax = 3;
  bool isKeyEvent = false;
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

  final List<_CharacterInput> _characters = [_CharacterInput()];
  final List<_RelationshipInput> _relationships = [];
  final List<_EventInput> _events = [];

  bool _isLoading = false;
  bool _isExtractingStructure = false;
  String? _draftContentId;
  Map<String, dynamic>? _evalResult;
  Timer? _saveTimer;
  int _structureRevision = 0;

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

    if (widget.contentId != null) {
      _loadExistingContent();
    } else {
      _loadDraft();
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _titleCtrl.dispose();
    _synopsisCtrl.dispose();
    _contextCtrl.dispose();
    super.dispose();
  }

  // ── 임시저장 ────────────────────────────────────────────

  void _scheduleSave() {
    if (widget.contentId != null) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), _saveDraft);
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
    } catch (_) {
      // 오래된 임시저장 형식이면 텍스트 draft만 복원합니다.
    }
  }

  Future<void> _loadExistingContent() async {
    setState(() => _isLoading = true);
    try {
      final data = await apiClient.getContentDetail(widget.contentId!);
      if (!mounted) return;
      _titleCtrl.text = data['title'] as String? ?? '';
      _synopsisCtrl.text = data['synopsis'] as String? ?? '';
      _contextCtrl.text = data['context'] as String? ?? '';
      _draftContentId = widget.contentId;

      final chars =
          (data['characters'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      if (chars.isNotEmpty) {
        _characters.clear();
        for (final c in chars) {
          final ext = c['external'] as Map<String, dynamic>? ?? {};
          final intl = c['internal'] as Map<String, dynamic>? ?? {};
          _characters.add(_CharacterInput(
            name: ext['name'] as String? ?? '',
            personality: intl['mood'] as String? ?? '',
            speechStyle: intl['speech_style'] as String? ?? '',
            imageDescription: ext['image_description'] as String?,
            imageUrl: ext['image_url'] as String?,
            characterId: c['character_id'] as String?,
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
          rel.favor = r['favor'] as int? ?? 50;
          rel.hostility = r['hostility'] as int? ?? 0;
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
          evt.triggerHint = ev['trigger_hint'] as String? ?? '';
          evt.progressMax = ev['progress_max'] as int? ?? 3;
          evt.isKeyEvent = ev['is_key_event'] as bool? ?? false;
          _events.add(evt);
        }
      }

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

  // ── 유효성 검사 ──────────────────────────────────────────

  String? _validate() {
    if (_titleCtrl.text.trim().isEmpty) return '콘텐츠 제목을 입력해 주세요.';
    for (int i = 0; i < _characters.length; i++) {
      if (_characters[i].name.trim().isEmpty) {
        return '캐릭터 ${i + 1}의 이름을 입력해 주세요.';
      }
    }
    if (_synopsisCtrl.text.trim().length < _kSynopsisMinLength) {
      return '시놉시스는 최소 $_kSynopsisMinLength자 이상 입력해 주세요. '
          '(현재 ${_synopsisCtrl.text.trim().length}자)';
    }
    if (_contextCtrl.text.trim().length < _kContextMinLength) {
      return '세계란 설정은 최소 $_kContextMinLength자 이상 입력해 주세요. '
          '(현재 ${_contextCtrl.text.trim().length}자)';
    }
    return null;
  }

  List<Map<String, dynamic>> _buildCharactersPayload() {
    return List.generate(_characters.length, (i) {
      final c = _characters[i];
      return {
        'external': {
          'name': c.name.trim(),
          'gender': 'other',
          'age': 20,
          'height': 170,
          'weight': 60,
        },
        'internal': {
          'appearance': c.imageDescription?.trim() ?? '평범함',
          'personality': c.personality.trim(),
          'body_type': '보통',
          'hair': '기본',
          'outfit': '기본',
          'mood': 'neutral',
          'physical_condition': 'healthy',
          'speech_style': c.speechStyle.trim(),
          'relationships': {},
          if (c.imageUrl != null && c.imageUrl!.isNotEmpty)
            'base_image_url': c.imageUrl,
        },
        'is_protagonist': i == 0,
      };
    });
  }

  List<Map<String, dynamic>> _buildCharactersDraftPayload() {
    return _characters
        .map(
          (c) => {
            'external': {'name': c.name.trim()},
            'internal': {
              'personality': c.personality.trim(),
              'speech_style': c.speechStyle.trim(),
              'appearance': c.imageDescription?.trim() ?? '',
              if (c.imageUrl != null && c.imageUrl!.isNotEmpty)
                'base_image_url': c.imageUrl,
            },
          },
        )
        .toList();
  }

  List<Map<String, dynamic>> _buildRelationshipsPayload() {
    return _relationships.map((r) => {
      'char_a': r.charA.trim(),
      'char_b': r.charB.trim(),
      'favor': r.favor,
      'hostility': r.hostility,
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
            'trigger_hint': e.value.triggerHint.trim(),
            'progress_max': e.value.progressMax,
            'is_key_event': e.value.isKeyEvent,
          },
        )
        .toList();
  }

  Future<bool> _ensureDraftCreated() async {
    if (_draftContentId != null) return true;

    final validationError = _validate();
    if (validationError != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validationError)));
      return false;
    }

    try {
      final createRes = await apiClient.createContent({
        'title': _titleCtrl.text.trim(),
        'synopsis': _synopsisCtrl.text.trim(),
        'context': _contextCtrl.text.trim(),
        'background': {
          'era': 'modern',
          'time_of_day': 'midnight',
          'special': 'none',
          'description': '기본 배경',
        },
        'characters': _buildCharactersPayload(),
        'character_relationships': _buildRelationshipsPayload(),
        'events': _buildEventsPayload(),
      });
      _draftContentId = createRes['content_id'] as String?;

      try {
        final detail = await apiClient.getContentDetail(_draftContentId!);
        final chars =
            (detail['characters'] as List?)?.cast<Map<String, dynamic>>() ?? [];
        for (int i = 0; i < chars.length && i < _characters.length; i++) {
          _characters[i].characterId = chars[i]['character_id'] as String?;
        }
      } catch (_) {}

      if (_draftContentId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kPrefContentId, _draftContentId!);
      }
      return true;
    } on DioException catch (e) {
      if (mounted) {
        final msg = (e.error is ApiException)
            ? (e.error as ApiException).message
            : '콘텐츠 생성에 실패했습니다.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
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
          defaultPrompt: c.imageDescription,
        ),
      ),
    );
    if (url != null && url.isNotEmpty) {
      setState(() => c.imageUrl = url);
    }
  }

  Future<void> _requestEvaluation() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final ok = await _ensureDraftCreated();
      if (!ok || !mounted) return;
      final evalRes = await apiClient.evaluateContent(_draftContentId!);
      if (mounted) setState(() => _evalResult = evalRes);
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

  Future<void> _publishContent() async {
    if (_draftContentId == null) return;
    setState(() => _isLoading = true);
    try {
      await apiClient.publishContent(_draftContentId!);
      await _clearDraft();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('축하드립니다! 작품이 정식으로 퍼블리시되었습니다.')),
        );
        Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '퍼블리시에 실패했습니다.';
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
          (c.imageDescription?.trim().isNotEmpty ?? false),
    );
    return hasCharacters || _relationships.isNotEmpty || _events.isNotEmpty;
  }

  Future<void> _extractStructureFromContext() async {
    if (_isLoading || _isExtractingStructure) return;

    if (widget.contentId != null) {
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
        SnackBar(content: Text('시놉시스는 최소 $_kSynopsisMinLength자 이상 입력해 주세요.')),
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
      final res = await apiClient.extractContentStructure({
        'title': _titleCtrl.text.trim(),
        'synopsis': _synopsisCtrl.text.trim(),
        'context': _contextCtrl.text.trim(),
        'max_characters': _kMaxCharacters,
        'max_events': _kMaxEventsForExtraction,
      });
      if (!mounted) return;

      final extractedCharacters = _parseExtractedCharacters(res['characters']);
      final extractedRelationships = _parseExtractedRelationships(
        res['character_relationships'],
      );
      final extractedEvents = _parseExtractedEvents(res['events']);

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

  List<_CharacterInput> _parseExtractedCharacters(dynamic raw) {
    final list = raw is List ? raw : const [];
    return list
        .take(_kMaxCharacters)
        .map((item) {
          final c = item is Map ? item : const {};
          final external = c['external'] is Map
              ? c['external'] as Map
              : const {};
          final internal = c['internal'] is Map
              ? c['internal'] as Map
              : const {};
          return _CharacterInput(
            name: _asString(external['name'], fallback: _asString(c['name'])),
            personality: _asString(
              internal['personality'],
              fallback: _asString(c['personality']),
            ),
            speechStyle: _asString(
              internal['speech_style'],
              fallback: _asString(c['speech_style']),
            ),
            imageDescription: _nullableString(
              external['image_description'] ??
                  c['image_description'] ??
                  internal['appearance'],
            ),
            imageUrl: _nullableString(
              internal['base_image_url'] ??
                  external['image_url'] ??
                  c['image_url'],
            ),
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
            ..favor = _asInt(data['favor'], fallback: 50).clamp(0, 100)
            ..hostility = _asInt(data['hostility'], fallback: 0).clamp(0, 100);
        })
        .where(
          (r) =>
              r.charA.trim().isNotEmpty &&
              r.charB.trim().isNotEmpty &&
              r.charA.trim() != r.charB.trim(),
        )
        .toList();
  }

  List<_EventInput> _parseExtractedEvents(dynamic raw) {
    final list = raw is List ? raw : const [];
    return list
        .take(_kMaxEventsForExtraction)
        .map((item) {
          final data = item is Map ? item : const {};
          return _EventInput()
            ..name = _asString(data['name'])
            ..description = _asString(data['description'])
            ..triggerHint = _asString(data['trigger_hint'])
            ..progressMax = _asInt(
              data['progress_max'],
              fallback: 3,
            ).clamp(1, 10)
            ..isKeyEvent = data['is_key_event'] == true;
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

  Map<String, dynamic> _buildUpdatePayload() => {
    'title': _titleCtrl.text.trim(),
    'synopsis': _synopsisCtrl.text.trim(),
    'context': _contextCtrl.text.trim(),
    'characters': _buildCharactersPayload(),
    'character_relationships': _buildRelationshipsPayload(),
    'events': _buildEventsPayload(),
  };

  Future<void> _saveDraftToApi() async {
    if (_draftContentId == null || _isLoading) return;
    setState(() => _isLoading = true);
    try {
      await apiClient.updateContent(_draftContentId!, _buildUpdatePayload());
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

  @override
  Widget build(BuildContext context) {
    final contextLen = _contextCtrl.text.trim().length;
    final synopsisLen = _synopsisCtrl.text.trim().length;
    final isEditing = widget.contentId != null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (didPop) return;
        if (_draftContentId != null) {
          try {
            await apiClient.updateContent(
                _draftContentId!, _buildUpdatePayload());
          } catch (_) {}
        }
        if (context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? '작품 편집' : '새로운 이야기 생성'),
        backgroundColor: Colors.black,
        actions: [
          if (_draftContentId != null) ...[
            IconButton(
              icon: const Icon(Icons.save_outlined, color: Colors.cyanAccent),
              tooltip: '임시저장',
              onPressed: _isLoading ? null : _saveDraftToApi,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: '작품 삭제',
              onPressed: _isLoading ? null : _confirmDeleteContent,
            ),
          ],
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
                    label: '시놉시스 (한 줄 요약)',
                    hint: '흥미를 유발할 짧은 설명을 입력해 주세요.',
                    controller: _synopsisCtrl,
                    counter: _buildCounter(synopsisLen, _kSynopsisMinLength),
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    label: '세계관 및 설정 (Context)',
                    hint:
                        '전체 이야기와 배경 설정을 자세히 적어주세요. '
                        'AI 평가의 핵심 데이터입니다. (최소 $_kContextMinLength자)',
                    controller: _contextCtrl,
                    maxLines: 6,
                    counter: _buildCounter(contextLen, _kContextMinLength),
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

                  // 캐릭터 섹션
                  _buildSectionHeader(
                    '캐릭터',
                    '${_characters.length}/$_kMaxCharacters명',
                    _characters.length < _kMaxCharacters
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

                  const SizedBox(height: 32),
                  if (_evalResult == null)
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _requestEvaluation,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purpleAccent,
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Text('AI 흥행 기대치 평가받기',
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
    );
  }

  Widget _buildSectionHeader(
      String title, String count, VoidCallback? onAdd) {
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
        Text(count,
            style: const TextStyle(color: Colors.white38, fontSize: 12)),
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
    return Card(
      key: ValueKey('relationship_${_structureRevision}_$i'),
      color: const Color(0xFF1E1E2C),
      margin: const EdgeInsets.only(bottom: 10),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildInlineField(
                    label: '캐릭터A',
                    hint: '이름',
                    initialValue: r.charA,
                    onChanged: (v) => r.charA = v,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildInlineField(
                    label: '캐릭터B',
                    hint: '이름',
                    initialValue: r.charB,
                    onChanged: (v) => r.charB = v,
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
            // 호의 슬라이더
            Row(
              children: [
                const SizedBox(
                  width: 44,
                  child: Text('호의',
                      style: TextStyle(
                          color: Colors.purpleAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                ),
                Expanded(
                  child: Slider(
                    value: r.favor.toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 20,
                    label: '${r.favor}',
                    activeColor: Colors.purpleAccent,
                    onChanged: (v) =>
                        setState(() => r.favor = v.round()),
                  ),
                ),
                SizedBox(
                  width: 28,
                  child: Text('${r.favor}',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12),
                      textAlign: TextAlign.right),
                ),
              ],
            ),
            // 악의 슬라이더
            Row(
              children: [
                const SizedBox(
                  width: 44,
                  child: Text('악의',
                      style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                ),
                Expanded(
                  child: Slider(
                    value: r.hostility.toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 20,
                    label: '${r.hostility}',
                    activeColor: Colors.redAccent,
                    onChanged: (v) =>
                        setState(() => r.hostility = v.round()),
                  ),
                ),
                SizedBox(
                  width: 28,
                  child: Text('${r.hostility}',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12),
                      textAlign: TextAlign.right),
                ),
              ],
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
    return Card(
      key: ValueKey('event_${_structureRevision}_$i'),
      color: const Color(0xFF1E1E2C),
      margin: const EdgeInsets.only(bottom: 10),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildInlineField(
                    label: '사건명',
                    hint: '예: 첫 문담',
                    initialValue: ev.name,
                    onChanged: (v) => ev.name = v,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close,
                      color: Colors.redAccent, size: 18),
                  onPressed: () => setState(() => _events.removeAt(i)),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _buildInlineField(
              label: '설명',
              hint: '사건 내용',
              initialValue: ev.description,
              onChanged: (v) => ev.description = v,
            ),
            const SizedBox(height: 8),
            _buildInlineField(
              label: '트리거',
              hint: '발생 조건 힌트 (AI에게 전달)',
              initialValue: ev.triggerHint,
              onChanged: (v) => ev.triggerHint = v,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const SizedBox(
                  width: 80,
                  child: Text(
                    '진행 단계',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: ev.progressMax.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    label: '${ev.progressMax}',
                    onChanged: (v) {
                      setState(() => ev.progressMax = v.round());
                      _scheduleSave();
                    },
                  ),
                ),
                Text(
                  '${ev.progressMax}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('핵심 사건 (일치율 계산 포함)',
                  style:
                      TextStyle(color: Colors.white70, fontSize: 13)),
              value: ev.isKeyEvent,
              onChanged: (v) {
                setState(() => ev.isKeyEvent = v);
                _scheduleSave();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCharacterCard(int i) {
    final c = _characters[i];
    return Card(
      key: ValueKey('character_${_structureRevision}_$i'),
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
                  '캐릭터 ${i + 1}${i == 0 ? " (주인공)" : ""}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                if (_characters.length > 1)
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.redAccent,
                      size: 20,
                    ),
                    tooltip: '캐릭터 삭제',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => setState(() => _characters.removeAt(i)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 72,
                  height: 96,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A2A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: c.imageUrl == null || c.imageUrl!.isEmpty
                      ? const Center(
                          child: Icon(
                            Icons.person,
                            color: Colors.white24,
                            size: 36,
                          ),
                        )
                      : Image.network(
                          c.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.broken_image,
                            color: Colors.white24,
                            size: 36,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _isLoading ? null : () => _openImageGen(i),
                        icon: const Icon(
                          Icons.auto_awesome,
                          color: Colors.cyanAccent,
                          size: 16,
                        ),
                        label: Text(
                          c.imageUrl == null || c.imageUrl!.isEmpty
                              ? 'AI로 캐릭터 이미지 생성 (💎 1)'
                              : '이미지 다시 생성',
                          style: const TextStyle(
                              color: Colors.cyanAccent, fontSize: 12),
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
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildInlineField(
              label: '이름 *',
              hint: '캐릭터 이름',
              initialValue: c.name,
              onChanged: (v) => c.name = v,
            ),
            const SizedBox(height: 8),
            _buildInlineField(
              label: '성격',
              hint: '예: 냉소하고 분석적, 따뜻하고 열정적',
              initialValue: c.personality,
              onChanged: (v) => c.personality = v,
            ),
            const SizedBox(height: 8),
            _buildInlineField(
              label: '말투',
              hint: '예: 존댓말, 반말, 전문용어 자주 사용',
              initialValue: c.speechStyle,
              onChanged: (v) => c.speechStyle = v,
            ),
            const SizedBox(height: 8),
            _buildInlineField(
              label: '외형 묘사 (선택)',
              hint: '예: 빨간 머리카락, 큰 키, 검은 눈동자',
              initialValue: c.imageDescription ?? '',
              onChanged: (v) =>
                  c.imageDescription = v.trim().isEmpty ? null : v,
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
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 80,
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
      ],
    );
  }

  Widget _buildCounter(int current, int minimum) {
    final ok = current >= minimum;
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        '$current / $minimum자 이상',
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
                ? '🏆 기대작 선정 조건 달성!'
                : (isPass ? '✅ 등록 가능' : '❌ 등록 불가 (60점 미만)'),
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
          _buildScoreRow('독창성', _evalResult!['originality'] as int?),
          _buildScoreRow('며입도', _evalResult!['immersion'] as int?),
          _buildScoreRow('캐릭터 매력', _evalResult!['character_appeal'] as int?),
          _buildScoreRow('상호작용성', _evalResult!['interactivity'] as int?),
          const SizedBox(height: 24),
          if (isPass)
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _publishContent,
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
                    : const Text(
                        '이 작품 퍼블리시 하기',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            )
          else
            const Text(
              '재평가는 1시간 이후에 가능합니다.',
              style: TextStyle(color: Colors.redAccent),
            ),
        ],
      ),
      ),
    );
  }

  Widget _buildScoreRow(String label, int? score) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white70)),
          Text('${score ?? 0}점',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
