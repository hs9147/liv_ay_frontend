# Backend change request: content structure extraction and editing

## Context

The Flutter creation screen now calls:

- `POST /api/v1/content/extract-structure`
- Request: `title`, `synopsis`, `context`, `max_characters`, `max_events`
- Response used by frontend: `characters`, `character_relationships`, `events`, `warnings`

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

Current `PATCH /api/v1/content/{content_id}` supports `title`, `synopsis`, `context`, `is_adult`, `character_relationships`, and `events`, but not `characters`.

Please add:

```py
class ContentUpdateRequest(BaseModel):
    title: Optional[str] = None
    synopsis: Optional[str] = None
    context: Optional[str] = None
    is_adult: Optional[bool] = None
    characters: Optional[list[CharacterCreateRequest]] = None
    background: Optional[BackgroundCreateRequest] = None
    character_relationships: Optional[list[CharacterRelationship]] = None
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

`ContentService.get_content_detail()` already returns `character_relationships` and `events`, but `ContentDetail` does not declare them.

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
    character_relationships: list[CharacterRelationship] = Field(default_factory=list)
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
- `character_relationships[].char_a`
- `character_relationships[].char_b`
- `character_relationships[].favor`
- `character_relationships[].hostility`
- `events[].event_id`
- `events[].name`
- `events[].description`
- `events[].trigger_hint`
- `events[].progress_max`
- `events[].is_key_event`

Avoid adding frontend-only fields such as `relation_type`, `description` on relationships, or `image_description` on `external`, unless the Pydantic models are intentionally expanded to store them.

### 4. Suggested acceptance checks

- `POST /content/extract-structure` returns a response that validates as `ContentStructureExtractResponse`.
- `PATCH /content/{content_id}` with `characters`, `character_relationships`, and `events` updates the unpublished draft.
- `GET /content/{content_id}` returns the updated characters, relationships, and events.
- Existing character image URLs stored in `internal.base_image_url` survive character updates when the character name is unchanged.
- RAG re-index runs after updates to `context`, `characters`, or `events`.
