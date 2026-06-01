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

## 우선순위 정리

| 우선순위 | 항목 | 사유 |
|----------|------|------|
| 🟠 높음 | `POST /content/extract-structure` — `content_id` 필수 수신 | 추출 전 항상 content_id 생성 후 전달, 기존 콘텐츠 업데이트 |
| 🟠 높음 | `POST /content/extract-structure-stream` — `content_id` 필수 수신 | 동일 |
