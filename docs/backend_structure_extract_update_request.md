# Backend change request: content structure extraction and editing

> **2026-06 업데이트**: 아래 내용은 작성 시점 기준이며, 현재 코드 기준 데이터 모델은
> `api_my_content_response.md` / `backend_required.md`를 따릅니다.
> - `initial_behavioral` → `initial_relations`로 변경, `favor`/`hostility` 2종 →
>   `affection`/`hostility`/`trust`/`fear` 4종으로 확장됨.
> - `CharacterInternal.personality`/`appearance`/`base_image_url` 등 평면 구조 →
>   캐릭터별 `static`/`behavioral` 중첩 구조로 변경됨 (`_buildCharactersPayload`).
> - 항목 0(PRO 크리에이터 상태)은 `creator_grade` 필드로 반영 완료 (`user_provider.dart`).
> - 항목 1: `PATCH /content/{id}`는 이미 `characters`/`initial_relations`/`events`를
>   포함하여 전송 중 (`_buildUpdatePayload`). AI 재추출 차단은
>   `_contentStatus == 'registered'`(작품등록 완료)인 경우에만 적용됨 — 일반 저장 상태에서는
>   재추출 가능.

## Context

The Flutter creation screen now calls:

- `POST /api/v1/content/extract-structure`
- Request: `title`, `synopsis`, `context`, `max_characters`, `max_events`
- Response used by frontend: `characters`, `initial_behavioral`, `events`, `warnings`

The frontend has been updated to match the current backend models:

- `CharacterInternal.personality` is used for personality.
- `CharacterInternal.appearance` is used for image prompt / appearance text.
- `CharacterInternal.base_image_url` is used for generated character image URL.
- `CharacterRelationship` uses `char_a`, `char_b`, `favor`, `hostility`.

## Requested backend updates

### 0. Expose PRO creator status to frontend

The profile menu now shows `PRO 크리에이터 스튜디오` only when the user state has a PRO creator flag.

Please expose one of the following fields in both Firestore `users/{uid}` and `/auth/me`:

- Preferred: `is_pro_creator: true`
- Or: `creator: {"grade": "pro"}`
- Or: `creator_grade: "pro"`

Plain `subscription.plan == "pro"` should remain a subscription flag only. The frontend intentionally does not treat a normal PRO subscription as PRO creator status.

### 1. Add characters to content update

Current `PATCH /api/v1/content/{content_id}` supports `title`, `synopsis`, `context`, `is_adult`, `initial_behavioral`, and `events`, but not `characters`.

Please add:

```py
class ContentUpdateRequest(BaseModel):
    title: Optional[str] = None
    synopsis: Optional[str] = None
    context: Optional[str] = None
    is_adult: Optional[bool] = None
    characters: Optional[list[CharacterCreateRequest]] = None
    background: Optional[BackgroundCreateRequest] = None
    initial_behavioral: Optional[list[CharacterRelationship]] = None
    events: Optional[list[Event]] = None
```

When `characters` is provided:

- Preserve existing `character_id` values by matching on `external.name` where possible.
- Generate new `character_id` values for new names.
- Remove characters omitted from the submitted list only while the content is unpublished.
- Keep `characters_external`, `characters_internal`, `character_ids`, and `characters` in `contents_private` consistent.
- Re-index RAG when `characters`, `context`, or `events` change.

This is needed because the creation screen can AI-extract a new structure after a draft already exists, but the frontend cannot persist changed characters through the current PATCH API.

Until this API is available, the frontend blocks AI structure re-extraction on an existing content edit screen to avoid showing structure data that cannot be saved to the backend.

### 2. Make detail response model include structure fields

`ContentService.get_content_detail()` already returns `initial_behavioral` and `events`, but `ContentDetail` does not declare them.

Please update `ContentDetail`:

```py
class ContentDetail(BaseModel):
    content_id: str
    author_uid: str
    title: str
    synopsis: str
    context: str
    characters: list[Character]
    background: Optional[Background]
    initial_behavioral: list[CharacterRelationship] = Field(default_factory=list)
    events: list[Event] = Field(default_factory=list)
    is_adult: bool
    avg_rating: float
    rating_count: int
```

Also consider setting `response_model=ContentDetail` on `GET /api/v1/content/{content_id}` once the model is complete.

### 3. Confirm extraction response contract

Please keep `POST /api/v1/content/extract-structure` response compatible with `ContentCreateRequest`:

- `characters[].external.name`
- `characters[].internal.personality`
- `characters[].internal.appearance`
- `characters[].internal.speech_style`
- `characters[].internal.base_image_url`
- `initial_behavioral[].char_a`
- `initial_behavioral[].char_b`
- `initial_behavioral[].favor`
- `initial_behavioral[].hostility`
- `events[].event_id`
- `events[].name`
- `events[].description`
- `events[].trigger_hint`
- `events[].progress_max`
- `events[].is_key_event`

Avoid adding frontend-only fields such as `relation_type`, `description` on relationships, or `image_description` on `external`, unless the Pydantic models are intentionally expanded to store them.

### 4. Suggested acceptance checks

- `POST /content/extract-structure` returns a response that validates as `ContentStructureExtractResponse`.
- `PATCH /content/{content_id}` with `characters`, `initial_behavioral`, and `events` updates the unpublished draft.
- `GET /content/{content_id}` returns the updated characters, relationships, and events.
- Existing character image URLs stored in `internal.base_image_url` survive character updates when the character name is unchanged.
- RAG re-index runs after updates to `context`, `characters`, or `events`.
