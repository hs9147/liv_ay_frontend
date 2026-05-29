# Liv-ay 프론트엔드 핸드오버 문서 — v1.7 ~ v1.91

> **브랜치:** `claude/add-media-generation-IWldn`
> **작성일:** 2026-05-18
> **커버 범위:** v1.7 표지 이미지 생성 → 요구사항 갭 수정 → v1.8 BGM·SFX·TTS → v1.9 커스텀 상점 → v1.91 오디오 UI 정리

---

## v1.7 — 표지 이미지 생성 + 사건 Enum

### 변경 파일

| 파일 | 내용 |
|---|---|
| `lib/screens/ugc_creation_screen.dart` | 표지 이미지 생성 버튼 + `_generateCoverImage()` |
| `lib/models/event_enums.dart` | `EventPriority`, `EventStage` enum + label 확장 |
| `lib/core/api_client.dart` | `generateCoverImage()` 추가 |

### 표지 이미지 생성 UI (`ugc_creation_screen.dart`)

Context 입력 란 아래에 "표지 이미지 생성 (1💎)" 버튼 추가.

```dart
_coverImageUrl   // 현재 표지 URL 상태
_isGeneratingCover  // 생성 중 여부

Future<void> _generateCoverImage() async {
  // 캐릭터 이미지가 없으면 "인물 없이 생성" 확인 다이얼로그
  // → apiClient.generateCoverImage(contentId, characterIds: [...])
  // → setState(() => _coverImageUrl = res['thumbnail_url'])
}
```

`_ensureDraftCreated()` 호출 필요 (콘텐츠 생성 후 생성 가능).

### 사건 Enum (`lib/models/event_enums.dart`)

```dart
enum EventPriority { urgent, main, sub, daily }
enum EventStage    { none, intro, develop, crisis, climax, conclusion, end }

extension EventPriorityLabel on EventPriority {
  String get label => ['긴급', '메인', '서브', '일상'][index];
}
extension EventStageLabel on EventStage {
  String get label => ['미발생', '도입', '전개', '위기', '절정', '결론', '종료'][index];
}
```

`_EventInput.priority` 타입: `EventPriority` (사건 카드 드롭다운에서 사용).

---

## 요구사항 갭 수정 (v1.1~v1.6 누락 항목)

### 변경 파일

| 파일 | 수정 내용 |
|---|---|
| `lib/screens/home_screen.dart` | 첫 콘텐츠 게시 CTA 배너 추가 |
| `lib/screens/store_screen.dart` | 캐시 상품 3종 번들로 교체 |
| `lib/screens/ugc_creation_screen.dart` | 임시저장 초안 감지 시 다이얼로그 |
| `lib/providers/user_provider.dart` | `firstContentPosted: bool` 필드 추가 |
| `lib/screens/gameplay_screen.dart` | 선택지·힌트 버튼에 코인 비용 표시 |

### 첫 콘텐츠 게시 CTA 배너 (`home_screen.dart`)

`user.firstContentPosted == false`일 때 출석 배너 아래에 배너 표시 → 탭 시 `ContentCreationHubScreen` 이동.

### 캐시 상품 3종 (`store_screen.dart`)

PRO 전용 캐시 상점:
- 💎 11개 → 500캐시 (`gem_small`)
- 💎 120개 → 5,000캐시 (`gem_large`)
- 🪙 1,200개 → 500캐시 (`coin_small`)

### 임시저장 다이얼로그 (`ugc_creation_screen.dart`)

"새로 작성하기" 탭 시 SharedPreferences에 임시저장 데이터 있으면:

```
임시저장된 내용이 있습니다
→ [삭제하고 새로 시작] / [이어서 작성하기]
```

`WidgetsBinding.instance.addPostFrameCallback((_) => _loadDraft())`로 첫 프레임 이후 표시.

### 코인 비용 표시 (`gameplay_screen.dart`)

- 선택지 버튼: `🪙 2` 배지
- 힌트 버튼: `🪙 1` 배지

---

## v1.8 — BGM·SFX·TTS 오디오 재생

### 신규/변경 파일

| 파일 | 내용 |
|---|---|
| `pubspec.yaml` | `just_audio: ^0.9.42` 추가, `assets/audio/sfx/` 등록 |
| `assets/audio/sfx/.gitkeep` | SFX 에셋 디렉터리 플레이스홀더 |
| `lib/services/audio_manager.dart` | `AudioManager` 신규 |
| `lib/models/game_scene.dart` | `bgmHint`, `sfxHints`, `ttsConfigs` 필드 추가 |
| `lib/screens/gameplay_screen.dart` | `_handleAudio()`, TTS 🔊 스텁, 디버그 패널 오디오 섹션 |
| `lib/core/api_client.dart` | `getAudioCatalog()` 추가 |

### AudioManager (`lib/services/audio_manager.dart`)

```dart
class AudioManager {
  final AudioPlayer _bgmPlayer = AudioPlayer();
  String? _currentBgmUrl;

  Future<void> playBgm(String url) async {
    if (url == _currentBgmUrl) return;  // 같은 URL 중복 재생 방지
    _currentBgmUrl = url;
    await _bgmPlayer.setUrl(url);
    await _bgmPlayer.setLoopMode(LoopMode.one);
    _bgmPlayer.play().ignore();
  }

  Future<void> stopBgm() async { ... }

  void playSfx(String event) {
    // assets/audio/sfx/{event}.mp3 재생
    // 재생 전 BGM 볼륨 0.2로 덕킹, 완료 후 1.0 복원
  }
}

final audioManagerProvider = Provider<AudioManager>((ref) {
  final mgr = AudioManager();
  ref.onDispose(mgr.dispose);
  return mgr;
});
```

BGM: Firebase Storage URL 스트리밍 (`just_audio` `setUrl`)
SFX: 앱 번들 에셋 (`assets/audio/sfx/{event}.mp3`)
SFX 덕킹: SFX 시작 전 BGM 볼륨 → 0.2, 완료 후 → 1.0

### GameScene 모델 변경 (`lib/models/game_scene.dart`)

```dart
class GameScene {
  // 기존 필드 ...
  final Map<String, dynamic>? bgmHint;   // {track_type, url, action}
  final List<String> sfxHints;           // ["select", "appear", ...]
  final List<Map<String, dynamic>> ttsConfigs;  // [{character_id, text, voice_profile, emotion}]
}
```

### 게임플레이 오디오 처리 (`gameplay_screen.dart`)

```dart
void _handleAudio(Map<String, dynamic> res) {
  final audio = ref.read(audioManagerProvider);
  final bgmHint = res['bgm_hint'] as Map?;
  if (bgmHint?['action'] == 'stop') {
    audio.stopBgm();
  } else if (bgmHint?['url'] != null) {
    audio.playBgm(bgmHint!['url'] as String);
  }
  final sfxHints = (res['sfx_hints'] as List? ?? []).cast<String>();
  for (final e in sfxHints) audio.playSfx(e);
}
```

`_sendAction()` 완료 후 `_handleAudio(res)` 호출.

### TTS 스텁

대화 컨테이너 우상단 🔊 버튼 → 탭 시:
```
음성 지원 준비 중입니다.  (SnackBar)
```

### 디버그 패널 오디오 섹션

`_showDebugSheet()` 내 오디오 섹션 추가:
```
🎵 BGM: [track_type] [...url 말미 30자] (action)
🔊 SFX: [sfx_hints 목록]
🗣 TTS: [char_id] tone=활발 age=성인 pitch=0.0 speed=1.00
```

---

## v1.9 — 커스텀 아이템 상점 탭

### 변경 파일

| 파일 | 내용 |
|---|---|
| `lib/screens/store_screen.dart` | TabBar 6탭 구조로 전환 |
| `lib/core/api_client.dart` | `getShopItems()`, `purchaseShopItem()` 추가 |

### 상점 TabBar (`store_screen.dart`)

`_StoreScreenState extends ConsumerState<StoreScreen> with SingleTickerProviderStateMixin`

탭 구성:
- Tab 0: 보석상 (기존 내용 그대로)
- Tab 1: UI 세트 (`ui_set`)
- Tab 2: 효과음 세트 (`sfx_set`)
- Tab 3: BGM 세트 (`bgm_set`)
- Tab 4: 캐릭터 BGM (`character_bgm_set`)
- Tab 5: 음성 컨셉 (`voice_concept`)

아이템 카드:
- 이름 + 설명
- 카테고리 배지
- 💎 N개 구매 버튼 (보유 중이면 비활성)

구매 후 `_shopOwned` 상태 갱신 → 버튼 "보유 중" 변경.

### API 추가 (`api_client.dart`)

```dart
Future<List<Map<String, dynamic>>> getAudioCatalog({String? category})
Future<List<Map<String, dynamic>>> getShopItems({String? category})
Future<Map<String, dynamic>> purchaseShopItem(String itemId)
```

모두 `{items: [...]}` 래퍼 언팩 처리됨.

---

## v1.91 — 음성 설정 UI 정리 + 감정별 BGM 드롭다운

### 변경 파일

| 파일 | 내용 |
|---|---|
| `lib/screens/ugc_creation_screen.dart` | 상황별 BGM 제거, 감정별 BGM 드롭다운, 메서드 추출 |
| `lib/services/audio_manager.dart` | `playSfx()` BGM 덕킹 추가 |

### 오디오 설정 섹션 변경 (`ugc_creation_screen.dart`)

**제거된 것:**
- "상황별 BGM" 섹션 (오프닝/전개/위기/엔딩 4개 드롭다운) — `situation_bgm` 삭제에 대응

**추가된 것:**
- 공통 메서드 `_onSelectCatalogItem()` — 카탈로그 아이템 선택 + 미구입 항목 구매 팝업 처리
- 공통 메서드 `_buildBgmDropdown()` — 소유/미소유 표시 드롭다운 위젯
  - 미소유 아이템: 🔒 아이콘 + 흰색 38% 텍스트
  - 소유 아이템: 흰색 70% 텍스트

### 캐릭터 카드 음성 설정 변경

**이전:**
```
음성 설정 (TTS)
연령대 [드롭다운]  톤 [드롭다운]
피치 슬라이더
속도 슬라이더
감정별 변주 (희/노/애/락)
  기쁨(희) P[슬라이더] S[슬라이더]
  분노(노) P[슬라이더] S[슬라이더]
  슬픔(애) P[슬라이더] S[슬라이더]
  즐거움(락) P[슬라이더] S[슬라이더]
```

**v1.91 이후:**
```
음성 설정 (TTS)
연령대 [소년|청년|성인|노인]  톤 [활발|냉정|다정|병약|차분|거침|고상|신비]
피치 슬라이더 (-3 ~ +3)
속도 슬라이더 (0.85 ~ 1.15)
감정별 BGM
  기쁨  [카탈로그 드롭다운]
  분노  [카탈로그 드롭다운]
  슬픔  [카탈로그 드롭다운]
  즐거움 [카탈로그 드롭다운]
```

감정별 BGM은 `_CharacterInput.emotionBgmItems` (`Map<String, Map<String, dynamic>?>`)에 저장됨.
payload: `AudioSettings.character_bgm[char_id][희|노|애|락]`

### 데이터 클래스 구조

```dart
class _VoiceSettings {
  String tone = '활발';     // 8종
  String ageGroup = '성인'; // 소년|청년|성인|노인
  double pitch = 0.0;       // -3 ~ +3
  double speed = 1.0;       // 0.85 ~ 1.15
}

class _CharacterInput {
  // ... 기존 필드
  final _VoiceSettings voiceSettings = _VoiceSettings();
  final Map<String, Map<String, dynamic>?> emotionBgmItems = {
    '희': null, '노': null, '애': null, '락': null,
  };
}
```

### `_buildAudioSettingsPayload()` 출력

```dart
{
  'theme_bgm': {'url': '...'},         // _themeBgmItem이 있을 때
  'character_bgm': {
    'char_id_or_name': {
      '희': {'url': '...'},
      '노': {'url': '...'},
    }
  }
}
```

### AI 추출 오디오 추천 자동 적용

`_extractStructureFromContext()` 완료 후:
```dart
final recs = res['audio_recommendations'] as Map<String, dynamic>?;
if (recs != null) _applyAudioRecommendations(recs);
```

`_applyAudioRecommendations()`:
- `theme_bgm_item_id` → `_audioCatalog`에서 매칭 → `_themeBgmItem` 설정
- `character_voices[name].tone` / `.age_group` → `_characters[idx].voiceSettings`에 적용

### 미구입 항목 처리

평가 전: `_confirmUnownedItems()` 호출 → 미구입 항목 목록 표시 → "제외하고 진행" 선택 시 해당 항목 null로 초기화:

```
선택한 오디오 항목 중 구매하지 않은 상품이 있습니다.
사용 불가 항목을 제외하고 진행하시겠습니까?
  🔒 메인 테마 BGM: 로맨스 BGM 세트
  🔒 홍길동 기쁨 BGM: 판타지 BGM 팩
[취소] [제외하고 진행]
```

---

## 신규 SFX 파일 배치 위치

SFX 파일은 앱 번들에 포함:
```
assets/audio/sfx/
  select.mp3     # 일반 선택지 클릭
  appear.mp3     # 새 캐릭터 등장
  tension.mp3    # 위기/절정 사건
  success.mp3    # 사건 성공적 종결 (stage=6)
  fail.mp3       # 사건 실패 종결 (stage=6)
```

파일이 없으면 `playSfx()` 내부에서 `catchError`로 무시됨 (크래시 없음).

---

## 검증 체크리스트

- [ ] 창작 화면 → 표지 이미지 생성 버튼 → 1💎 차감, `_coverImageUrl` 갱신
- [ ] 홈 화면 → 미게시 계정 → 첫 콘텐츠 게시 CTA 배너 표시
- [ ] "새로 작성하기" → 임시저장 있으면 다이얼로그 표시
- [ ] 게임플레이 선택지 → `🪙 2` 배지, 힌트 → `🪙 1` 배지
- [ ] 프로 상점 → 캐시 상품 3종 표시 (500/5000/500캐시)
- [ ] 상점 BGM 탭 → 아이템 카드 로드
- [ ] 아이템 구매 → 보석 차감 + "보유 중" 상태 변경
- [ ] 게임플레이 → 디버그 패널 → 오디오 섹션 `🎵 BGM / 🔊 SFX / 🗣 TTS` 표시
- [ ] TTS 🔊 버튼 → SnackBar "음성 지원 준비 중입니다."
- [ ] 캐릭터 카드 → 음성 설정 → 8종 톤 드롭다운, 4종 연령대, 피치/속도 슬라이더
- [ ] 캐릭터 카드 → 감정별 BGM 드롭다운 4개 (희/노/애/락)
- [ ] 미구입 카탈로그 항목 선택 → 구매 팝업 → 구매 성공 시 드롭다운에 선택 반영
- [ ] AI 추출 → `audio_recommendations` 적용 → 캐릭터 톤/연령대 자동 설정
- [ ] 평가 전 미구입 항목 있으면 → "제외하고 진행" 다이얼로그
