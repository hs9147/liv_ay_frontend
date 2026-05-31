# 백엔드 반영 필요 항목

> 프론트엔드 작업 브랜치: `claude/frontend-media-generation-1WeHC`
> 최종 수정: 2026-05-31

---

## 1. `GET /auth/me` — 응답 필드 추가

현재 응답에 아래 두 필드가 없습니다. 프론트엔드에서 파싱 중이므로 누락 시 기본값(`false`)으로 처리됩니다.

| 필드명 | 타입 | 설명 |
|--------|------|------|
| `is_phone_verified` | `bool` | 전화번호 인증 완료 여부 |
| `nsfw_enabled` | `bool` | 성인 콘텐츠 표시 여부 (기본 `false`) |

**예시 응답:**
```json
{
  "nickname": "...",
  "coin": 100,
  "gem": 5,
  "is_adult_verified": true,
  "is_phone_verified": true,
  "nsfw_enabled": false,
  ...
}
```

---

## 2. `POST /auth/nsfw-filter` — 신규

성인 인증 완료 유저가 NSFW 콘텐츠 표시 여부를 토글합니다.

**Request:**
```json
{ "enabled": true }
```

**Response:**
```json
{ "message": "설정이 변경되었습니다.", "nsfw_enabled": true }
```

**조건:** `is_adult_verified = true`인 유저만 허용. 미인증 시 `403`.

---

## 3. `POST /auth/phone-verify` — 기존, `is_phone_verified` 플래그 갱신 확인

이미 구현되어 있으나, 호출 시 해당 유저의 `is_phone_verified`가 `true`로 업데이트되는지 확인이 필요합니다.

- 프론트에서 호출 시점: 전화번호 Firebase Auth 로그인/연동 성공 직후
- Request: `{ "phone_number": "+821012345678" }`

---

## 4. `GET /image/styles` — 엔드포인트 경로 확인

프론트에서 `/content/image-styles` → `/image/styles` 로 수정했습니다.
백엔드에서 `/image/styles` 경로가 올바르게 라우팅되는지 확인해 주세요.

**Response 형식:**
```json
{
  "styles": [
    { "id": "anime", "label": "애니" },
    { "id": "webtoon", "label": "웹툰" },
    { "id": "semi_realistic", "label": "세미리얼" },
    { "id": "realistic", "label": "리얼" }
  ]
}
```

---

## 5. `POST /game/generate/image` — Request 구조 확인

씬 이미지 생성(`/game/generate/video`와 동일 패턴).

**Request:**
```json
{
  "session_id": "session_abc123",
  "scene_id": "scene_xyz456",
  "style": "anime"
}
```

> `character_ids` 불필요 — 백엔드가 session에서 등장 캐릭터를 자동 조회합니다.

---

## 7. `POST /content/generate/cover` — 엔드포인트 경로 변경

라우트: `/content/{id}/cover/generate` → **`/content/generate/cover`**  
`content_id`는 path parameter 아닌 request body로 전달.

**Request:**
```json
{
  "content_id": "content_abc123",
  "character_ids": ["char_id_1"],
  "style": "anime"
}
```

> `prompt_override` 제거됨.

**Response:** 기존과 동일 + `gem_balance` 포함 권장.

---

## 8. `POST /game/generate/video` — 신규 (핵심)

씬 영상 생성 엔드포인트. 비용 10보석.

**Request:**
```json
{
  "session_id": "session_abc123",
  "scene_id": "scene_xyz456",
  "style": "anime"
}
```

> `character_ids` 불필요 — 백엔드가 session에서 등장 캐릭터를 자동 조회합니다.

**Response (성공):**
```json
{
  "video_url": "https://cdn.example.com/video/xxx.mp4",
  "thumbnail_url": "https://cdn.example.com/thumb/xxx.jpg",
  "gem_balance": 45
}
```

**Response (실패 / 비보석 부족):** `402 Payment Required`
```json
{ "detail": "보석이 부족합니다." }
```

**동작 사양:**
- 생성 시간 최대 5분 — 프론트는 타임아웃 120초로 설정됨 (필요 시 조정)
- 실패 시 차감된 10보석 자동 환불
- `thumbnail_url`은 영상 생성 전 즉시 사용 가능한 이미지 URL (배경으로 사용)
- `video_url`은 직접 재생 가능한 MP4 URL (앱 내 플레이어 없이 외부 브라우저로 오픈)

---

## 9. `GET /media/library` — `type` 쿼리 파라미터 추가

미디어 라이브러리 목록 조회 시 타입 필터 지원.

**Query params:**
```
GET /media/library?type=image
GET /media/library?type=video
GET /media/library?type=character
GET /media/library?type=cover
GET /media/library          ← type 미전달 시 전체
```

**허용 type 값:** `image` | `video` | `character` | `cover`

---

## 10. `POST /media/{media_id}/apply` — 신규

캐릭터/표지 미디어를 적용합니다.

**Response:**
```json
{ "message": "적용되었습니다." }
```

---

## 11. `POST /content/extract` (무료 추출) — `content_id` 선택 수신

프론트가 `content_id`를 함께 전송합니다. 있으면 해당 콘텐츠를 업데이트, 없으면 신규 생성.

**Request:**
```json
{
  "title": "...",
  "synopsis": "...",
  "context": "...",
  "max_characters": 3,
  "max_events": 10,
  "content_id": "content_abc123"
}
```

> `content_id` 미전달 시 기존처럼 신규 생성.

**Response:** 기존과 동일. 응답에 `content_id` 포함 권장 (프론트가 characterId 반영에 활용).

---

## 12. `POST /content/extract/stream` (상세 추출) — `content_id` 선택 수신

동일 패턴. `content_id` 있으면 해당 콘텐츠 업데이트, 없으면 신규 생성.

**Request:**
```json
{
  "title": "...",
  "synopsis": "...",
  "context": "...",
  "max_characters": 3,
  "max_events": 10,
  "content_id": "content_abc123"
}
```

**result 이벤트 응답:** 기존과 동일. `content_id` 포함 필수 (프론트가 `_contentId` 갱신에 사용).

---

## 우선순위 정리

| 우선순위 | 항목 | 사유 |
|----------|------|------|
| 🔴 긴급 | `is_phone_verified` 응답 필드 | 상점 결제 차단 로직에 직접 연동 |
| 🔴 긴급 | `POST /game/generate/video` | 신규 기능 핵심 |
| 🟠 높음 | `POST /auth/nsfw-filter` | 성인 인증 후 설정 기능 |
| 🟠 높음 | `nsfw_enabled` 응답 필드 | NSFW 토글 상태 동기화 |
| 🟠 높음 | `content_id` 수신 — 무료·상세 추출 | 기존 콘텐츠 유지 및 characterId 반영 |
| 🟡 중간 | `/image/styles` 경로 확인 | 스타일 선택 기능 |
| 🟡 중간 | `/content/generate/cover` 경로 확인 | 커버 생성 기능 |
| 🟢 낮음 | `GET /media/library?type=` | 미디어 라이브러리 탭 필터 |
| 🟢 낮음 | `POST /media/{id}/apply` | 미디어 적용 버튼 |
