# Liv-ay 프론트엔드 현재 상태 명세서

> **작성일:** 2026-05-21
> **기준 브랜치:** `claude/refactor-event-triggers-vxq8O` (main 기준 최신)
> **Flutter SDK:** `^3.11.5` (Dart 3.x)
> **최종 적용 변경:** v2.31 Event.triggers 리팩토링, v2.32 성별/연령대 UI 개선

---

## 1. 프로젝트 개요

Liv-ay는 **AI 기반 인터랙티브 내러티브 게임 플랫폼**이다.
- 사용자(크리에이터)가 캐릭터·사건·시노프시스를 작성하고 콘텐츠를 퍼블리시
- 다른 사용자가 해당 콘텐츠를 싱글/멀티플레이로 플레이
- AI가 씬을 생성하고 선택지를 제공

---

## 2. 기술 스택

| 항목 | 내용 |
|------|------|
| 프레임워크 | Flutter (크로스플랫폼: iOS, Android, Web) |
| 상태관리 | Riverpod v3 (`StateNotifierProvider`, `NotifierProvider`, `FutureProvider`) |
| HTTP 클라이언트 | Dio v5 (인터셉터로 Firebase 토큰 자동 주입) |
| 인증 | Firebase Auth (Google, Apple, 이메일) |
| 실시간 | SSE (Server-Sent Events) — 멀티플레이 룸 상태 스트리밍 |
| 오디오 | just_audio |
| 결제 | in_app_purchase (iOS App Store / Google Play) |
| 광고 | google_mobile_ads |
| 로컬저장 | shared_preferences (임시저장 드래프트) |

---

## 3. API 클라이언트 (`lib/core/api_client.dart`)

### Base URL 결정 로직

```dart
static const _envBase = String.fromEnvironment('API_BASE_URL');
static String get baseUrl {
  if (_envBase.isNotEmpty) return _envBase;   // --dart-define 주입 최우선
  if (kDebugMode) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
      return 'http://10.0.2.2:8000/api/v1';     // Android 에뮬레이터
    return 'http://192.168.219.100:8000/api/v1'; // iOS/Web 개발(LAN)
  }
  return 'http://182.211.50.119:8000/api/v1';  // ⚠️ 운영 폴백(평문 HTTP·IP)
}
```

빌드 시: `flutter build apk --dart-define=API_BASE_URL=https://...`

> 🔴 **출시 차단(보안):** 운영 폴백이 **평문 HTTP + 하드코딩 IP**다.
> Bearer 토큰이 평문 전송되어 MITM 노출 위험이 있고 iOS ATS / Android cleartext 정책에
> 걸린다. 운영 도메인 확정 시 **HTTPS**로 교체 필요. (코드 리뷰 2026-06-21 #1 참조)

### 인터셉터 규칙

- 모든 요청에 `Authorization: Bearer <Firebase ID Token>` 자동 추가
- 토큰 캐시 우선, **401 발생 시에만** force refresh (`forceRefresh: true`)
  → Firebase 할당량 보호 — 변경 금지
- 에러 응답 → `ApiException(statusCode, message)` 로 래핑

### API 엔드포인트 전체 목록

#### Auth
| 메서드 | 경로 | 설명 |
|--------|------|------|
| POST | `/auth/register` | 회원가입 (닉네임) |
| GET | `/auth/me` | 내 프로필 조회 |
| POST | `/auth/phone-verify` | 전화 본인인증 |
| POST | `/auth/email-verify/send` | 이메일 인증코드 발송 |
| POST | `/auth/email-verify/confirm` | 이메일 인증코드 확인 |
| POST | `/auth/daily-coin` | 일일 코인 수령 |
| POST | `/auth/ad-watch` | 광고 시청 코인 |
| POST | `/auth/gem-to-coin?gem_amount=N` | 보석→코인 전환 |
| POST | `/auth/adult-verify` | 성인 인증 |
| POST | `/auth/adult-verify/start` | 성인 인증 외부 URL 발급 |
| POST | `/auth/nsfw-filter` | NSFW 필터 토글 |
| PATCH | `/auth/nickname` | 닉네임 변경 |
| PATCH | `/auth/language` | UI/게임 언어 변경 |
| PATCH | `/auth/notifications` | 알림 수신 토글 |
| PATCH | `/auth/preferences` | 선호 카테고리/플레이모드 |
| POST | `/auth/fcm-token` | FCM 토큰 등록 |
| POST | `/auth/withdraw` | 탈퇴 요청 |
| DELETE | `/auth/withdraw` | 탈퇴 취소 |
| GET | `/auth/creator-status` | 크리에이터 상태 |
| POST | `/auth/claim-monthly-gem` | 월 보석 수령(PRO) |
| GET | `/auth/usage` | 사용량 조회 |

#### Content
| 메서드 | 경로 | 설명 |
|--------|------|------|
| GET | `/content/list` | 목록 조회 (featured, trending, 검색, category, play_mode) |
| GET | `/content/{id}` | 상세 조회 |
| GET | `/content/me/{id}` | 내 콘텐츠 상세(작성자 전용) |
| GET | `/content/me/list` | 내 콘텐츠 목록 |
| POST | `/content/draft` | 임시저장(초안 생성) |
| POST | `/content` | 콘텐츠 생성 |
| PATCH | `/content/{id}` | 콘텐츠 수정 |
| DELETE | `/content/{id}` | 콘텐츠 삭제 |
| POST | `/content/{id}/duplicate` | 콘텐츠 복제 |
| POST | `/content/{id}/publish` | 퍼블리시 |
| POST | `/content/{id}/unpublish` | 퍼블리시 취소 |
| POST | `/content/{id}/register` | 작품 등록 |
| POST | `/content/{id}/unregister` | 작품 등록 취소 |
| POST | `/content/{id}/evaluate` | AI 평가 (흥행 기대치) |
| POST | `/content/{id}/report` | 콘텐츠 신고 |
| POST | `/content/{id}/characters/merge` | 캐릭터 병합 |
| POST | `/content/rate` | 평점 제출 |
| POST | `/content/extract-structure` | AI 구조 추출 (무료) |
| POST | `/content/extract-structure-stream` | AI 구조 추출 (유료, SSE) |
| POST | `/content/generate/cover` | 표지 이미지 생성 |
| GET | `/content/popular-keywords` | 인기 키워드 |
| GET | `/content/search/trending` | 인기 검색어 |
| GET | `/content/authors/trending` | 인기 작가 |

#### Game (싱글플레이)
| 메서드 | 경로 | 설명 |
|--------|------|------|
| POST | `/game/start` | 게임 시작 |
| POST | `/game/next` | 다음 턴 (선택지/커스텀 제출) |
| POST | `/game/end` | 게임 종료 |
| GET | `/game/sessions` | 세션 목록 |
| DELETE | `/game/sessions/{sessionId}` | 세션 삭제 |
| POST | `/game/hint` | 선택지 힌트 |
| POST | `/game/generate/image` | 씬 이미지 생성 |
| POST | `/game/generate/video` | 씬 비디오 생성 |

#### Multi (멀티플레이)

> ⚠️ 경로 규칙: **room 단위**는 `/multi/room/{id}/...`, **party 단위**는
> `/multi/{id}/party/{pid}/...` (party 경로엔 `room` 세그먼트 없음).

| 메서드 | 경로 | 설명 |
|--------|------|------|
| POST | `/multi/room/create` | 방 생성 |
| GET | `/multi/room/content/{contentId}` | 공개 방 목록 |
| GET | `/multi/room/{id}` | 방 상태 조회 |
| GET | `/multi/room/{id}/stream` | SSE 실시간 스트림 |
| GET | `/multi/{id}/solo-scene` | 내 솔로 씬 조회 |
| POST | `/multi/room/join/code/{roomCode}` | 코드로 입장 |
| POST | `/multi/room/{id}/join` | ID로 입장 |
| POST | `/multi/room/{id}/start` | 게임 시작 (호스트) |
| DELETE | `/multi/room/{id}` | 게임/인스턴스 종료 |
| GET | `/multi/room/{id}/notifications` | 알림 조회 |
| POST | `/multi/notifications/unread-counts` | 미읽음 수 일괄 조회 |
| POST | `/multi/{id}/party/create` | 파티 생성 |
| POST | `/multi/{id}/party/{pid}/ready` | 준비 토글 |
| POST | `/multi/{id}/party/{pid}/join` | 파티 합류 신청 |
| POST | `/multi/{id}/party/{pid}/leave` | 파티 탈퇴 |
| POST | `/multi/{id}/party/{pid}/rename` | 파티 이름 변경 |
| POST | `/multi/{id}/party/{pid}/kick/{uid}` | 멤버 강퇴 |
| POST | `/multi/{id}/party/{pid}/solo` | 솔로 모드 토글 |
| POST | `/multi/{id}/party/{pid}/character` | 캐릭터 선택 |
| POST | `/multi/{id}/party/{pid}/next` | 행동 제출 |
| POST | `/multi/{id}/party/{pid}/timeout` | 타임아웃 처리 |
| POST | `/multi/{id}/party/{pid}/vote/expel/{uid}` | 방출 투표 제안 |
| POST | `/multi/{id}/party/{pid}/vote/{vid}` | 투표 응답 |
| POST/GET | `/multi/{id}/party/{pid}/chat` | 파티 채팅 |
| POST/GET | `/multi/{id}/party/{pid}/media` | 파티 미디어 공유 |
| POST/GET | `/multi/{id}/dm/{uid}` | 1:1 DM |

#### 게임 진행 스키마 (start / next) — 싱글 · 멀티 공통 Scene

> 출처: `core/api_client.dart`, `providers/game_state_provider.dart`,
> `screens/home_screen.dart`, `models/game_scene.dart`, `providers/multi_game_provider.dart`.

##### 싱글플레이 `POST /game/start`

요청 (`startGame`):
```json
{ "content_id": "abc123", "slot": 1, "is_my_content": true }
```
`is_my_content`는 내 작품 플레이 시에만 포함(생략 가능).

응답 (`home_screen.dart`에서 소비):
```json
{
  "session_id": "uuid",        // 필수 — 이후 /game/next, /game/end에 사용
  "first_scene": { /* Scene 객체 */ },
  "debug": { },                // 선택(디버그 패널)
  "char_states": { }           // 선택(디버그)
}
```

##### 싱글플레이 `POST /game/next`

요청 (`nextTurn`) — `choice_id` / `custom_text`는 **둘 중 하나만**, null이면 자동 생략:
```json
{ "session_id": "uuid", "choice_id": 2 }
{ "session_id": "uuid", "custom_text": "직접 입력한 행동" }
```

응답 — **Scene 객체가 최상위에 평면(flat)으로** 반환 (`game_state_provider.dart`):
```json
{
  "scene_id": "s_002", "situation": "...", "outcome_description": null,
  "background_image_url": "https://...",
  "characters_on_scene": [ /* CharacterOnScene */ ],
  "dialogue": "...", "choices": [ /* Choice */ ],
  "bgm_hint": { "action": "play|stop", "url": "..." },
  "sfx_hints": ["door_open"], "tts_configs": [ { } ],
  "coin_balance": 97, "turn_count": 3,
  "warning_message": null,          // 안전 필터 경고
  "should_show_rating": false,      // 종료 평가 노출 플래그
  "debug": { }, "char_states": { }  // 선택
}
```

##### 멀티플레이 게임 시작 / 행동

- 시작: `POST /multi/room/{instanceId}/start` (`startMultiGame`, 호스트). 본문 없음.
  → 응답 상태는 **Room SSE 스트림**(`/multi/room/{id}/stream`)으로 전달, 직접 파싱 안 함.
- 행동 제출: `POST /multi/{instanceId}/party/{partyId}/next` (`submitMultiAction`):
  ```json
  { "choice_id": 2 }                 // 또는
  { "custom_text": "..." }           // 빈 문자열이면 미포함
  ```
  응답 (`multi_game_provider.submitAction`):
  ```json
  {
    "waiting": true,                 // 동기 모드: 다른 파티/파티원 제출 대기
    "is_solo": false,                // true면 솔로 행동 → display_scene 직접 포함
    "display_scene": { /* Scene */ },// 솔로 응답에만(Room SSE에 미포함)
    "warning_message": null
  }
  ```
- 일반 씬 진행은 응답이 아니라 **Room SSE**로 수신 → `MultiInstance.fromJson` →
  `party.displayScene`(= Scene 객체)로 반영. 솔로 씬은 SSE에 없어 재입장 시
  `GET /multi/{instanceId}/solo-scene`로 별도 조회(`display_scene` 또는 `scene` 키).

##### Scene 객체 (`GameScene.fromJson`)

| 필드 | 타입 | 비고 |
|---|---|---|
| `scene_id` | string | |
| `situation` | string | |
| `outcome_description` | string? | |
| `background_image_url` | string | |
| `characters_on_scene` | CharacterOnScene[] | |
| `dialogue` | string | |
| `choices` | Choice[]? | |
| `bgm_hint` | object? | `{action: "play"\|"stop", url}` |
| `sfx_hints` | (string\|{hint})[] | 빈 문자열 필터 |
| `tts_configs` | object[] | `synthesizeTts`에 그대로 전달 |
| `coin_balance` | int | 서버 권위값 |
| `turn_count` | int | |
| `warning_message` | string? | 안전 필터 경고 |

**CharacterOnScene** — `current_state`는 중첩 객체:

| 필드 | 타입 | 기본값 |
|---|---|---|
| `character_id` | string | |
| `index` | int | 0 |
| `image_url` | string | |
| `current_state.mood` | string | `neutral` |
| `current_state.outfit` | string | `default` |
| `current_state.position` | string | `center` |
| `current_state.position_index` | int | 0 |

**Choice**:

| 필드 | 타입 | 비고 |
|---|---|---|
| `id` | int | |
| `text` | string | |
| `choice_type` | string? | `conservative` \| `progressive` \| `move` |
| `estimated_change` | int? | |
| `estimated_risk` | double? | |
| `is_custom` | bool | |

##### 멀티 대기 응답 (선착순/동기 모드, 싱글 경로 공용)

씬 대신 `{ "status": "waiting" }` → `isWaiting=true`로 전환, 씬은 SSE/Firestore로 도착.

#### Image / Media
| 메서드 | 경로 | 설명 |
|--------|------|------|
| GET | `/image/styles` | 이미지 스타일 목록 |
| POST | `/image/generate/character` | 캐릭터 이미지 생성 |
| POST | `/content/generate/cover` | 표지 이미지 생성 |
| POST | `/game/generate/image` | 씬 이미지 생성 |
| POST | `/game/generate/video` | 씬 비디오 생성 |
| GET | `/media/library` | 미디어 라이브러리 |
| POST | `/media/{id}/apply` | 미디어 적용 |
| DELETE | `/media/{id}` | 미디어 삭제 |

> ⚠️ 씬 이미지/비디오는 `/image/...`가 아니라 `/game/generate/...`, 표지는
> `/content/generate/cover`다. 미디어 관리는 `/media/...` 네임스페이스.

#### Credit / Shop / Audio
| 메서드 | 경로 | 설명 |
|--------|------|------|
| GET | `/credit/products` | 상품 목록 |
| POST | `/credit/purchase` | 결제 영수증 검증 |
| POST | `/credit/cash-purchase` | 현금 결제 |
| GET | `/credit/transactions` | 거래 내역 |
| GET | `/credit/revenue` | 크리에이터 수익 |
| GET | `/credit/cash-rate` | 현금화 환율 |
| POST | `/credit/cashout` | 정산 요청 |
| GET | `/shop/items` | 상점 아이템 목록 |
| GET | `/shop/items/{id}` | 상점 아이템 단건 |
| POST | `/shop/purchase` | 상점 구매 |
| GET | `/audio/catalog` | 오디오 카탈로그 |
| POST | `/audio/tts` | TTS 합성 (WAV bytes) |

---

## 4. 상태관리 (`lib/providers/`)

### UserState (`user_provider.dart`)

```dart
class UserState {
  final int coins, gems;
  final bool isPro;             // subscription_plan == 'pro'
  final bool isProCreator;      // is_pro_creator
  final DateTime? subscriptionExpiresAt;
  final bool isRewardEligible;
  final bool isAdultVerified;
  final int adWatchCount;
  final DateTime? adNoExpiry;
  final DateTime? withdrawRequestedAt;
  final DateTime? nicknameChangedAt;
  final String nickname;
  final String? uid;

  // 계산 게터
  bool get adsDisabled => isPro || (adNoExpiry?.isAfter(DateTime.now()) ?? false);
  bool get hasPendingWithdraw => withdrawRequestedAt != null;
  int get maxCharacters => isProCreator ? 10 : 3;
  int get maxEvents => isProCreator ? 100 : 9;
  int get contextMaxLength => isProCreator ? 100000 : 9000;
}
```

`/auth/me` 응답 매핑: `coin → coins`, `gem → gems`, `subscription_plan == 'pro' → isPro`

### GameState (`game_state_provider.dart`) — 싱글/멀티 공용

```dart
class GameState {
  final String sessionId, contentId;
  final GameScene? currentScene;
  final bool isProcessing, isEndingGame;
  final List<String> unlockedCharacters;
  final Map<String, String> charIdToName;
  final String? protagonistCharId;        // 주인공 character_id (디버그 표시용)
  final Map<String, dynamic> debugState;  // debug 패널용
  final bool shouldShowRating;
  final GameErrorType? fatalError;
  // 멀티플레이어 전용
  final bool isWaiting;          // 다른 플레이어 제출 대기 중
  final List<String> actionQueue; // 제출 완료된 플레이어 uid 목록
}
```

### MultiGameState (`multi_game_provider.dart`) — 멀티플레이

```dart
class MultiGameState {
  final MultiInstance? room;
  final bool isLoading;
  final String? error;
  final bool isWaiting;      // sync 모드: 파티원 대기
  final GameScene? soloScene; // 솔로 행동 씬
}
```

SSE 구독 흐름:
1. `createRoom()` / `joinRoom()` → `_listenSse(instanceId)` 호출
2. `GET /multi/room/{id}/stream` → newline-delimited JSON
3. 각 이벤트 → `MultiInstance.fromJson()` → state 갱신
4. 에러/완료 → 5초/3초 후 재연결 (`_disposed` 플래그 체크)

### Home/Content Providers (`home_provider.dart`)

```dart
final featuredContentsProvider = FutureProvider<List<ContentSummary>>(...)
final trendingContentsProvider = FutureProvider<List<ContentSummary>>(...)
final gameSessionsProvider = FutureProvider<List<Map<String, dynamic>>>(...)
final contentSearchProvider = FutureProvider.family<List<ContentSummary>, String>(...)
```

---

## 5. 모델 (`lib/models/`)

### ContentSummary

```dart
class ContentSummary {
  final String contentId, authorUid, title, synopsis;
  final int evalScore;    // 흥행 기대치 0-100
  final bool isAdult, isFeatured;
  final int playCount;
  final String? thumbnailUrl;
}
```

### GameScene

```dart
class GameScene {
  final String sceneId, sessionId, situation, dialogue, backgroundImageUrl;
  final String? outcomeDescription;
  final String? aiUnderstood;          // AI가 이해한 유저 행동 요약 (situation 아래 표시)
  final List<CharacterOnScene> charactersOnScene;
  final List<Choice>? choices;
  final Map<String, dynamic>? bgmHint;
  final List<String> sfxHints;
  final List<Map<String, dynamic>> ttsConfigs;
  final int coinBalance;
  final int turnCount;
}

class Choice {
  final int id;
  final String text;
  final String? choiceType;    // 'conservative' | 'progressive' | 'move'
  final int? estimatedChange;
  final double? estimatedRisk;
  final bool isCustom;
}
```

### MultiInstance (멀티플레이)

```dart
class MultiInstance {
  final String instanceId, roomCode, contentId, hostUid;
  final InstanceStatus status;   // waiting | active | paused | ended
  final String gameMode;          // 'sync' | 'async'
  final int turnTimeLimit;        // 0 = 무제한
  final int maxPlayers, partySizeLimit;
  final bool allowLateJoin, allowPartyChange;
  final Map<String, RoomPlayer> roomPlayers;
  final Map<String, Party> parties;

  Party? myParty(String uid) => ...
}

class Party {
  final String partyId, status;
  final int turnCount;
  final GameScene? currentScene;
  final String? currentSceneStatus;  // ready | processing | error
  final TimerState timerState;
  final Map<String, PartyMember> members;
  final Map<String, PartyVote> activeVotes;

  PartyVote? get pendingVote => ...  // status == "pending" 첫 번째
}
```

### EventEnums (`event_enums.dart`)

```dart
enum EventPriority { urgent(0), main(1), sub(2), daily(3) }
// labels: 긴급, 메인, 서브, 일상

enum EventStage { none(0), intro(1), develop(2), crisis(3), climax(4), conclusion(5), end(6) }
// labels: 미발생, 도입, 전개, 위기, 절정, 결론, 종료
```

---

## 6. 화면 목록 (`lib/screens/`)

| 파일 | 역할 |
|------|------|
| `auth_screen.dart` | 로그인 / 회원가입 |
| `home_screen.dart` | 홈 (추천/트렌딩 콘텐츠, 일일 코인, 게임 시작) |
| `main_navigation.dart` | 하단 탭 내비게이션 |
| `gameplay_screen.dart` | 싱글 게임플레이 (씬, 선택지, 디버그 패널) |
| `ugc_creation_screen.dart` | 콘텐츠 제작 (캐릭터·관계·사건·오디오 폼, AI 추출) |
| `content_creation_hub.dart` | 내 콘텐츠 목록 (크리에이터용) |
| `creator_dashboard.dart` | 크리에이터 대시보드 (수익, 퍼블리시 현황) |
| `multi_lobby_screen.dart` | 멀티 로비 (방 생성/입장, 파티 구성, 캐릭터 선택) |
| `multi_gameplay_screen.dart` | 멀티 게임플레이 (씬, 타이머, 투표, 채팅) |
| `my_page_screen.dart` | 마이페이지 (닉네임, 성인 인증, 탈퇴) |
| `profile_menu_screen.dart` | 프로필 메뉴 (구독, PRO 크리에이터 스튜디오) |
| `store_screen.dart` | 상점 (보석 구매) |
| `pro_subscription_screen.dart` | PRO 구독 |
| `character_chat_screen.dart` | 캐릭터 채팅 |
| `image_generation_screen.dart` | 이미지 생성 |
| `media_library_screen.dart` | 미디어 라이브러리 |
| `transactions_screen.dart` | 거래 내역 |
| `report_screen.dart` | 신고 |

---

## 7. 위젯 (`lib/widgets/`)

| 파일 | 역할 |
|------|------|
| `party_status_bar.dart` | 파티 멤버 아바타 + 상태 아이콘 |
| `turn_timer_widget.dart` | 턴 타이머 (LinearProgressIndicator) |
| `vote_dialog.dart` | 방출/합류 투표 다이얼로그 |
| `party_chat_panel.dart` | 파티 채팅 + 1:1 DM 탭 패널 |
| `rating_stars.dart` | 별점 위젯 (`should_show_rating` 서버 플래그 의존) |
| `empty_state.dart` | 빈 상태 표시 위젯 |

---

## 8. 콘텐츠 제작 화면 상세 (`ugc_creation_screen.dart`)

### 데이터 클래스

```dart
class _CharacterInput {
  List<String> titles;
  String name, race, personality, speechStyle, gender, ageGroup;
  int? age;
  String appearance, face, bodyType, skinTone, atmosphere, job;
  String secret, hidden, forbidden, talent;
  String background, goals, plans, values, restrictions, desires, abilities, trauma;
  String? imageUrl, characterId;
  final _VoiceSettings voiceSettings;
  final Map<String, Map<String, dynamic>?> emotionBgmItems;  // 희/노/애/락
  // 멀티플레이 전용
  bool requiredAppearance, isPlayable;
  // 싱글플레이 전용 — 주인공 지정 (1명만 true)
  bool isProtagonist;
}

class _RelationshipInput {
  String charA, charB;
  int affection;   // 호의 0-100
  int hostility;   // 악의 0-100
  int trust;       // 신뢰 0-100
  int fear;        // 두려움 0-100
}

// v2.31에서 trigger_hint 제거 후 구조화된 triggers로 교체
class _EventInput {
  String name, description;
  _EventTriggers triggers;      // v2.31 신규
  EventPriority priority;
  List<String> requiredCharacters;
}

class _EventTriggers {
  List<_TriggerEventStage> eventStages;
  List<_TriggerEventResult> eventResults;
  List<_TriggerCharacterState> characterStates;
  List<_TriggerCharacterRelation> characterRelations;
  List<_TriggerCharacterLocation> characterLocations;
  String currentTime;
  List<String> requiredCharacters;   // 발생 필요 캐릭터 (trigger용)
  List<String> forbiddenCharacters;  // 발생 불가 캐릭터 (trigger용)
}
```

### API 페이로드 구조

**이벤트 페이로드 (`_buildEventsPayload`)**:
```json
{
  "event_id": "evt_0_<timestamp>",
  "name": "...",
  "description": "...",
  "triggers": {
    "event_stages": [{"event_id": "...", "event_name": "...", "stage": 2}],
    "event_results": [{"event_id": "...", "event_name": "...", "stage": 5, "result": "..."}],
    "character_states": [{"character_name": "...", "stat": "joy", "min_value": 70}],
    "character_relations": [{"char_a": "...", "char_b": "...", "relation": "affection", "min_value": 60}],
    "character_locations": [{"character_name": "...", "location_keyword": "숲"}],
    "current_time": "밤",
    "required_characters": ["이름A"],
    "forbidden_characters": ["이름B"]
  },
  "priority": 1,
  "required_characters": ["이름A"]
}
```

**stat 선택지:** `joy | anger | sadness | pleasure | stamina | reason | will | injury | stress | fatigue`
(감정: joy/anger/sadness/pleasure · 에너지: stamina/reason/will · 장애: injury/stress/fatigue)
**relation 선택지:** `affection | hostility | trust | fear`

### 임시저장 흐름

1. `_titleCtrl`, `_synopsisCtrl`, `_contextCtrl` 변경 → 2초 후 `_saveDraft()` 자동 호출
2. `_saveDraft()` → `jsonEncode(_buildEventsPayload())` → SharedPreferences 저장
3. `_loadDraft()` → `_parseExtractedEvents(eventsRaw)` → `_parseTriggers()` 로 복원

### 퍼블리시 규칙

- `_contentStatus == 'registered'`(작품등록 완료) 콘텐츠는 `_isRegistrationLocked == true` → AI 재추출 불가, 캐릭터/이벤트 등 구조 편집 잠금
- 잠금 해제: `_confirmUnlockEdit()` → 확인 다이얼로그 → `apiClient.unpublishContent(contentId)` 호출 → 성공 시 `_contentStatus = 'saved'`, `_isPublished = false`, `_editUnlocked = true`로 전환되어 편집 가능
- 퍼블리시 전: `POST /content`(신규) 또는 `PATCH /content/{id}`(기존) → 저장 후 `POST /content/{id}/publish`
- 퍼블리시 후: 수정 후 다시 퍼블리시 (자동 재평가는 없음)

---

## 9. 게임플레이 화면 상세 (`gameplay_screen.dart`)

### 디버그 패널 (`_showDebugSheet`)

- `debugState` 읽기: `ref.read(gameStateProvider).debugState`
- `worldState = debugState['world_state']`에서:
  - `active_event_ids`, `finished_event_ids`, `possible_event_ids` (debug 전용)
  - `current_time`, `current_place`
  - `events` (단계별 요약 수)
- `charStates = debugState['char_states']`에서 감정/에너지/장애/위치 표시
- `resolveChar(id, [cs])`: `character_id` → 표시 이름 변환 헬퍼
  - `id == protagonistCharId`이고 `playerNickname`이 있으면 → 플레이어 닉네임
  - `charIdToName`에 있으면 → 해당 이름
  - 없으면 `cs['role_hint']` + "(임시)" 또는 `id` 그대로
- "캐릭터 관계" 섹션: `charStates[id]['relationships']`를 순회하여 `호의/악의/신뢰/두려움` 값을 `resolveChar`로 변환한 이름과 함께 `A→B: 호의n 악의n ...` 형식으로 표시 (relationships의 키는 한글/영문 모두 허용)

> `possible_event_ids`는 `debug.world_state`에서만 읽음.
> `state_changes.possible_event_ids`는 v2.31에서 백엔드 제거 — 프론트는 영향 없음 (`?? []` 폴백).

### 표시 텍스트

- `situation` 아래에 `aiUnderstood`(AI가 이해한 유저 행동 요약)가 있으면 추가로 표시 (`gameAiUnderstoodPrefix` 접두사)

### Optimistic UI 패턴

선택지 탭 → 즉시 UI 응답 → 백엔드 응답 대기 → 씬 교체
`WidgetsBindingObserver` 기반 pause/resume 으로 백그라운드 시 SSE 일시정지 (DB 비용 방어)

---

## 10. 멀티플레이 화면 상세

### 타이머 패턴 (버그 방지 필수)

```dart
int _lastTurnCount = -1;

// ref.listen 콜백 안에서만 호출 — build() 내 호출 금지
if (timeLimitSec > 0 && party.turnCount != _lastTurnCount) {
  _lastTurnCount = party.turnCount;
  _startTimeoutTimer(party, timeLimitSec);
}
```

### 투표 팝업

`ref.listen`으로 `pendingVote` 변경 감지 → `VoteDialog` 표시.
`Party.activeVotes` 중 `status == "pending"` 첫 번째 항목.

### SSE 재연결

```dart
bool _disposed = false;

void _listenSse(String instanceId) async {
  _cancelSse();          // 진입 시 이전 client/subscription 정리(누수 방지)
  // 에러 시 5초 후 재연결
  // 완료 시 3초 후 재연결
  // 404/410 또는 ended 상태면 재연결 중단
  // _disposed 체크로 dispose 후 재연결 방지
}
```

> 재연결 시 이전 `_sseClient`/`_sseSub`를 닫지 않아 누수가 있었음 → `_listenSse`
> 진입부 `_cancelSse()`로 수정(코드 리뷰 2026-06-21 #5).

---

## 11. 서비스 레이어

### AdManager (`lib/services/ad_manager.dart`)

- `userState.adsDisabled` 체크 후 광고 노출 결정
- PRO 구독자 또는 `adNoExpiry` 미래 날짜인 경우 광고 제거
- `showRewardedAd()` — adsDisabled 시 SnackBar "광고 제거 구독 사용자..." 표시 후 return
- 광고 단위 ID는 **Google 테스트 리워드 광고단위 ID(`/` 포맷)** 사용 중
  (Android `.../5224354917`, iOS `.../1712485313`). 출시 전 운영 ID 교체 필요(F-P0-4).
  > 이전엔 App ID(`~`) 포맷이라 로드 실패했음 → 광고단위 ID로 정정(코드 리뷰 2026-06-21 #4).

### DeepLinkService (`lib/services/deep_link_service.dart`)

- 커스텀 스킴 `livay://join/<ROOM_CODE>` 초대 링크 파싱. `app_links`로 콜드/웜 스타트 처리.
- `host == 'join'`이면 `pathSegments.first`, 경로형(`livay:///join/CODE`)·`?code=` 쿼리형도 지원.
  > 기존엔 `pathSegments[1]`만 읽어 앱이 만든 `livay://join/CODE`가 항상 null이었음 →
  > 수정 완료(코드 리뷰 2026-06-21 #2).

### PurchaseManager (`lib/services/purchase_manager.dart`)

- `navigatorKey` + `ProviderContainer` 주입으로 GlobalContext 접근
- 결제 성공 → SnackBar "N보석이 충전되었습니다!" + `userProvider.fetchMe()`
- 결제 실패 → SnackBar "결제 검증에 실패했습니다..." (6초)
- 스토어 ID: `gem_1_1100`, `gem_6_5500`, `gem_30_22000`

### AudioManager (`lib/services/audio_manager.dart`)

- `just_audio` 기반
- 씬 BGM, 감정 BGM(캐릭터별 희/노/애/락), SFX 재생

---

## 12. 변경 이력 요약

| 버전 | 주요 변경 |
|------|----------|
| v1.x | 초기 싱글플레이, UGC 기본 폼 |
| v2.0 | 멀티플레이 Room/Party 시스템 (SSE, MultiInstance) |
| v2.1 | 퍼블리시 콘텐츠 저장 흐름, unpublish API, 14일 정산 UI |
| v2.32 | 성별(gender) UI 추가, 연령대 '고령'으로 수정, 탈퇴대기 화면 제한, 임시저장 버튼 개선 |
| v2.31 | `trigger_hint` → `EventTriggers` 구조화 |
| v2.33 | 디버그 패널 캐릭터 ID→이름 변환(`resolveChar`) 및 "캐릭터 관계" 섹션 추가, 주인공 닉네임 표시; 작품 편집 화면 — 싱글플레이 주인공 해제 로직 제거, 멀티플레이 playable/등장필수 항목 표시; 게임플레이 화면 `situation` 아래 `ai_understood` 표시 |
| 2026-06-21 | 코드 리뷰 수정: 딥링크 파싱 버그·SSE 재연결 누수·AdMob ID 포맷·`_getToken` 죽은 코드(`docs/code-review-2026-06-21.md`). 운영 API HTTPS 전환은 보류 |
| 2026-06-21 | API 섹션에 게임 진행 스키마(`/game/start`·`/game/next` 요청/응답, Scene·CharacterOnScene·Choice, 멀티 행동/대기) 추가 |
| 2026-06-21 | 엔드포인트 표 전체를 `api_client.dart` 실제 경로 기준으로 정정(Auth/Content/Game/Multi/Image·Media/Credit·Shop·Audio). 특히 멀티 party 경로(`/multi/{id}/party/...`)·행동(`.../next`)·코드입장(`/multi/room/join/code/{code}`) 바로잡음 |

---

## 13. 절대 변경 금지 항목 (헌법 조항)

1. **`gameplay_screen.dart`** — `WidgetsBindingObserver` + `_sessionSub.pause()/resume()` (DB 비용 방어)
2. **`rating_stars.dart`** — `should_show_rating` 서버 플래그 의존 구조
3. **`api_client.dart` 인터셉터** — `getIdToken()` 캐시 우선, 401 시에만 force refresh (Firebase 할당량 보호)
4. **클라이언트 코인/턴 직접 계산 금지** (어뷰징 방어 — 모든 수치는 서버 응답 기준)

---

## 14. P2 백로그 (미구현)

- [ ] 🔴 **(P0/출시차단) 운영 API HTTPS 전환** — 현재 평문 HTTP+IP (`api_client.dart` 운영 폴백)
- [ ] 현금화 화면 (`/credit/cashout`) — PRO 크리에이터 + 10,000 크레딧 이상 진입
- [ ] 거래 내역 화면 개선 (`transactions_screen.dart`)
- [ ] 캐릭터 채팅 화면 완성 (`character_chat_screen.dart`)
- [ ] 게임 세션 목록/이어하기 화면
- [ ] AdMob 광고 단위 ID 운영값 교체 (`ad_manager.dart`)
- [ ] IAP 상품 ID 양 스토어 등록 + Sandbox E2E 테스트
- [ ] Firebase 운영 키 파일 반영 (`flutterfire configure`)
- [ ] 외부 PASS/NICE SDK 연동 (성인 인증)
- [ ] 위젯/통합 테스트: gameplay_screen Optimistic UI, lifecycle pause 동작

---

## 15. 로컬 개발 환경

```bash
# iOS 시뮬레이터
flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1

# Android 에뮬레이터
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1

# 정적 분석
flutter analyze --no-fatal-infos

# 빌드
flutter build apk --dart-define=API_BASE_URL=https://api.liv-ay.com/api/v1
flutter build ipa --dart-define=API_BASE_URL=https://api.liv-ay.com/api/v1
```
