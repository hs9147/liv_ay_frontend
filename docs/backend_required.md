# 백엔드 반영 필요 항목

> 프론트엔드 작업 브랜치: `claude/frontend-media-generation-1WeHC`
> 최종 수정: 2026-05-31

---

## 1. `POST /content/extract` (무료 추출) — `content_id` 선택 수신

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

**Response:** 기존과 동일. 응답에 `content_id` 포함 권장 (프론트가 `characterId` 반영에 활용).

---

## 2. `POST /content/extract/stream` (상세 추출) — `content_id` 선택 수신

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
| 🟠 높음 | `content_id` 수신 — 무료 추출 | 추출 후 기존 콘텐츠 유지 및 `characterId` 반영 |
| 🟠 높음 | `content_id` 수신 — 상세 추출 | 동일 |
