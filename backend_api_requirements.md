# 백엔드 API 요청사항

> 기준일: 2026-06-02  
> 베이스 URL: `/api/v1`  
> 인증: 모든 엔드포인트에 Firebase ID Token → `Authorization: Bearer <token>` 헤더 필수

---

## 공통 규칙

| 항목 | 규정 |
|------|------|
| 에러 응답 형식 | `{ "detail": "오류 메시지" }` |
| 인증 실패 | `401 Unauthorized` |
| 권한 부족 | `403 Forbidden` |
| 리소스 없음 | `404 Not Found` |
| 잔액 부족 | `402 Payment Required` |
| 중복/충돌 | `409 Conflict` |
| 너무 많은 요청 | `429 Too Many Requests` |
| 입력 오류 | `400 Bad Request` |

---

## 1. Auth API

### `POST /auth/register` — 회원가입 (멱등)
기존 유저가 재로그인(Google/Apple) 시에도 동일하게 호출. **중복 호출 시 기존 계정 반환**.

**Request Body**
```json
{
  "nickname": "string",
  "device_id": "string",
  "device_locale": "ko"        // optional, 기기 언어코드
}
```

**Response `200`**
```json
{
  "uid": "string",
  "nickname": "string",
  "coin": 0,
  "gem": 0
}
```

---

### `GET /auth/me` — 내 정보 조회

**Response `200`**
```json
{
  "uid": "string",
  "nickname": "string",
  "coin": 100,
  "gem": 5,
  "subscription_plan": "free | pro",
  "subscription_expires_at": "2026-01-01T00:00:00Z",  // nullable
  "creator_grade": "player | creator | pro_creator",
  "next_gem_grant": "2026-01-01T00:00:00Z",            // nullable
  "is_reward_eligible": true,
  "is_adult_verified": false,
  "is_phone_verified": false,
  "nsfw_enabled": false,
  "ad_watch_count": 0,
  "ad_no_expiry": null,                                 // nullable datetime
  "withdraw_requested_at": null,                        // nullable datetime
  "nickname_changed_at": null,                          // nullable datetime
  "first_content_posted": false,
  "ui_language": "ko",
  "game_language": "ko"
}
```

---

### `POST /auth/phone-verify` — 전화번호 인증 ⚠️ 변경됨

> **중요**: 요청 바디에 전화번호 **없음**. Firebase 토큰에서 `phone_number` claim 추출.  
> 최초 인증 시 보석 **5개** 지급.

**Request Body**: 없음 (빈 POST)

**Response `200`** — 최초 인증
```json
{
  "reward_granted": true,
  "gem_balance": 5
}
```

**Response `200`** — 이미 인증됨
```json
{
  "reward_granted": false,
  "gem_balance": 10
}
```

**Response `400`** — Firebase 토큰에 phone claim 없음
```json
{ "detail": "전화번호 정보가 없습니다." }
```

**Response `409`** — 이미 다른 계정에 연결된 번호
```json
{ "detail": "이미 사용 중인 전화번호입니다." }
```

---

### `POST /auth/daily-coin` — 일일 출석 코인 수령

**Response `200`**
```json
{
  "message": "50 코인을 받았습니다!",
  "coin_balance": 150
}
```

**Response `429`** — 오늘 이미 수령
```json
{ "detail": "이미 오늘 출석 보상을 수령하셨습니다." }
```

---

### `POST /auth/ad-watch` — 광고 시청 보상

**Response `200`**
```json
{
  "coin_balance": 200,
  "ad_watch_count": 1
}
```

---

### `POST /auth/gem-to-coin?gem_amount={n}` — 보석→코인 전환

**Query Param**: `gem_amount` (int)

**Response `200`**
```json
{
  "coin_balance": 300,
  "gem_balance": 4
}
```

---

### `PATCH /auth/nickname` — 닉네임 변경

**Request Body**
```json
{ "nickname": "새닉네임" }
```

**Response `200`**
```json
{ "nickname": "새닉네임" }
```

**Response `429`** — 닉네임 변경 쿨다운
```json
{ "detail": "닉네임은 30일에 한 번 변경 가능합니다." }
```

---

### `POST /auth/adult-verify` — 성인 인증

**Response `200`**
```json
{ "is_adult_verified": true }
```

---

### `POST /auth/nsfw-filter` — 성인물 필터 설정

**Request Body**
```json
{ "enabled": true }
```

**Response `200`**: `{}`

---

### `PATCH /auth/language` — 언어 설정 저장

**Request Body** (두 필드 모두 optional, 하나 이상 필수)
```json
{
  "ui_language": "ko",       // optional: ko | en | ja | zh
  "game_language": "ko"      // optional: ko | en | ja | zh
}
```

**Response `200`**: `{}`

---

### `POST /auth/withdraw` — 탈퇴 신청

**Response `200`**
```json
{ "withdraw_requested_at": "2026-06-02T12:00:00Z" }
```

---

### `DELETE /auth/withdraw` — 탈퇴 취소

**Response `200`**: `{}`

---

### `POST /auth/fcm-token` — FCM 푸시 토큰 등록

**Request Body**
```json
{ "token": "fcm_token_string" }
```

**Response `200`**: `{}`

---

### `GET /auth/creator-status` — 크리에이터 승급 조건 현황

**Response `200`**
```json
{
  "grade": "player | creator | pro_creator",
  "conditions": {
    "attendance_days": { "current": 3, "required": 7, "met": false },
    "eval_score_90":   { "current": 0, "required": 1, "met": false },
    "unique_users_10": { "current": 2, "required": 10, "met": false },
    "play_count_100":  { "current": 30, "required": 100, "met": false },
    "unique_users_30": { "current": 2, "required": 30, "met": false },
    "rating_15_3_5":   { "current": 0, "required": 15, "met": false }
  }
}
```

> `conditions` 키는 현재 등급에 따라 달라질 수 있음.

---

### `POST /auth/claim-monthly-gem` — 월간 보석 수령

**Response `200`**
```json
{
  "gem_balance": 10,
  "next_gem_grant": "2026-07-01T00:00:00Z"
}
```

---

### `GET /auth/usage` — AI 기능 일일 사용량

**Response `200`**
```json
{
  "extract_used": 1,
  "extract_limit": 3,
  "image_used": 2,
  "image_limit": 5,
  "hint_used": 0,
  "hint_limit": 10
}
```

---

## 2. Content API

### `GET /content/search/trending` — 인기 검색어 ⚠️ 변경됨

> `size` 파라미터 추가. 기본값 100. 최대 100까지 지원.

**Query Params**
| 파라미터 | 타입 | 기본값 | 설명 |
|---------|------|--------|------|
| `size` | int | 100 | 반환할 최대 개수 |

**Response `200`**
```json
{
  "queries": ["검색어1", "검색어2", "...최대 100개"]
}
```

---

### `GET /content/authors/trending` — 인기 작가 ⚠️ 변경됨

> `size` 파라미터 추가. 기본값 100. 최대 100까지 지원.

**Query Params**
| 파라미터 | 타입 | 기본값 | 설명 |
|---------|------|--------|------|
| `size` | int | 100 | 반환할 최대 개수 |

**Response `200`**
```json
{
  "authors": [
    {
      "uid": "string",
      "nickname": "string",
      "avatar_url": "https://...",     // nullable
      "total_play_count": 1234
    }
  ]
}
```

---

### `GET /content/list` — 콘텐츠 목록 / 검색

**Query Params**
| 파라미터 | 타입 | 기본값 | 설명 |
|---------|------|--------|------|
| `page` | int | 1 | 페이지 번호 |
| `size` | int | 20 | 페이지 크기 |
| `featured` | bool | false | 기대작 필터 (evalScore ≥ 90) |
| `trending` | bool | false | 인기작 필터 |
| `adult` | bool | false | 성인 콘텐츠 포함 |
| `q` | string | - | 제목/키워드 검색어 |

**Response `200`**
```json
{
  "items": [
    {
      "content_id": "string",
      "author_uid": "string",
      "title": "string",
      "synopsis": "string",
      "eval_score": 92,
      "is_adult": false,
      "is_featured": true,
      "play_count": 500,
      "thumbnail_url": "https://..."   // nullable
    }
  ],
  "total": 100,
  "page": 1,
  "size": 20
}
```

---

### `GET /content/{id}` — 콘텐츠 상세 (공개)

**Response `200`**: ContentSummary + 상세 필드 (scenes, characters 등)

---

### `GET /content/me/{id}` — 내 콘텐츠 상세 (편집용)

**Response `200`**: 편집 가능한 전체 데이터

---

### `POST /content/draft` — 초안 저장

**Request Body**: 콘텐츠 전체 JSON

**Response `200`**
```json
{ "content_id": "string", "status": "draft" }
```

---

### `POST /content` — 콘텐츠 게시 등록

**Request Body**: 콘텐츠 전체 JSON

**Response `200`**
```json
{ "content_id": "string", "status": "published" }
```

---

### `PATCH /content/{id}` — 콘텐츠 수정

**Request Body**: 수정할 필드 partial update

**Response `200`**: 수정된 콘텐츠 객체

---

### `POST /content/extract-structure` — 구조 추출 (보석 1개 소모)

**Request Body**: `{ "prompt": "string", ... }`

**Response `200`**: 추출된 구조 JSON

**Response `400`**: 보석 부족
**Response `429`**: 일일 횟수 초과

---

### `POST /content/extract-structure-stream` — 구조 추출 SSE 스트리밍

> SSE(`text/event-stream`) 응답. 보석 1개 소모.

**이벤트 형식**
```
data: {"type": "progress", "message": "분석 중..."}
data: {"type": "result", "data": {...}}
data: {"type": "error", "message": "오류 메시지"}
```

---

### `POST /content/{id}/evaluate` — AI 평가 요청

**Response `200`**
```json
{ "eval_score": 87, "feedback": "string" }
```

---

### `POST /content/{id}/publish` — 게시 활성화

**Response `200`**
```json
{ "status": "published" }
```

---

### `POST /content/{id}/unpublish` — 게시 비활성화

**Response `200`**
```json
{ "status": "unpublished" }
```

---

### `POST /content/{id}/register` — 공식 등록 신청

**Response `200`**
```json
{ "status": "registered" }
```

---

### `POST /content/rate` — 별점 평가

**Request Body**
```json
{ "content_id": "string", "score": 4 }
```

**Response `200`**: `{}`

---

### `POST /content/{id}/report` — 신고

**Request Body**
```json
{
  "reason": "string",
  "description": "string"
}
```

**Response `200`**: `{}`

---

### `GET /content/me/list` — 내 콘텐츠 목록

**Response `200`**
```json
{
  "items": [
    {
      "content_id": "string",
      "title": "string",
      "thumbnail_url": "string",    // nullable
      "status": "draft | published | registered",
      "is_published": true,
      "is_registered": false
    }
  ]
}
```

---

### `DELETE /content/{id}` — 콘텐츠 삭제

**Response `200`**: `{}`

---

### `POST /content/{id}/duplicate` — 콘텐츠 복제

**Response `200`**
```json
{ "content_id": "new_id", "title": "제목 (복사본)" }
```

---

### `POST /content/generate/cover` — 커버 이미지 생성

**Request Body**
```json
{
  "content_id": "string",
  "character_ids": ["id1", "id2"],
  "style": "anime"
}
```

**Response `200`**
```json
{ "image_url": "https://..." }
```

---

## 3. Game API

### `POST /game/start` — 게임 시작 (새 세션 생성)

**Request Body**
```json
{
  "content_id": "string",
  "slot": 1,
  "is_multi": false   // optional
}
```

**Response `200`**
```json
{
  "session_id": "string",
  "first_scene": { ... },               // 첫 씬 데이터
  "unlocked_characters": ["id1"],
  "lobby_status": "playing | lobby"     // 멀티일 때 사용
}
```

**Response `402`**: 코인 부족  
**Response `409`**: 슬롯 가득 참

---

### `POST /game/join` — 멀티 세션 참여

**Request Body**
```json
{ "session_id": "string" }
```

**Response `200`**: MultiSessionInfo 객체

---

### `POST /game/ready` — 멀티 준비 완료

**Request Body**
```json
{ "session_id": "string" }
```

**Response `200`**: `{}`

---

### `POST /game/next` — 다음 턴 진행

**Request Body**
```json
{
  "session_id": "string",
  "choice_id": 1,          // optional
  "custom_text": "string"  // optional
}
```

**Response `200`**: 다음 씬 데이터

---

### `GET /game/sessions` — 내 진행 중인 세션 목록

**Response `200`**
```json
{
  "sessions": [
    {
      "session_id": "string",
      "content_id": "string",
      "content_title": "string",
      "slot": 1,
      "turn_count": 12,
      "total_turns": 12
    }
  ]
}
```

---

### `DELETE /game/sessions/{sessionId}` — 세션 삭제

**Response `200`**: `{}`

---

### `POST /game/generate/image` — 씬 이미지 생성

**Request Body**
```json
{
  "session_id": "string",
  "scene_id": "string",
  "style": "anime"
}
```

**Response `200`**
```json
{ "image_url": "https://..." }
```

---

### `POST /game/generate/video` — 씬 비디오 생성

**Request Body**
```json
{
  "session_id": "string",
  "scene_id": "string",
  "style": "anime"
}
```

**Response `200`**
```json
{ "video_url": "https://..." }
```

---

### `POST /game/hint` — 선택지 힌트

**Request Body**
```json
{
  "session_id": "string",
  "choice_id": 1
}
```

**Response `200`**
```json
{ "hint": "string" }
```

---

### `POST /game/end` — 게임 종료

**Request Body**
```json
{ "session_id": "string" }
```

**Response `200`**
```json
{ "summary": "string", "ending_type": "string" }
```

---

## 4. Image API

### `GET /image/styles` — 이미지 스타일 목록

**Response `200`**
```json
{
  "styles": [
    { "id": "anime", "label": "애니메이션", "preview_url": "https://..." }
  ]
}
```

---

### `POST /image/generate/character` — 캐릭터 이미지 생성

**Request Body**: 캐릭터 생성 파라미터 JSON

**Response `200`**
```json
{ "image_url": "https://..." }
```

---

## 5. Credit API

### `GET /credit/products` — 결제 상품 목록

**Response `200`**
```json
{
  "products": [
    {
      "product_id": "string",
      "name": "코인 100개",
      "price_krw": 1100,
      "store_product_id": "com.app.coin_100"
    }
  ]
}
```

---

### `POST /credit/purchase` — 인앱 결제 영수증 검증

**Request Body**
```json
{
  "product_id": "string",
  "store": "apple | google",
  "store_receipt": "string"
}
```

**Response `200`**
```json
{ "coin_balance": 200, "gem_balance": 5 }
```

---

### `GET /credit/transactions` — 거래 내역

**Query Params**: `page` (int), `size` (int, 기본 20)

**Response `200`**
```json
{
  "items": [
    {
      "id": "string",
      "type": "coin_purchase | gem_reward | ...",
      "amount": 100,
      "created_at": "2026-01-01T00:00:00Z"
    }
  ],
  "total": 50
}
```

---

### `GET /credit/revenue` — 크리에이터 수익 현황

**Response `200`**
```json
{
  "total_revenue": 5000,
  "pending_cashout": 1000,
  "paid_cashout": 4000
}
```

---

### `POST /credit/cashout` — 정산 신청

**Request Body**: 정산 요청 정보 JSON (계좌 정보 등)

**Response `200`**
```json
{ "cashout_id": "string", "status": "pending" }
```

---

### `POST /credit/cash-purchase` — 코인/보석 직접 구매

**Request Body**
```json
{
  "purchase_type": "coin | gem",
  "quantity": 100
}
```

**Response `200`**
```json
{ "coin_balance": 300, "gem_balance": 10 }
```

---

## 6. Media API

### `GET /media/library` — 미디어 라이브러리

**Query Params**: `type` (string, optional) — 필터 타입 (image, audio 등)

**Response `200`**
```json
{
  "items": [
    {
      "id": "string",
      "type": "image | audio",
      "url": "https://...",
      "name": "string",
      "created_at": "2026-01-01T00:00:00Z"
    }
  ]
}
```

---

### `DELETE /media/{id}` — 미디어 삭제

**Response `200`**: `{}`

---

### `POST /media/{mediaId}/apply` — 미디어 적용

**Response `200`**: `{}`

---

## 7. Audio API

### `GET /audio/catalog` — 오디오 카탈로그

**Query Params**: `category` (string, optional)

**Response `200`**
```json
{
  "items": [
    {
      "item_id": "string",
      "name": "string",
      "category": "bgm | sfx",
      "url": "https://...",
      "preview_url": "https://..."    // nullable
    }
  ]
}
```

---

## 8. Shop API

### `GET /shop/items` — 샵 아이템 목록

**Query Params**: `category` (string, optional)

**Response `200`**
```json
{
  "items": [
    {
      "item_id": "string",
      "name": "string",
      "description": "string",
      "price_coin": 100,
      "price_gem": 0,
      "category": "string",
      "thumbnail_url": "https://..."
    }
  ]
}
```

---

### `GET /shop/items/{itemId}` — 샵 아이템 상세

**Response `200`**: 단일 아이템 객체

---

### `POST /shop/purchase` — 아이템 구매

**Request Body**
```json
{ "item_id": "string" }
```

**Response `200`**
```json
{ "coin_balance": 50, "gem_balance": 3 }
```

---

## 9. Multi-play API

> 모든 멀티플레이 경로는 `/multi` 접두사 사용

### `POST /multi/room/create` — 룸 생성

**Request Body**: 룸 설정 JSON (content_id, max_players 등)

**Response `200`**
```json
{
  "instance_id": "string",
  "room_code": "ABCD12",
  "status": "waiting"
}
```

---

### `GET /multi/room/content/{contentId}` — 공개 룸 목록

**Response `200`**
```json
{
  "rooms": [
    {
      "instance_id": "string",
      "room_code": "string",
      "player_count": 3,
      "max_players": 10,
      "status": "waiting"
    }
  ]
}
```

---

### `GET /multi/room/{instanceId}` — 룸 상세

**Response `200`**: 룸 전체 상태 (참여자 목록 포함)

---

### `POST /multi/room/join/code/{roomCode}` — 코드로 룸 참여

**Response `200`**: 룸 상태 객체

---

### `POST /multi/room/{instanceId}/join` — ID로 룸 참여

**Response `200`**: 룸 상태 객체

---

### `POST /multi/room/{instanceId}/start` — 멀티 게임 시작

**Response `200`**: 게임 시작 데이터

---

### `POST /multi/{instanceId}/party/create` — 파티 생성

**Response `200`**
```json
{ "party_id": "string" }
```

---

### `POST /multi/{instanceId}/party/{partyId}/join` — 파티 참여 요청

**Response `200`**: `{}`

---

### `POST /multi/{instanceId}/party/{partyId}/leave` — 파티 나가기

**Response `200`**: `{}`

---

### `POST /multi/{instanceId}/party/{partyId}/solo` — 솔로 모드 전환

**Response `200`**: `{}`

---

### `POST /multi/{instanceId}/party/{partyId}/character` — 캐릭터 선택

**Request Body**
```json
{ "character_id": "string" }
```

**Response `200`**: `{}`

---

### `POST /multi/{instanceId}/party/{partyId}/vote/expel/{targetUid}` — 추방 투표 제안

**Response `200`**
```json
{ "vote_id": "string" }
```

---

### `POST /multi/{instanceId}/party/{partyId}/vote/{voteId}` — 투표 응답

**Request Body**
```json
{ "response": "approve | reject" }
```

**Response `200`**: `{}`

---

### `POST /multi/{instanceId}/party/{partyId}/next` — 멀티 액션 제출

**Request Body**
```json
{
  "choice_id": 1,          // optional
  "custom_text": "string"  // optional
}
```

**Response `200`**: 씬 결과 데이터

---

### `POST /multi/{instanceId}/party/{partyId}/timeout` — 타임아웃 처리

**Response `200`**: `{}`

---

### `POST /multi/{instanceId}/party/{partyId}/chat` — 파티 채팅 전송

**Request Body**
```json
{ "content": "채팅 메시지" }
```

**Response `200`**: `{}`

---

### `GET /multi/{instanceId}/party/{partyId}/chat` — 파티 채팅 조회

**Query Params**
| 파라미터 | 타입 | 기본값 |
|---------|------|--------|
| `limit` | int | 50 |
| `before_id` | string | - (optional, 커서 페이징) |

**Response `200`**
```json
{
  "messages": [
    {
      "id": "string",
      "uid": "string",
      "nickname": "string",
      "content": "string",
      "created_at": "2026-01-01T00:00:00Z"
    }
  ]
}
```

---

### `POST /multi/{instanceId}/dm` — DM 전송

**Request Body**
```json
{
  "target_uid": "string",
  "content": "string"
}
```

**Response `200`**: `{}`

---

### `GET /multi/{instanceId}/dm/{targetUid}` — DM 조회

**Query Params**: `limit` (int, 기본 50)

**Response `200`**
```json
{
  "messages": [
    {
      "id": "string",
      "from_uid": "string",
      "content": "string",
      "created_at": "2026-01-01T00:00:00Z"
    }
  ]
}
```

---

## 변경 이력 (최근)

| 날짜 | 엔드포인트 | 변경 내용 |
|------|-----------|---------|
| 2026-06-02 | `POST /auth/phone-verify` | 요청 바디에서 `phone_number` 제거. Firebase 토큰 claim에서 추출. 보상을 코인에서 **보석 5개**로 변경. 응답에 `reward_granted`, `gem_balance` 추가. |
| 2026-06-02 | `GET /content/search/trending` | `size` 쿼리 파라미터 추가 (기본값 100, 최대 100). |
| 2026-06-02 | `GET /content/authors/trending` | `size` 쿼리 파라미터 추가 (기본값 100, 최대 100). |
| 2026-06-02 | `POST /auth/register` | Google/Apple 재로그인 시 멱등 호출로 사용. 중복 등록 시 기존 계정 반환 필요 (에러 아님). |
