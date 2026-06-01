# 백엔드 반영 필요 항목

> 프론트엔드 작업 브랜치: `claude/frontend-media-generation-1WeHC`
> 최종 수정: 2026-06-01

---

## 1. `POST /content/extract-structure` (무료 추출) — `content_id` 필수 수신

프론트는 추출 전 `saveContentDraft`로 content_id를 먼저 생성한 뒤 항상 포함하여 요청합니다.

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

**동작:** 해당 content_id의 콘텐츠를 추출 결과로 업데이트.

**Response:** 기존과 동일. `content_id` 포함 권장 (프론트가 `characterId` 반영에 사용).

---

## 2. `POST /content/extract-structure-stream` (상세 추출) — `content_id` 필수 수신

동일 패턴.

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

**동작:** 해당 content_id의 콘텐츠를 스트리밍 처리 중 업데이트.

**result 이벤트:** `content_id` 포함 필수 (프론트가 `_contentId` 갱신에 사용).

---

---

## 3. `POST /content/{content_id}/duplicate` — 신규

창작 스튜디오에서 기존 콘텐츠를 복제합니다.

### 요청

```
POST /api/v1/content/{content_id}/duplicate
Authorization: Bearer {token}
(body 없음)
```

### 응답 (성공 201)

```json
{
  "content_id": "new_content_uuid",
  "title": "원본 제목 (복사본)",
  "status": "draft"
}
```

> 복제된 콘텐츠는 `draft` 상태로 생성되며, 원본의 모든 구조(캐릭터, 이벤트, 관계 등)를 복사합니다.  
> 표지 이미지 및 캐릭터 이미지는 URL만 복사(재생성 불필요).  
> 프론트는 성공 후 목록을 새로고침합니다.

### 에러

| 코드 | 조건 |
|------|------|
| 403 | 본인 콘텐츠가 아님 |
| 404 | 콘텐츠 없음 |
| 409 | 슬롯 초과 (프론트에서 사전 차단하나 서버도 검증 필요) |

### 슬롯 검증

- 프론트: `_slotUsed >= _slotMax` 이면 다이얼로그 표시 후 API 미호출
- 백엔드: 슬롯 초과 시 409 반환 (`GET /content/me/list` 의 `slot_limits` 기준)

---

## 우선순위 정리

| 우선순위 | 항목 | 사유 |
|----------|------|------|
| 🟠 높음 | `POST /content/extract-structure` — `content_id` 필수 수신 | 추출 전 항상 content_id 생성 후 전달, 기존 콘텐츠 업데이트 |
| 🟠 높음 | `POST /content/extract-structure-stream` — `content_id` 필수 수신 | 동일 |
| 🟡 중간 | `POST /content/{id}/duplicate` — 신규 엔드포인트 | 창작 스튜디오 복제 기능 |
