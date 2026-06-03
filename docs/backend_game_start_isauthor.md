# 백엔드 전달 사항 — POST /game/start 변경 및 is_my_content

> 작성일: 2026-06-03

---

## 1. POST /game/start — 변경사항

### 제거된 필드

| 필드 | 이전 | 변경 후 |
|------|------|---------|
| `is_multi` | `bool` (멀티플레이어 세션 생성 여부) | **완전 제거** |

멀티플레이어는 `POST /multi/room/create` 전용 엔드포인트로 분리되었습니다.  
`POST /game/start`는 싱글플레이어 전용입니다.

### 추가된 필드

| 필드 | 타입 | 전송 조건 | 설명 |
|------|------|----------|------|
| `is_my_content` | `bool` | `true`일 때만 전송 | 작가 본인이 자신의 작품을 플레이하는 경우 |

`false`일 때는 필드 자체를 전송하지 않습니다.

### 최종 Request Body

```json
{
  "content_id": "string",
  "slot": 1
}
```

```json
{
  "content_id": "string",
  "slot": 1,
  "is_my_content": true
}
```

### 트리거 조건

`is_my_content: true`가 전송되는 경우:
- 홈 화면 **"내 작품"** 섹션의 플레이(▶) 버튼을 탭한 경우

`is_my_content` 없이 전송되는 경우 (일반 플레이):
- 홈 화면 콘텐츠 목록에서 탭
- 검색 화면에서 탭
- 이어하기 (`_resumeWithSession` — `/game/start` 미호출)

---

## 2. GET /game/sessions — 응답 필드 추가 요청

이어하기 진입 시 `is_my_content`를 복원하기 위해, 세션 목록 응답에 해당 필드가 필요합니다.

### 현재 프론트엔드 코드

```dart
// home_screen.dart _buildResumeCard()
final isMyContent = session['is_my_content'] as bool? ?? false;
```

누락 시 `false`(디버그 버튼 비표시)로 폴백합니다.

### 요청 응답 구조

```json
{
  "sessions": [
    {
      "session_id": "string",
      "content_id": "string",
      "content_title": "string",
      "turn_count": 0,
      "is_my_content": true
    }
  ]
}
```

---

## 3. is_my_content 사용 목적

`is_my_content`는 게임플레이 화면(`GameplayScreen`)에서 **디버그 버튼 표시 여부**를 제어합니다.

- `is_my_content == true` → 우상단 디버그(🐛) 버튼 표시
- `is_my_content == false` (기본값) → 디버그 버튼 숨김

작가가 자신의 작품을 테스트할 때 월드 상태, 이벤트 진행, 캐릭터 상태 등 내부 디버그 정보를 확인할 수 있도록 하기 위한 기능입니다.

---

## 4. 정리

| 항목 | 내용 |
|------|------|
| `POST /game/start` body에서 `is_multi` | **삭제** — 멀티는 `/multi/room/create` 사용 |
| `POST /game/start` body에 `is_my_content` | **추가** — true일 때만 전송, 세션에 저장 요청 |
| `GET /game/sessions` 응답에 `is_my_content` | **추가** — 이어하기 시 디버그 버튼 복원용 |
