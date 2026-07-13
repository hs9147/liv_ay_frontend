part of 'ugc_creation_screen.dart';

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
  String intro; // 소개 (100자 이내 요약)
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
  String? closeupImageUrl;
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
    this.intro = '',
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
    this.closeupImageUrl,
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
  List<int> stageRange = []; // 0~6 정수 척도, 예) [1, 5]
  _EventTriggers triggers = _EventTriggers();
  EventPriority priority = EventPriority.main; // 0=긴급 1=메인 2=서브 3=일상
  bool allowRepeat = false;
  List<String> onstageCharacters = [];
  final Set<String> expandedFields = {};
}

class _EpisodeInfo {
  String episodeId;
  int episodeNumber;
  String title;
  String text;
  String eventId;
  int charOffset;
  int charLength;

  _EpisodeInfo({
    this.episodeId = '',
    this.episodeNumber = 1,
    this.title = '',
    this.text = '',
    this.eventId = '',
    this.charOffset = 0,
    this.charLength = 0,
  });
}

// ── 캐릭터 선택 가능 필드 목록 (key, label, hint) ────────────────────────────────
const _kCharStaticFields = [
  ('intro', '소개', '캐릭터를 소개하는 100자 이내 요약'),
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

// ── 음성 미리듣기 샘플 문장 pool (톤 중립, 짧게) ──────────────────────────────
const _kVoicePreviewSentences = [
  '안녕하세요, 만나서 반갑습니다.',
  '오늘은 날씨가 참 좋네요.',
  '이제 이야기를 시작해 볼까요?',
  '조금만 기다려 주시겠어요?',
  '함께 가 주셔서 고맙습니다.',
];
