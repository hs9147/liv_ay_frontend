part of 'ugc_creation_screen.dart';

// ─────────────────────────────────────────────────────────────────────────
// UGC 입력 데이터 파싱/변환 헬퍼
//
// 추출 결과(JSON) 및 저장된 콘텐츠를 입력 모델(_CharacterInput 등)로 변환하거나,
// 입력 모델을 API 페이로드(Map)로 직렬화하는 순수 함수들.
// 화면 상태(state)에 의존하지 않으므로 ugc_creation_screen.dart 에서 분리함.
// ─────────────────────────────────────────────────────────────────────────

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
          intro: _asString(st['intro']),
          race: _normalizeRace(_asString(st['race'])),
          age: st['age'] as int?,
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
        parsed.isProtagonist = c['is_protagonist'] as bool? ?? false;
        parsed.isPlayable = st['is_playable'] as bool? ?? true;
        parsed.requiredAppearance = st['required_appearance'] as bool? ?? false;
        final voice = st['voice_profile'];
        if (voice is Map) {
          const validTones = ['활발', '냉정', '다정', '병약', '차분', '거침', '고상', '신비'];
          final tone = voice['tone'] as String? ?? '활발';
          parsed.voiceSettings.tone = validTones.contains(tone) ? tone : '활발';
          parsed.voiceSettings.pitch = (voice['pitch'] as num?)?.toDouble() ?? 0.0;
          parsed.voiceSettings.speed = (voice['speed'] as num?)?.toDouble() ?? 1.0;
        }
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
                  ?.map((e) => _asInt(e, fallback: 1).clamp(0, 6))
                  .toList() ??
              []
          ..triggers = data.containsKey('second_occurrence_condition')
              ? _parseExtractedEventTriggers(data)
              : _parseTriggers(
                  (data['triggers'] as Map<String, dynamic>?) ?? {},
                )
          ..priority = EventPriority.values[priority]
          ..allowRepeat = data['allow_repeat'] as bool? ?? false;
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

/// 종족 정규화: 인간(기본값)은 빈 값으로 취급해 'human' 강제/표시를 방지한다.
/// 인간이 아닌 종족만 그대로 반영한다.
String _normalizeRace(dynamic value) {
  final r = _asString(value);
  if (r.isEmpty) return '';
  if (r.toLowerCase() == 'human' || r == '인간') return '';
  return r;
}

/// 입력 필드의 최대 글자 수를 넘는 내용을 잘라낸다 (불러오기 시 초과 데이터 방지)
String _capLength(String value, int maxLength) =>
    value.length > maxLength ? value.substring(0, maxLength) : value;

const _kValidAgeGroups = {'불명', '아동', '청소년', '청년', '성인', '중년', '고령'};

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
