# 백엔드 요청사항

> 작성일: 2026-06-03  
> 대상 브랜치: `claude/multiplayer-v2-9-frontend-uVBzp`

---

## 1. 멀티플레이어 v2.9 — 신규 API (미구현 추정)

프론트엔드에 구현된 Room·Party·Chat 전체 흐름입니다.

### 1-1. Room 관리

| 메서드 | 엔드포인트 | 설명 |
|--------|-----------|------|
| `POST` | `/multi/room/create` | 방 생성 |
| `GET`  | `/multi/room/content/{contentId}` | 콘텐츠별 공개 방 목록 |
| `GET`  | `/multi/room/{instanceId}` | 방 상태 조회 |
| `POST` | `/multi/room/join/code/{roomCode}` | 초대 코드로 참가 |
| `POST` | `/multi/room/{instanceId}/join` | instance ID로 참가 |
| `POST` | `/multi/room/{instanceId}/start` | 게임 시작 |
| `GET`  | `/multi/room/{instanceId}/stream` | SSE 실시간 스트림 |

**방 생성 Request Body**
```json
{
  "content_id": "string",
  "game_mode": "sync | async",
  "turn_time_limit": 0,
  "timeout_change": "none | minor | moderate | drastic",
  "max_players": 10,
  "party_size_limit": 4,
  "allow_late_join": false,
  "allow_party_change": true,
  "character_selection": "player | random",
  "character_selection_public": true,
  "individual_activity_allowed": false,
  "temp_solo_allowed": false,
  "conflict_resolution": "host | vote | random"
}
```

**방 생성 Response**
```json
{ "instance_id": "string" }
```

### 1-2. Party 관리

| 메서드 | 엔드포인트 | 설명 |
|--------|-----------|------|
| `POST` | `/multi/{instanceId}/party/create` | 파티 생성 |
| `POST` | `/multi/{instanceId}/party/{partyId}/join` | 파티 참가 요청 |
| `POST` | `/multi/{instanceId}/party/{partyId}/leave` | 파티 탈퇴 |
| `POST` | `/multi/{instanceId}/party/{partyId}/solo` | 솔로 모드 토글 |
| `POST` | `/multi/{instanceId}/party/{partyId}/character` | 캐릭터 선택 |

**캐릭터 선택 Body**: `{ "character_id": "string" }`

**파티 생성 Response**: `{ "party_id": "string" }`

### 1-3. Vote (추방/참가 투표)

| 메서드 | 엔드포인트 | 설명 |
|--------|-----------|------|
| `POST` | `/multi/{instanceId}/party/{partyId}/vote/expel/{targetUid}` | 추방 투표 발의 |
| `POST` | `/multi/{instanceId}/party/{partyId}/vote/{voteId}` | 투표 응답 |

**투표 응답 Body**: `{ "response": "agree | reject | abstain" }`

### 1-4. Game Action

| 메서드 | 엔드포인트 | 설명 |
|--------|-----------|------|
| `POST` | `/multi/{instanceId}/party/{partyId}/next` | 행동 제출 |
| `POST` | `/multi/{instanceId}/party/{partyId}/timeout` | 타임아웃 처리 |

**행동 제출 Body** (null 필드 미전송)
```json
{ "choice_id": 1 }
// 또는
{ "custom_text": "string" }
```

**행동 제출 Response**
```json
{ "waiting": true }
```
- `waiting: true` → sync 모드에서 다른 파티 제출 대기 중 (프론트가 씬 표시를 보류)
- `waiting: false` → async 모드 또는 모든 파티 제출 완료 → SSE로 `processing → ready` 전이

### 1-5. Chat / DM

| 메서드 | 엔드포인트 | 설명 |
|--------|-----------|------|
| `POST` | `/multi/{instanceId}/party/{partyId}/chat` | 파티 채팅 전송 |
| `GET`  | `/multi/{instanceId}/party/{partyId}/chat?limit=50&before_id=` | 파티 채팅 조회 |
| `POST` | `/multi/{instanceId}/dm` | DM 전송 |
| `GET`  | `/multi/{instanceId}/dm/{targetUid}?limit=50` | DM 조회 |

**채팅 전송 Body**: `{ "content": "string" }`  
**DM 전송 Body**: `{ "target_uid": "string", "content": "string" }`  
**채팅 응답**: `{ "messages": [...] }`

---

## 2. SSE 스트림 — `GET /multi/room/{instanceId}/stream`

프론트엔드가 기대하는 형식과 동작입니다.

### 형식
```
data: { ...MultiInstance JSON... }
: keepalive
```
- `data: ` 프리픽스로 시작하는 줄 → JSON 파싱 → `MultiInstance.fromJson()`
- `: `로 시작하는 줄 → keepalive 주석, 무시
- 빈 줄 → 이벤트 구분자, 무시

### MultiInstance 전체 구조

```json
{
  "instance_id": "string",
  "room_code": "string",
  "content_id": "string",
  "host_uid": "string",
  "status": "waiting | active | paused | ended",
  "game_mode": "sync | async",
  "turn_time_limit": 60,
  "timeout_change": "none | minor | moderate | drastic",
  "max_players": 10,
  "party_size_limit": 4,
  "allow_late_join": false,
  "allow_party_change": true,
  "character_selection": "player | random",
  "character_selection_public": true,
  "individual_activity_allowed": false,
  "temp_solo_allowed": false,
  "room_players": {
    "{uid}": {
      "uid": "string",
      "nickname": "string",
      "party_id": "string | null",
      "joined_at": "ISO8601"
    }
  },
  "parties": {
    "{partyId}": {
      "party_id": "string",
      "status": "active",
      "turn_count": 0,
      "consecutive_no_response": 0,
      "current_scene": { ...GameScene... },
      "current_scene_status": "ready | processing | error | null",
      "timer_state": {
        "is_paused": false,
        "turn_started_at": "ISO8601 | null",
        "elapsed_before_pause": 0.0,
        "paused_at": "ISO8601 | null"
      },
      "members": {
        "{uid}": {
          "uid": "string",
          "character_id": "string | null",
          "status": "active | solo | left | expelled | ai_controlled",
          "action_submitted": false,
          "submitted_action": null
        }
      },
      "active_votes": {
        "{voteId}": {
          "vote_id": "string",
          "type": "expel | join",
          "target_uid": "string",
          "proposer_uid": "string",
          "proposed_at_turn": 0,
          "responses": {
            "{uid}": "agree | reject | abstain | pending"
          },
          "status": "pending | approved | rejected"
        }
      }
    }
  },
  "turn_queue": [
    {
      "actor_id": "string",
      "actor_type": "party | solo",
      "submitted_at": "ISO8601",
      "members_actions": [...]
    }
  ]
}
```

### GameScene 구조 (current_scene 내부)

프론트엔드가 읽는 주요 필드:
```json
{
  "scene_id": "string",
  "situation": "string",
  "choices": [
    { "id": 1, "text": "string" }
  ],
  "background_image_url": "string | null",
  "status": "ready | processing | error"
}
```

---

## 3. 기존 API 응답 필드 추가 요청

### 3-1. `GET /content/{id}` — `thumbnail_url` 최상위 필드

**✅ 확인 완료**: 이미 구현되어 있음.

프론트엔드는 `thumbnail_url` 최상위 필드에서 먼저 읽고, 없으면 `background.image_url`로 폴백합니다.

```dart
// ugc_creation_screen.dart
_coverImageUrl = data['thumbnail_url'] as String? ?? bg?['image_url'] as String?;
```

---

### 3-2. ~~`GET /game/sessions` — `author_uid` 필드~~ → `is_my_content`로 대체

> **상태 업데이트 (2026-06-03)**: 이 항목은 `docs/backend_game_start_isauthor.md`의 `is_my_content` 방식으로 대체되었습니다.
> 홈 화면 이어하기 카드는 `session['author_uid']`가 아닌 `session['is_my_content']`를 읽어 디버그 버튼 표시 여부를 판단합니다.

```dart
// home_screen.dart _buildResumeCard()
final isMyContent = session['is_my_content'] as bool? ?? false;
```

---

### 3-3. `GET /game/sessions` — 세션 응답 필드 확인

프론트엔드가 읽는 세션 필드 목록입니다. 모두 포함되어 있는지 확인 요청합니다.

```json
{
  "session_id": "string",
  "content_id": "string",
  "content_title": "string",
  "turn_count": 0,
  "is_my_content": true
}
```

---

## 4. `GET /image/styles` — 확인 요청

**엔드포인트**: `GET /api/v1/image/styles`

**기대 응답**:
```json
{
  "styles": [
    { "id": "anime", "label": "애니메이션" },
    { "id": "webtoon", "label": "웹툰" },
    { "id": "comics", "label": "코믹스" },
    { "id": "semi_realistic", "label": "반실사" },
    { "id": "realistic", "label": "실사" },
    { "id": "diorama", "label": "디오라마" },
    { "id": "pixel_art", "label": "픽셀아트" },
    { "id": "game_cg", "label": "게임CG" }
  ]
}
```

**현황**: 앱 시작 시 한 번만 호출해 전역 캐싱합니다. 실패 시 위 7개 항목을 fallback으로 사용합니다. `diorama`, `game_cg`은 신규 추가된 화풍이므로 서버 모델 매핑에도 추가 요청합니다.

---

## 5. 캐릭터 `race` 필드

**현황**: UGC 생성 화면에서 캐릭터 `static.race` 필드를 입력받아 payload에 포함합니다.

```json
{
  "static": {
    "race": "human",
    ...
  }
}
```

- 기본값: `"human"`
- 빈 값 전송 시 서버에서 `"human"`으로 처리 요청 (또는 생략 허용)

**요청**: `POST /content`, `PATCH /content/{id}`, draft 저장 모두 `static.race` 필드 수신 및 저장.

---

## 6. 싱글플레이 `/game/next` — `world_state.stage` 필드

**현황**: 게임플레이 디버그 시트에서 `debug.world_state.stage` 값을 표시합니다.

```dart
final stageRaw = (worldState['stage'] as num?)?.toDouble() ?? 0.0;
```

- `stage`는 float (예: `1.5` = EventStage.develop 진행 중)
- `EventStage` enum 매핑: 0=미발생, 1=도입, 2=전개, 3=위기, 4=절정, 5=결론, 6=종료

**요청**: `/game/next` 응답의 `debug.world_state`에 `stage` float 필드 포함.

---

## 7. 멀티플레이 파티 참가 투표 흐름 확인

프론트엔드 구현 기준으로 아래 흐름을 상정합니다. 서버 동작과 일치하는지 확인 요청합니다.

1. 플레이어 A가 파티 B에 참가 요청 → `POST /multi/{id}/party/{partyId}/join`
2. 서버가 파티 내 `active_votes`에 `type: "join"` 투표 생성 → SSE로 전파
3. 파티 기존 멤버들이 투표 응답 → `POST /multi/{id}/party/{partyId}/vote/{voteId}`
4. 과반수 `agree` 시 → `status: "approved"` → 플레이어 A가 파티 멤버로 편입 → SSE 전파
5. 과반수 `reject` 시 → `status: "rejected"` → 참가 거절 → SSE 전파

---

## 8. 기타 확인 사항

### 8-1. SSE 인증 방식

SSE 스트림은 `http.Client`로 직접 연결합니다 (Dio 미사용). 헤더 전달 방식:

```
Authorization: Bearer {Firebase ID Token}
Accept: text/event-stream
Cache-Control: no-cache
```

토큰 만료 시 연결 끊김 후 `getIdToken(true)` 재발급 → 재연결합니다.  
**요청**: 서버가 SSE 연결 시 401 응답 시 연결을 즉시 종료하도록 구현 확인.

### 8-2. 추방 투표 발의자 본인 응답

프론트엔드는 추방 투표 발의자(proposer)가 자신의 투표에 응답 UI를 표시합니다.  
**요청**: 발의자도 `agree` 로 자동 처리하는지, 아니면 별도 응답이 필요한지 확인.

### 8-3. `consecutive_no_response` 처리

`party.consecutive_no_response` 값이 특정 임계치(예: 3) 초과 시 서버에서 자동으로 AI 제어 모드로 전환하는지 확인.

### 8-4. 개별 행동 모드 (`individual_activity_allowed`)

`room.individual_activity_allowed == true`인 경우, 파티 내 각 멤버가 독립적으로 행동 제출 가능합니다. 이 때 `/next` 엔드포인트의 응답과 turn_queue 처리 방식이 sync 파티 모드와 다른지 확인 요청.

---

## 9. `GET /game/sessions` — 멀티플레이 세션 정보 추가 요청

**배경**: 홈 화면 "이어하기" 목록이 멀티플레이 세션도 함께 표시하고, 아래 3가지 동작을 지원해야 합니다.

1. 참가자 수(`max_players`)에 따라 싱글/멀티 플레이로 진입
2. "게임 종료"(파티 영구 탈퇴)한 멀티플레이는 이어하기 목록에서 제외
3. "잠시 나가기"(임시 퇴장)한 멀티플레이는 탭 시 해당 룸으로 복귀

**요청**: `/game/sessions` 응답의 각 세션 항목에 아래 필드 추가

```json
{
  "session_id": "string",
  "content_id": "string",
  "content_title": "string",
  "turn_count": 0,
  "is_my_content": true,
  "instance_id": "string | null",   // 멀티플레이 룸 ID. null/누락 시 싱글 세션으로 처리
  "status": "active | ended"        // 멀티플레이 룸 상태. "ended"면 목록에서 제외
}
```

- `instance_id`가 있으면 프론트는 `MultiLobbyScreen(contentId, instanceId)`로 이동해 `joinRoomById`로 룸에 재입장합니다 (룸이 `active` 상태면 자동으로 게임 화면까지 복귀).
- `status: "ended"`인 항목은 프론트에서 필터링해 숨깁니다. (현재는 `status`/`room_status` 둘 다 확인하도록 방어적으로 구현되어 있습니다.)

**프론트 구현 위치**: `lib/screens/home_screen.dart` `_buildResumeSection()`, `_buildResumeCard()`, `_resumeWithSession()`

---

## 10. 가입 시 생년월일·14세 확인·성인 인증(PASS/신용카드) 추가

### 10-1. `POST /auth/register` — `birth_date` 필드 추가

프론트엔드 가입 다이얼로그에서 생년월일을 입력받고, 만 14세 이상인지 클라이언트에서 1차 검증 후 전송합니다.

```json
{
  "nickname": "string",
  "device_id": "string",
  "device_locale": "ko",
  "birth_date": "YYYY-MM-DD"
}
```

**요청**:
- `birth_date` 필드 수신 및 사용자 프로필에 저장.
- 서버에서도 만 14세 미만일 경우 가입을 거부(2차 검증)하도록 처리 요청 (클라이언트 검증은 우회 가능하므로 서버 검증 필수).
- 만 14세 미만 거부 시 응답 형식 예시: `409 Conflict` + `{ "detail": "AGE_RESTRICTION" }` (프론트에서 별도 안내 문구 처리 가능)

### 10-2. 이용약관 동의

가입 다이얼로그에 이용약관·개인정보처리방침 동의 체크박스를 추가했습니다 (체크 안 하면 가입 진행 불가, 프론트 단에서만 검증).

**요청**: 약관 동의 이력을 서버에 기록할 필요가 있다면 `POST /auth/register`에 `terms_agreed: true`, `terms_agreed_at` 등의 필드 수신 여부 확인 요청. (현재는 프론트 전용 게이트로만 동작)

### 10-3. 성인 인증 — 휴대폰 PASS / 신용카드 인증

기존 `POST /auth/adult-verify` (단순 확인 다이얼로그 기반)를 실제 본인인증 연동으로 교체합니다. 프론트는 아래 2단계 흐름을 가정합니다.

**1단계 — 인증 시작**
```
POST /auth/adult-verify/start
Body: { "method": "pass" | "card" }
Response: { "verification_url": "https://..." }
```
- 프론트는 `verification_url`을 외부 브라우저로 오픈합니다 (`url_launcher`, `LaunchMode.externalApplication`).
- `pass`: 통신사 PASS 앱 본인인증 연동 URL (NICE/KCB 등 본인인증 제공사)
- `card`: 신용카드 1원 인증 등 카드 기반 성인 인증 연동 URL

**2단계 — 인증 완료 확인**
```
POST /auth/adult-verify
Body: { "method": "pass" | "card" }
Response: { ...adult_verified: true 등 }
```
- 사용자가 외부 인증을 완료한 뒤 앱으로 돌아와 "인증 완료 확인" 버튼을 누르면 호출됩니다.
- 서버는 1단계에서 발급한 인증 세션과 실제 인증 제공사의 콜백/웹훅 결과를 매칭해 `adult_verified` 상태를 갱신해야 합니다 (프론트는 콜백 결과를 직접 받지 못하므로, 서버가 제공사 콜백을 수신해 세션 상태를 업데이트하는 구조 필요).

**요청**:
- `POST /auth/adult-verify/start` 신규 엔드포인트 구현 (PASS/카드 인증 제공사 연동 및 `verification_url` 발급)
- `POST /auth/adult-verify`에 `method` 파라미터 수신 및 실제 인증 결과 검증 로직 추가
- 인증 제공사 콜백/웹훅 수신 엔드포인트 구현 (서버 사이드)

---

## 요약

| 구분 | 항목 | 우선순위 |
|------|------|---------|
| 신규 구현 | 멀티플레이어 Room/Party/Vote/Chat/SSE 전체 | 🔴 높음 |
| ~~응답 필드 추가~~ | ~~`/content/{id}` → `thumbnail_url` 최상위~~ | ✅ 완료 |
| ~~응답 필드 추가~~ | ~~`/game/sessions` → `author_uid`~~ | → `is_my_content`로 대체 (`backend_game_start_isauthor.md`) |
| 응답 필드 추가 | `/game/next` → `debug.world_state.stage` | 🟡 낮음 |
| 신규 필드 수신 | `/content` 캐릭터 `static.race` | 🟠 중간 |
| 엔드포인트 확인 | `GET /image/styles` 존재 여부 | 🟠 중간 |
| 동작 확인 | 파티 참가 투표 흐름 | 🔴 높음 |
| 동작 확인 | SSE 401 처리, 추방 발의자 응답, AI 제어 전환 | 🟠 중간 |
| 응답 필드 추가 | `/game/sessions` → `instance_id`, `status` (멀티플레이 이어하기) | 🔴 높음 |
| 신규 필드 수신 | `/auth/register` → `birth_date`, 서버 측 14세 미만 가입 거부 | 🔴 높음 |
| 신규 구현 | `/auth/adult-verify/start` (PASS/신용카드 인증 URL 발급) + 콜백 처리 | 🔴 높음 |
| ~~응답 필드 추가~~ | ~~`/game/next` → `game_clear`, `free_play`, `ending_story`~~ | ✅ 완료 |
| ~~멀티 자유 플레이~~ | ~~`layer2_state.free_play` Firestore 자동 전환~~ | ✅ 완료 |
| ~~자유 플레이 복귀~~ | ~~매턴 이벤트 재평가, primary event 감지 시 `free_play=false` 전환~~ | ✅ 완료 |
| ~~Supabase pgvector~~ | ~~씬 임베딩 인덱싱 + 자유 플레이 벡터 검색 (top_k=3)~~ | ✅ 완료 |
| ~~오디오 세션~~ | ~~다른 앱 재생 유지 (ambient 모드)~~ | ✅ 완료 (프론트엔드) |
| ~~TTS 지문 제외~~ | ~~`_compute_tts_configs`가 speech만 포함, action/situation 제외~~ | ✅ 이미 구현됨 확인 |
