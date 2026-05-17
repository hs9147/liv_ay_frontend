# Liv-ay 프론트엔드 핸드오버 문서 — v1.3 ~ v1.6

> **브랜치:** `claude/add-media-generation-IWldn`
> **작성일:** 2026-05-17
> **커버 범위:** v1.3 미디어 생성 UI → v1.4 Firestore 직접 읽기 제거 → v1.5 캐릭터 UI 확장 + 티어 제한 → v1.6 디버그 모드

---

## v1.3 — 미디어 생성 UI

### 변경 파일

| 파일 | 내용 |
|---|---|
| `lib/core/api_client.dart` | `generateSceneImage()`, `generateSceneVideo()` API URL 수정 (`/game/scene/generate-*` → `/game/generate/*`) |
| `lib/screens/gameplay_screen.dart` | 영상 생성 비용 레이블 7💎 → 10💎 수정. `_firestoreScene` 필드 및 cloud_firestore import 추가 |
| `lib/screens/media_library_screen.dart` | 전면 재작성 — 다운로드 버튼(모바일: 갤러리 저장, 웹: url_launcher), 만료 카운트다운 배지, 만료 항목 필터링, storage_path/context_path/expires_at 노출 |
| `pubspec.yaml` | `path_provider`, `image_gallery_saver`, `url_launcher` 패키지 추가 |

### 미디어 보관함 UI 변경점

- 각 미디어 카드에 만료 시간 배지 (`D-1`, `12시간 후 만료` 등)
- 로드 시 이미 만료된 항목 자동 제외
- 삭제 확인 다이얼로그에서 "젬 환불" 문구 제거 (v1.3부터 삭제 시 환불 없음)
- 다운로드 아이콘 버튼 추가

---

## v1.4 — Firestore 직접 읽기 제거

### 배경

Flutter 앱이 Firestore를 직접 스트림 구독하던 세 경로를 모두 백엔드 API 호출로 교체.

### 변경 파일

#### `lib/providers/user_provider.dart`

- **제거:** `FirebaseFirestore.instance.collection('users').doc(uid).snapshots().listen(...)` 스트림 및 `StreamSubscription` 필드
- **대체:** 로그인 시 `fetchMe()` 단일 호출로 전체 유저 상태 로드
- **추가:** `updateBalance({int? coin, int? gem})` — 게임플레이 내 코인/젬 잔액 인라인 업데이트용

#### `lib/providers/home_provider.dart`

```dart
// 이전: StreamProvider + 빈 stub 반환
// v1.4: FutureProvider로 변경, 실제 API 호출

final featuredContentsProvider = FutureProvider<List<ContentSummary>>((ref) async {
  final data = await apiClient.getContentList(featured: true);
  return (data['items'] as List? ?? [])
      .map((e) => ContentSummary.fromJson(e as Map<String, dynamic>))
      .toList();
});

final trendingContentsProvider = FutureProvider<List<ContentSummary>>((ref) async {
  final data = await apiClient.getContentList(trending: true);
  ...
});
```

`StreamProvider` → `FutureProvider`: 두 타입 모두 `AsyncValue<T>`를 반환하므로 `home_screen.dart` 소비 코드 변경 없음.

#### `lib/screens/content_creation_hub.dart`

- **제거:** `StreamBuilder<QuerySnapshot>`, Firestore 쿼리 (`contents_public.where('author_uid', ...)`)
- **대체:** `_loadMyWorks()` — `apiClient.getMyContents()` 호출 후 `setState()`
- `initState()`에서 `_loadMyWorks()` 호출
- `RefreshIndicator` — pull-to-refresh 지원
- 삭제 성공 시 `setState(() => _myWorks.removeWhere(...))` 로컬 즉시 반영

#### `lib/screens/gameplay_screen.dart`

- **제거:** Firestore 스트림 (`gameSessions/{uid}_{contentId}`) 및 `StreamSubscription`
- **제거:** `GameScene? _firestoreScene`, `String _dbStatus`
- **대체:** `GameScene? _currentScene` — API 응답으로만 갱신
- `_currentScene`은 `startGame()` 응답의 `first_scene`으로 초기화
- 매 턴 후 `nextTurn()` 응답으로 갱신
- `_unlockedCharacters`도 API 응답의 `unlocked_characters`로 갱신

#### `lib/screens/home_screen.dart`

```dart
// startGame() 반환값 전체를 GameplayScreen 생성자로 전달
final res = await apiClient.startGame(contentId, 1, forceNew: forceNew);
Navigator.push(context, MaterialPageRoute(
  builder: (_) => GameplayScreen(
    contentId: contentId,
    sessionId: res['session_id'] as String,
    initialScene: res['first_scene'] as Map<String, dynamic>?,
    initialUnlockedCharacters: List<String>.from(res['unlocked_characters'] ?? []),
  ),
));
```

#### `lib/core/api_client.dart`

- `startGame()` 반환 타입: `String` (session_id) → `Map<String, dynamic>` (전체 응답)
- `updateContent()` 메서드 추가: `PATCH /content/{id}`

#### `pubspec.yaml`

- `cloud_firestore` 의존성 제거 (`firebase_auth`는 JWT 토큰 발급용으로 유지)

### v1.4 후 검증 포인트

```bash
grep -r 'cloud_firestore\|FirebaseFirestore' lib/
# 결과 0건이어야 함
```

---

## v1.4 (cont.) — ugc_creation_screen 임시저장

### 변경 파일

`lib/screens/ugc_creation_screen.dart`

- **PopScope 래핑:** 뒤로가기 시 `_saveDraftToApi()` 자동 호출
- **AppBar 임시저장 버튼:** `_draftContentId != null`일 때 저장 아이콘 버튼 노출
- `_saveDraftToApi()`: `apiClient.updateContent(_draftContentId!, _buildUpdatePayload())` 호출
- `_buildUpdatePayload()`: `{title, synopsis, context, characters, character_relationships, events}` 수집

---

## v1.5 — 캐릭터 UI 확장 + 티어 제한

### 변경 파일

| 파일 | 내용 |
|---|---|
| `lib/providers/user_provider.dart` | 티어 제한 getter 추가, `isProCreator` 감지 수정 |
| `lib/screens/ugc_creation_screen.dart` | 캐릭터 폼 전면 확장, 관계 필드 변경, 캐릭터/이벤트 수 티어 제한 |

### UserState 신규 getter

```dart
int get writingSlotLimit => isProCreator ? 10 : 3;
int get saveSlotLimit    => (subscriptionPlan == 'pro' || isProCreator) ? 10 : 3;
int get contextMaxLength => isProCreator ? 100000 : 9000;
int get maxCharacters    => isProCreator ? 10 : 3;
int get maxEvents        => isProCreator ? 100 : 9;
```

`isProCreator` 감지: `creator_grade`가 `Map`으로 내려올 때 `grade` 키 읽도록 수정.

### 캐릭터 입력 폼 (`_CharacterInput`) 추가 필드

**static 섹션:**
- `face` (얼굴), `bodyType` (체형), `skinTone` (피부톤), `atmosphere` (분위기)
- `hidden` (AI만 인지하는 비밀), `forbidden` (절대 금지 행동), `appearance` (전체 외형)

**behavioral 섹션:**
- `background` (배경), `goals` (목표), `plans` (계획), `tasks` (할일)
- `values` (가치관), `restrictions` (제한/금기), `desires` (욕망), `trauma` (트라우마)

### 캐릭터 페이로드 포맷 변경

```dart
// 이전: flat map
{ "name": "...", "personality": "...", "purpose": "..." }

// v1.5: static / behavioral / dynamic 3분할
{
  "static": {
    "name": "...", "gender": "male",
    "personality": "...", "hidden": "...", "forbidden": "...",
    "appearance": "...", "face": "...", "body_type": "...",
    "skin_tone": "...", "atmosphere": "...", "speech_style": "..."
  },
  "behavioral": {
    "background": "...", "goals": "...", "plans": "...", "tasks": "...",
    "values": "...", "restrictions": "...", "desires": "...", "trauma": "..."
  },
  "dynamic": {
    "region": "", "place": "", "outfit": "", "hair": "",
    "joy": 50, "anger": 0, "sadness": 0, "pleasure": 50,
    "stress": 0, "madness": 0, "lethargy": 0,
    "stamina": 100, "fatigue": 0, "injury": 0
  }
}
```

### 관계 필드 변경 (`_RelationshipInput`)

```dart
// 이전
favor: int       // 슬라이더 0-100

// v1.5
affection: int   // 호감도 0-100 (중립=50)
hostility: int   // 적대감 0-100
trust: int       // 신뢰도 0-100
fear: int        // 공포 0-100
```

### 기존 콘텐츠 로드 (`_loadExistingContent`)

`_parseExtractedCharacters()` 및 `_parseExtractedRelationships()` 모두 신규 API 응답 포맷 파싱.

---

## v1.6 — 디버그 모드 (gameplay_screen)

### 변경 파일

`lib/screens/gameplay_screen.dart`

### 디버그 버튼 위치

화면 우상단 — 종료 버튼(`🚩`) 왼쪽에 디버그 버튼(`🛠 디버그`) 추가:

```dart
Row(mainAxisSize: MainAxisSize.min, children: [
  Material(/* 디버그 버튼 — Icons.bug_report_outlined, cyan */),
  SizedBox(width: 8),
  Material(/* 종료 버튼 — Icons.flag_outlined, red */),
])
```

### 디버그 상태 관리

```dart
Map<String, dynamic> _debugState = {};

// initState: startGame() 응답의 debug 필드로 초기화
_debugState = Map<String, dynamic>.from(
    widget.initialScene?['debug'] as Map? ?? {});

// _sendAction(): 매 턴 응답으로 갱신
if (res['debug'] != null) {
  _debugState = Map<String, dynamic>.from(res['debug'] as Map);
}
```

### 디버그 시트 내용 (`_showDebugSheet()`)

**시간·장소 섹션:**
- 구조화 시간: `year / date / day_of_week / time_period`
- 현재 장소

**이벤트 단계 섹션:**

각 이벤트에 대해:
- 단계 번호 + 이름 (예: `2 전개`)
- 상태 아이콘: 🟡 진행중 / ✅ 완료 / 🔵 가능 / ⚪ 미시작
- 저장된 요약 수

**캐릭터 상태 섹션:**

각 캐릭터에 대해:
- 목적(purpose)
- 감정 수치: 희/노/애/락 (0-100)

### GameplayScreen 생성자 파라미터 추가 (v1.4 + v1.6)

```dart
GameplayScreen({
  required String contentId,
  required String sessionId,
  Map<String, dynamic>? initialScene,        // v1.4 추가 — startGame() first_scene
  List<String> initialUnlockedCharacters,    // v1.4 추가
})
```

---

## API 클라이언트 전체 메서드 목록 (`lib/core/api_client.dart`)

### 인증

| 메서드 | 엔드포인트 | 설명 |
|---|---|---|
| `registerUser(nickname)` | `POST /auth/register` | |
| `getMe()` | `GET /auth/me` | |
| `verifyPhone(phone)` | `POST /auth/phone-verify` | |
| `getDailyCoin()` | `POST /auth/daily-coin` | |
| `watchAdCoin()` | `POST /auth/ad-coin` | |
| `convertGemToCoin(amount)` | `POST /auth/gem-to-coin` | |
| `updateNickname(nickname)` | `PATCH /auth/nickname` | |
| `adultVerify()` | `POST /auth/adult-verify` | |
| `requestWithdraw()` | `POST /auth/withdraw` | |
| `cancelWithdraw()` | `DELETE /auth/withdraw` | |
| `registerFcmToken(token)` | `POST /auth/fcm-token` | |

### 콘텐츠

| 메서드 | 엔드포인트 | 설명 |
|---|---|---|
| `getContentList(...)` | `GET /content/list` | featured/trending/q/page 파라미터 |
| `getContentDetail(id)` | `GET /content/{id}` | |
| `createContent(data)` | `POST /content` | |
| `extractContentStructure(...)` | `POST /content/extract-structure` | |
| `evaluateContent(id)` | `POST /content/{id}/evaluate` | |
| `publishContent(id)` | `POST /content/{id}/publish` | |
| `submitRating(id, score)` | `POST /content/{id}/rate` | |
| `reportContent(id, reason)` | `POST /content/{id}/report` | |
| `getMyContents()` | `GET /content/me/list` | |
| `deleteContent(id)` | `DELETE /content/{id}` | |
| `updateContent(id, data)` | `PATCH /content/{id}` | v1.4 추가 |

### 게임

| 메서드 | 엔드포인트 | 설명 |
|---|---|---|
| `startGame(contentId, slot, {forceNew})` | `POST /game/start` | 전체 응답 반환 (v1.4~) |
| `nextTurn(sessionId, action, choiceType)` | `POST /game/next` | debug 포함 (v1.6~) |
| `getGameSessions()` | `GET /game/sessions` | |
| `deleteGameSession(contentId)` | `DELETE /game/sessions/{contentId}` | |
| `chatWithCharacter(...)` | `POST /game/chat` | |
| `generateSceneImage(...)` | `POST /game/generate/image` | |
| `generateSceneVideo(...)` | `POST /game/generate/video` | |
| `getChoiceHint(...)` | `POST /game/hint` | |
| `endGame(sessionId)` | `POST /game/end` | |

### 크레딧 / 상점

| 메서드 | 엔드포인트 | 설명 |
|---|---|---|
| `getImageStyles()` | `GET /credit/styles` | |
| `generateImage(...)` | `POST /credit/generate-image` | |
| `getProducts()` | `GET /credit/products` | |
| `verifyPurchase(...)` | `POST /credit/purchase` | |
| `getTransactions(page)` | `GET /credit/transactions` | |
| `getRevenue()` | `GET /credit/revenue` | |
| `requestCashout(...)` | `POST /credit/cashout` | |
| `cashPurchase(type, qty)` | `POST /credit/cash-purchase` | |

### 미디어

| 메서드 | 엔드포인트 | 설명 |
|---|---|---|
| `getMediaLibrary()` | `GET /media/library` | |
| `deleteMedia(id)` | `DELETE /media/{id}` | |

---

## 주요 의존성 현황 (`pubspec.yaml`)

```yaml
# v1.3에서 추가
path_provider: ^2.x
image_gallery_saver: ^2.x
url_launcher: ^6.x

# v1.4에서 제거
# cloud_firestore  ← 삭제됨

# 유지
firebase_auth: ^4.x     # JWT 토큰 발급용으로만 사용
firebase_core: ^2.x
```

---

## 화면별 Firestore 의존성 현황 (v1.4 이후)

| 화면/Provider | Firestore 사용 여부 |
|---|---|
| `user_provider.dart` | ❌ 제거 — `fetchMe()` API 사용 |
| `home_provider.dart` | ❌ 제거 — `FutureProvider` + API 사용 |
| `content_creation_hub.dart` | ❌ 제거 — `getMyContents()` API 사용 |
| `gameplay_screen.dart` | ❌ 제거 — 로컬 상태 + API 응답 사용 |
| `firebase_auth` | ✅ 유지 — Firebase JWT 발급용 |

---

## 주의사항

1. **`GameplayScreen` 진입은 반드시 `home_screen.dart`의 `startGame()` 응답 경유** — `initialScene`을 넘겨야 첫 씬이 올바르게 렌더링됨.
2. **`updateBalance()`** — 게임 턴 이후 코인 잔액은 `nextTurn()` 응답 `coin_balance`로 업데이트해야 함. `user_provider.dart`의 `updateBalance(coin: res['coin_balance'])` 호출 필요.
3. **임시저장** — `_draftContentId`가 `null`이면 (신규 콘텐츠 미저장 상태) PopScope에서 저장 시도 안 함.
4. **Firestore import 잔여 확인** — `grep -r 'cloud_firestore\|FirebaseFirestore' lib/` 결과 0건 유지.
