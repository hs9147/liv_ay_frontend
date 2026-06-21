# Liv-ay 프론트엔드 코드 리뷰 — 2026-06-21

> **작성일:** 2026-06-21
> **대상 브랜치:** `claude/code-review-7hq2v0` (main 기준)
> **범위:** 코드 전반 (아키텍처 · 핵심 인프라 · 흔한 결함 패턴)
> **비고:** 환경에 Flutter toolchain이 없어 `flutter analyze` 대신 수동 리뷰로 진행.

전반적으로 Riverpod 상태관리, API 클라이언트 계층 분리, 4개국어 l10n, 테마 토큰(AppColors)
적용이 양호하다. 아래는 우선순위별 발견사항과 처리 결과다.

---

## 요약 표

| # | 항목 | 심각도 | 파일 | 처리 |
|---|------|--------|------|------|
| 1 | 운영 API가 평문 HTTP + 하드코딩 IP | 🔴 Critical(보안) | `core/api_client.dart` | ⏸ 보류(운영 도메인 대기) |
| 2 | 초대 딥링크 파싱 버그(`livay://join/CODE`가 항상 null) | 🟠 High(기능) | `services/deep_link_service.dart` | ✅ 수정 |
| 3 | `_getToken()` 죽은 코드(`Bearer null`) | 🟡 Medium | `core/api_client.dart` | ✅ 제거 |
| 4 | AdMob ID가 App ID(`~`) 포맷이라 로드 실패 | 🟡 Medium | `services/ad_manager.dart` | ✅ 테스트 광고단위 ID(`/`)로 정정 |
| 5 | SSE 재연결 리소스 누수 + 잔여 soloScene | 🟡 Medium | `providers/multi_game_provider.dart` | ✅ 수정 |
| 6 | `print()` 사용 | 🟢 Low | `services/ad_manager.dart` | ✅ `debugPrint`로 교체 |
| 7 | `ugc_creation_screen.dart` 6,312줄 비대화 | 🟢 Low | `screens/ugc_creation_screen.dart` | 권고(미수정) |

수정 커밋: `8cd6564` — "코드 리뷰 지적사항 수정: 딥링크 파싱/SSE 누수/AdMob ID/죽은 코드"

---

## 1. 🔴 운영 API 평문 HTTP + 하드코딩 IP — **보류**

`lib/core/api_client.dart`의 운영 폴백이 다음과 같다.

```dart
return 'http://182.211.50.119:8000/api/v1';   // 운영 폴백
```

- 모든 요청에 Firebase ID 토큰이 `Authorization: Bearer ...`로 실리는데 **평문 HTTP라
  MITM으로 인증 토큰·결제/개인정보 탈취가 가능**하다.
- iOS ATS / Android `cleartextTraffic` 정책상 스토어 심사·런타임에서도 문제가 될 수 있다.
- `docs/spec-current.md`에는 운영 URL이 `https://api.liv-ay.com/api/v1`로 적혀 있으나
  **실제 코드는 평문 IP로 회귀**한 상태다(문서·코드 불일치).

**조치 필요(출시 차단):** 운영 엔드포인트를 **HTTPS + 도메인**으로 전환.
운영 도메인 확정 시 `baseUrl`의 운영 폴백만 교체하면 된다. 빌드 시
`--dart-define=API_BASE_URL=https://...` 주입도 가능.

---

## 2. 🟠 초대 딥링크 파싱 버그 — **수정 완료**

`buildInviteLink`는 `livay://join/$roomCode`를 생성한다. 이 URI는
`host == 'join'`, `pathSegments == ['ABC123']`(길이 1)로 파싱된다.
기존 `_extractRoomCode`는 `pathSegments.length >= 2`일 때 `pathSegments[1]`만 읽어
**앱이 만든 초대 링크가 항상 `null`로 떨어졌다.**

수정: `host == 'join'`인 경우 `pathSegments.first`를 코드로 사용하도록 분기 추가.
`livay:///join/CODE`(경로 세그먼트형)·`?code=` 쿼리형도 모두 처리.

---

## 3. 🟡 `_getToken()` 죽은 코드 — **수정 완료**

`synthesizeTts()`가 항상 `null`을 반환하는 `_getToken()`을 호출해
`Authorization: Bearer null`을 명시적으로 실었다(실제로는 인터셉터가 덮어써 우연히 동작).
오해 소지 코드 제거 — Authorization은 `_buildInterceptor()`가 자동 주입한다.

---

## 4. 🟡 AdMob ID 포맷 오류 — **수정 완료**

`ad_manager.dart`의 `_adUnitId`가 `ca-app-pub-3940256099942544~...` 형태였다.
`~`는 **App ID 포맷**이며 광고 단위 ID는 `/` 포맷이라, 운영은 물론 테스트에서도
리워드 광고 로드가 실패한다.

수정: Google 공식 **테스트 리워드 광고 단위 ID**(`/`)로 정정.
- Android: `ca-app-pub-3940256099942544/5224354917`
- iOS: `ca-app-pub-3940256099942544/1712485313`

> ⚠️ 여전히 **테스트 ID**다. 출시 전 AdMob 콘솔 운영 광고 단위 ID로 교체 필요(F-P0-4).

---

## 5. 🟡 SSE 재연결 누수 + 잔여 soloScene — **수정 완료**

`multi_game_provider.dart`의 `_listenSse`가 `onError`/`onDone`에서 재연결할 때
`_cancelSse()` 없이 `_sseClient`를 새로 할당해 이전 client/subscription이 정리되지 않았다.
→ `_listenSse` 진입부에서 `_cancelSse()`를 먼저 호출하도록 수정.

또한 `submitAction`이 비(非)솔로 행동 제출 시 `null`을 넘겨 기존 `soloScene`이 유지되어
파티 복귀 직후 오래된 솔로 씬이 노출될 여지가 있었다. → 항상 새 값(없으면 제거)으로 반영.

---

## 6. 🟢 `print()` → `debugPrint` — **수정 완료**

`ad_manager.dart`의 `print()`(kDebugMode 가드) 2건을 `debugPrint`로 교체(lint `avoid_print`).

---

## 7. 🟢 단일 파일 비대화 — **권고(미수정)**

`ugc_creation_screen.dart`가 6,312줄. 이미 parsers/part 파일 분리를 시작했으니
섹션 위젯·상태를 계속 추출 권장.

---

## 후속 과제(출시 전)

- [ ] **#1 운영 API HTTPS 전환** — 운영 도메인 확정 후 `api_client.dart` 운영 폴백 교체 (보안 차단)
- [ ] **AdMob 운영 광고 단위 ID 교체** (현재 동작하는 테스트 ID로 정정만 한 상태, F-P0-4)
- [ ] `spec-current.md`의 운영 URL 표기와 실제 코드 일치화
- [ ] `ugc_creation_screen.dart` 추가 분리(선택)
