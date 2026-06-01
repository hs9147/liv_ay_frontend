# 멀티플레이어 백엔드 요청사항

> 작성일: 2026-06-01  
> 대상 브랜치: `claude/fullscreen-overlay-results-NZn5o`  
> 연관 작업: 멀티플레이어 모드 (Firestore Stream 기반)

---

## 개요

싱글플레이어와 동일한 `/game/start` · `/game/next` 엔드포인트를 확장하고,  
신규 `/game/join` · `/game/ready`를 추가하여 최대 10인 실시간 멀티 세션을 지원합니다.  
실시간 동기화는 **Firestore `gameSessions/{session_id}` 문서 구독**으로 처리합니다.

---

## 우선순위

| 순위 | 항목 |
|------|------|
| P0 | Firestore `gameSessions/{session_id}` 문서 구조 및 실시간 업데이트 |
| P0 | `POST /game/start` — `is_multi: true` 파라미터 및 로비 응답 |
| P0 | `POST /game/next` — `status: "waiting"` 응답 추가 |
| P1 | `POST /game/join` — 신규 엔드포인트 |
| P1 | `POST /game/ready` — 신규 엔드포인트 |
| P2 | 충돌 해결 정책(majority / host / first) 서버 로직 |

---

## 1. `POST /api/v1/game/start` 수정

### 요청

```json
{
  "content_id": "abc123",
  "slot": 1,
  "is_multi": true
}
```

| 필드 | 타입 | 설명 |
|------|------|------|
| `is_multi` | `boolean` | 생략 또는 `false`면 기존 싱글 동작 유지 |

### 응답 — `is_multi: false` (기존 유지)

```json
{
  "session_id": "uuid",
  "first_scene": { "...": "기존과 동일" }
}
```

### 응답 — `is_multi: true` (로비 상태)

```json
{
  "session_id": "uuid",
  "lobby_status": "lobby",
  "host_uid": "uid_of_host",
  "players": ["uid_of_host"],
  "max_players": 4,
  "conflict_resolution": "majority"
}
```

> `first_scene` 포함하지 않음. 로비 화면으로 이동.

### 에러

| 코드 | 조건 |
|------|------|
| 400 | 콘텐츠 `max_players == 1` — 멀티 불가 |
| 402 | 코인 부족 |
| 409 | 슬롯 가득 참 |

---

## 2. `POST /api/v1/game/join` 신규

참여자가 세션 ID를 입력해 로비에 합류합니다.

### 요청

```json
{
  "session_id": "uuid"
}
```

### 응답

```json
{
  "session_id": "uuid",
  "lobby_status": "lobby",
  "host_uid": "uid_of_host",
  "players": ["host_uid", "my_uid"],
  "max_players": 4,
  "content_id": "abc123",
  "content_title": "작품 제목",
  "conflict_resolution": "majority"
}
```

### 에러

| 코드 | 조건 |
|------|------|
| 400 | 싱글 세션 / 이미 시작된 세션 / 정원 초과 / 이미 참여 중 |
| 403 | 인증 실패 |
| 404 | 세션 없음 |

---

## 3. `POST /api/v1/game/ready` 신규

호스트가 게임을 시작합니다.

### 요청

```json
{
  "session_id": "uuid"
}
```

### 응답

```json
{
  "session_id": "uuid",
  "lobby_status": "playing",
  "players": ["host_uid", "player2_uid"],
  "first_scene": {
    "scene_id": "...",
    "session_id": "...",
    "situation": "...",
    "background_image_url": "...",
    "characters_on_scene": [],
    "dialogue": "...",
    "choices": [],
    "bgm_hint": {},
    "sfx_hints": [],
    "tts_configs": [],
    "coin_balance": 100,
    "turn_count": 1
  },
  "char_states": {}
}
```

> 호스트는 `first_scene`을 응답으로 받아 바로 게임 화면으로 이동합니다.  
> 참여자는 Firestore Stream에서 `lobby_status: "playing"` 전환을 감지해 자동 이동합니다.

### 에러

| 코드 | 조건 |
|------|------|
| 400 | players < 2 / 이미 시작된 세션 |
| 403 | 호스트가 아님 |

---

## 4. `POST /api/v1/game/next` 수정

기존 엔드포인트. 멀티 세션에서 **다른 플레이어 대기** 응답이 추가됩니다.

### 요청 (기존과 동일)

```json
{
  "session_id": "uuid",
  "choice_id": 1
}
```

### 응답 A — 즉시 진행 (기존과 동일)

```json
{
  "scene_id": "...",
  "situation": "...",
  "choices": [],
  "coin_spent": 1,
  "coin_balance": 99
}
```

### 응답 B — 대기 중 (멀티 전용 추가)

```json
{
  "status": "waiting",
  "message": "다른 플레이어의 제출을 기다리는 중입니다.",
  "coin_spent": 0,
  "coin_balance": 100
}
```

> 프론트는 `status == "waiting"`이면 대기 오버레이를 표시하고  
> Firestore `current_scene.status == "ready"` 감지 시 다음 씬으로 전환합니다.

### 에러

| 코드 | 조건 |
|------|------|
| 400 | 게임 미시작 (`lobby_status: "lobby"`) |
| 403 | 선착순 정책에서 다른 플레이어가 먼저 제출 |

---

## 5. Firestore `gameSessions/{session_id}` 문서

> **백엔드가 직접 쓰고 유지해야 하는 문서입니다.**  
> 프론트는 읽기(Stream 구독)만 합니다.

### 문서 구조

```jsonc
{
  // 로비 공통
  "players": ["uid1", "uid2"],            // 참여자 uid 목록
  "lobby_status": "lobby",               // "lobby" | "playing"

  // 게임 중
  "action_queue": ["uid1"],              // 이번 턴 제출 완료 uid 목록
  "current_scene": {
    "status": "processing",              // "processing" | "ready" | "error"

    // status == "ready" 일 때만 아래 필드 포함
    "scene_id": "scene_001",
    "session_id": "uuid",
    "situation": "...",
    "outcome_description": "...",        // nullable
    "background_image_url": "https://...",
    "characters_on_scene": [
      {
        "character_id": "char_001",
        "index": 0,
        "image_url": "https://...",
        "current_state": {
          "mood": "neutral",
          "outfit": "default",
          "position": "left",
          "position_index": 0
        }
      }
    ],
    "dialogue": "...",
    "choices": [
      {
        "id": 1,
        "text": "...",
        "choice_type": "conservative",
        "estimated_change": 5,
        "estimated_risk": 0.2,
        "is_custom": false
      }
    ],
    "bgm_hint": { "action": "play", "url": "https://...", "track_type": "calm" },
    "sfx_hints": ["door_open"],
    "tts_configs": [],
    "coin_balance": 99,
    "turn_count": 2,
    "should_show_rating": false
  }
}
```

### 키 이름 일치 요구사항

프론트 `GameScene.fromJson()`이 사용하는 키와 **정확히 일치**해야 합니다.

| Firestore 키 | 타입 | 비고 |
|--------------|------|------|
| `scene_id` | string | |
| `session_id` | string | |
| `situation` | string | |
| `outcome_description` | string \| null | |
| `background_image_url` | string | |
| `characters_on_scene` | array | 하위 구조 위 참고 |
| `characters_on_scene[].current_state.mood` | string | |
| `characters_on_scene[].current_state.position` | string | `"left"` \| `"right"` \| `"center"` 등 |
| `dialogue` | string | |
| `choices` | array | |
| `bgm_hint` | object \| null | |
| `sfx_hints` | array | string 또는 `{name: string}` 허용 |
| `coin_balance` | number | |
| `turn_count` | number | |
| `should_show_rating` | boolean | |

### 업데이트 타이밍

| 이벤트 | Firestore 변경 사항 |
|--------|-------------------|
| `POST /game/join` 성공 | `players` 배열에 uid 추가 |
| `POST /game/ready` 호출 | `lobby_status: "playing"` + `current_scene.status: "processing"` |
| 첫 씬 생성 완료 | `current_scene` 전체 필드 + `status: "ready"` |
| 플레이어 `/game/next` 제출 | `action_queue`에 해당 uid 추가 |
| 다음 씬 생성 시작 | `current_scene.status: "processing"`, `action_queue: []` 초기화 |
| 다음 씬 생성 완료 | `current_scene` 전체 필드 + `status: "ready"` |
| 씬 생성 실패 | `current_scene.status: "error"` |

---

## 6. 충돌 해결 정책

`conflict_resolution` 값에 따라 `/game/next` 서버 동작이 달라집니다.

### `"majority"` — 다수결

- 전원 제출 후 최다 득표 선택지로 다음 씬 생성
- 미제출 상태에서 `/game/next` 호출 시 `status: "waiting"` 응답
- 모두 제출하면 Firestore `action_queue`가 전체 uid로 채워짐
- 동률 시 처리 방식은 백엔드가 결정 (랜덤 또는 호스트 우선 등)

### `"host"` — 호스트 결정

- 호스트의 `/game/next` 제출 즉시 다음 씬 생성
- 나머지 플레이어 제출은 참고용으로 저장하거나 무시
- 비호스트 제출 시 `status: "waiting"` 응답

### `"first"` — 선착순

- 첫 번째 `/game/next` 제출로 즉시 다음 씬 생성
- 이후 제출은 **403** 반환
- 403 응답 시 프론트는 "다른 플레이어가 먼저 선택했습니다." 표시 후 Firestore 대기

---

## 7. 프론트 ↔ 백엔드 플로우 다이어그램

```
[호스트]
  POST /game/start (is_multi: true)
      └─ 응답: lobby_status: "lobby", session_id
      └─ Firestore 구독 시작: gameSessions/{session_id}
      └─ 로비 화면 표시 (세션 ID 공유)

[참여자]
  POST /game/join (session_id)
      └─ 응답: lobby_status: "lobby"
      └─ Firestore 구독 시작
      └─ 로비 화면 표시

[Firestore] players 배열 업데이트 → 프론트 로비 목록 갱신

[호스트] players >= 2 → "게임 시작" 버튼 활성화
  POST /game/ready
      └─ 응답: lobby_status: "playing", first_scene
      └─ 호스트: GameplayScreen(initialScene: first_scene)

[Firestore] lobby_status: "playing", current_scene.status: "processing"
[참여자] Firestore 감지 → GameplayScreen 자동 이동 (initialScene 대기)
[Firestore] current_scene.status: "ready" (씬 데이터 포함)
[참여자] Firestore 감지 → applySceneFromFirestore() → 씬 렌더링

--- 게임 진행 ---

[플레이어] 선택지 탭
  POST /game/next (choice_id)
      └─ 응답 A: 즉시 다음 씬 (first/host 정책)
      └─ 응답 B: { status: "waiting" } (majority 정책, 미완료)

[Firestore] action_queue에 uid 추가 → 프론트 제출 현황 표시
[Firestore] 모두 제출 → current_scene.status: "processing"
[Firestore] 씬 완료 → current_scene.status: "ready"
[프론트] isWaiting: true인 경우 → applySceneFromFirestore() 호출
```

---

## 8. 기타 고려사항

### Firestore 보안 규칙

```
// 예시 (실제 규칙은 백엔드 팀 판단)
match /gameSessions/{sessionId} {
  allow read: if request.auth != null
      && request.auth.uid in resource.data.players;
  allow write: if false; // 백엔드 서버만 쓰기
}
```

### 세션 만료

- 로비에서 일정 시간(예: 10분) 내 시작 없으면 세션 삭제
- Firestore 문서도 함께 삭제 또는 `lobby_status: "expired"` 처리

### 중도 이탈

- 플레이어 연결 종료 시 `players`에서 제거 여부 및 게임 계속 여부는 백엔드 정책에 따름
- 이탈로 players < 2가 되면 게임 종료 처리 고려

### `content_title` 필드

`/game/join` 응답에 `content_title` 포함 필요. 참여자 로비 화면에 콘텐츠 제목을 표시하는 데 사용됩니다.
