# Liv-ay 기능 추가 핸드오버 문서

> **브랜치:** `claude/review-missing-features-rLlEh` (FE + BE 공통)
> **작성일:** 2026-05-11
> **커버 범위:** 두 세션에 걸쳐 추가된 모든 기능 및 버그 수정

---

## 1. 구현 완료 항목

### 1-1. 백엔드 (`hs9147/liv_ay_backend`)

| 엔드포인트 | 파일 | 설명 |
|---|---|---|
| `POST /auth/fcm-token` | `app/routes/auth.py` | FCM 토큰 저장/갱신 |
| `GET /content/list?q=` | `app/routes/content.py` | 키워드 검색 (제목/시놉시스 인메모리 필터) |
| `GET /media/library` | `app/routes/media.py` | 생성된 미디어 목록 (최대 100건, created_at 내림차순) |
| `DELETE /media/{id}` | `app/routes/media.py` | 미디어 삭제 + 부분 보석 환불 (이미지 1💎, 영상 2💎) |
| `POST /game/scene/generate-image` | `app/routes/game.py` | 현재 장면 이미지 생성 (2💎, Replicate API) |
| `POST /game/scene/generate-video` | `app/routes/game.py` | 현재 장면 5초 영상 생성 (7💎, SVD/ZeroScope) |
| `POST /credit/cash-purchase` | `app/routes/credit.py` | PRO 전용: 캐시→보석(50캐시=1💎) / 캐시→코인(10캐시=10🪙) |

**모델/서비스 변경:**

| 파일 | 변경 내용 |
|---|---|
| `app/models/image.py` | `STYLE_MODEL_MAP` + `StyleInfo.model` 필드 추가 |
| `app/models/transaction.py` | `CASH_PURCHASE_GEM`, `CASH_PURCHASE_COIN` 타입 추가 |
| `app/models/settlement.py` | `CashPurchaseType`, `CASH_PURCHASE_PRODUCTS`, `CashPurchaseRequest` 추가 |
| `app/main.py` | media 라우터 등록 (`/api/v1`) |

---

### 1-2. 프론트엔드 (`hs9147/liv_ay_frontend`)

**신규 화면:**

| 화면 | 파일 | 진입 경로 |
|---|---|---|
| 창작 허브 | `lib/screens/content_creation_hub.dart` | 탭 바 2번 탭 |
| 프로필 메뉴 | `lib/screens/profile_menu_screen.dart` | 탭 바 4번 탭 |
| 미디어 보관함 | `lib/screens/media_library_screen.dart` | 상점 AppBar 아이콘 |

**주요 화면 변경:**

| 화면 | 변경 내용 |
|---|---|
| `home_screen.dart` | 출석 배너 수령 후 숨김, CTA 배너 → 창작 허브 이동, 이어하기 3슬롯 고정 (빈 슬롯 플레이스홀더), 슬롯 삭제 버튼, forceNew 구분 |
| `gameplay_screen.dart` | 채팅 버튼 UI 숨김(메서드 유지), 이미지(2💎)/영상(7💎) 생성 플로팅 버튼 추가, 선택지 2🪙 배지, 스타일 선택 다이얼로그, 결과 다이얼로그(URL 복사) |
| `ugc_creation_screen.dart` | `contentId` 파라미터 추가, SharedPreferences 2초 디바운스 자동저장, 기존 콘텐츠 로드, 삭제 버튼, 퍼블리시 시 드래프트 초기화 |
| `store_screen.dart` | PRO 전용 캐시 상점 섹션, 미디어 보관함 AppBar 단축키 |
| `creator_dashboard.dart` | 수익 레이블 "코인/🪙" → "캐시" 전면 교체 |
| `main_navigation.dart` | 탭 2: `UGCCreationScreen` → `ContentCreationHubScreen`, 탭 4: `CreatorDashboard` → `ProfileMenuScreen` |
| `api_client.dart` | 6개 신규 메서드 추가 (미디어, 장면 생성, 콘텐츠 관리, 캐시 구매) |

---

## 2. 리뷰 중 발견 및 수정된 버그

### BUG-01 (Critical, 수정 완료) — Firestore 보석 필드 경로 오류

**커밋:** `83fead32` (백엔드)

**증상:** `POST /game/scene/generate-image`, `generate-video`, `DELETE /media/{id}` 에서 보석 잔액을 항상 0으로 읽어 이미지/영상 생성이 무조건 402 에러 반환.

**원인:** `game.py`의 `_deduct_gems`/`_refund_gems`와 `media.py`의 환불 로직이 `users.gems` 필드를 읽고 쓰고 있었음. 실제 Firestore 경로는 `users.{uid}.credits.gem` (CreditEngine 및 UserProvider 기준).

**수정:**
```python
# 수정 전 (잘못됨)
current = data.get("gems", 0)
user_ref.update({"gems": new_bal})

# 수정 후
current = (data.get("credits") or {}).get("gem", 0)
user_ref.update({"credits.gem": new_bal})
```

---

### BUG-02 (Critical, 수정 완료) — Flutter 컴파일 오류: `user.adViewsToday`

**커밋:** 이 PR의 프론트엔드 최종 커밋

**증상:** `StoreScreen` 빌드 시 `The getter 'adViewsToday' isn't defined for the type 'UserState'` 컴파일 에러.

**원인:** `store_screen.dart`의 `_buildAdCard`가 `user.adViewsToday`를 참조했으나 `UserState`에는 해당 필드가 없음. 올바른 필드명은 `adWatchCount`.

**수정:**
```dart
// 수정 전
final adViewsLeft = 5 - user.adViewsToday;

// 수정 후
final adViewsLeft = 5 - user.adWatchCount;
```

---

## 3. 알려진 미결 이슈

### ISSUE-01 (Medium) — 보석 차감이 CreditEngine 트랜잭션을 우회

**파일:** `app/routes/game.py` (`_deduct_gems`, `_refund_gems`), `app/routes/media.py` (환불 로직)

**내용:** 장면 미디어 생성과 미디어 삭제 환불은 직접 Firestore read-modify-write를 수행한다. CreditEngine의 `@firestore.transactional` 패턴을 쓰지 않아:
1. 동시 요청 시 레이스 컨디션 발생 가능 (두 요청이 같은 잔액을 읽고 각자 차감)
2. 거래 내역(`transactions` 컬렉션)에 기록이 남지 않아 `GET /credit/transactions`에 미표시

**권장 수정:** `_deduct_gems`를 `CreditEngine.spend_gem(uid, cost, TransactionType.IMAGE_GEN)` 호출로 교체하고, `_refund_gems`를 `CreditEngine.refund_gem()`으로 교체.

---

### ISSUE-02 (Medium) — 미디어 삭제 환불이 생성 비용보다 적음

**내용:** 미디어 보관함에서 삭제 시 이미지 1💎, 영상 2💎 환불. 생성 비용은 각각 2💎, 7💎. 즉 삭제해도 전액 환불이 아님.

**현재 상태:** 의도적 설계인지 버그인지 미확인. 운영 정책 결정 후 `_IMAGE_REFUND`, `_VIDEO_REFUND` 상수 수정 요망.

---

### ISSUE-03 (Low) — 게임 슬롯 번호 하드코딩

**파일:** `lib/screens/home_screen.dart`

**내용:** `apiClient.startGame(contentId, 1, ...)` — 슬롯 번호를 항상 1로 보냄. 서버는 요청된 슬롯 번호를 세션 문서에 저장하나 기능상 영향은 없음. 3개 슬롯을 순차 할당하려면 현재 세션 목록에서 빈 슬롯 번호를 계산해 전달해야 함.

---

### ISSUE-04 (Low) — 캐시 구매 잔액 레이스 컨디션

**파일:** `app/routes/credit.py` (`cash_purchase`)

**내용:** `get_revenue_summary()`로 cashable_coin 확인 후 `cashouts`에 기록하는 두 단계 사이에 다른 요청이 같은 캐시를 소진할 수 있음. Firestore 트랜잭션으로 원자화하려면 cashable_coin을 별도 필드로 캐싱해야 하는 구조 변경이 필요. 동시 요청이 매우 드문 환경이므로 즉각 대응 우선순위는 낮음.

---

### ISSUE-05 (Pending) — 성인 인증 외부 SDK 미연동

**내용:** `/auth/adult-verify`는 다이얼로그 동의 후 바로 플래그를 세팀. KCB PASS / NICE 외부 인증 연동은 계약 선행 필요. 연동 시 BE `adult_verify` 엔드포인트에 토큰 파라미터 추가 및 서버사이드 검증 로직 구현 필요.

---

### ISSUE-06 (Pending) — Replicate API 응답 URL 영속성

**내용:** Replicate에서 반환하는 이미지/영상 URL은 1시간 후 만료될 수 있음. `media_library` 컬렉션에 저장하기 전에 GCS로 복사해 영구 URL로 교체하는 로직이 없음. 미디어 보관함에서 만료 URL을 표시하면 빈 이미지가 노출됨.

**권장 수정:** `generate-image`/`generate-video` 성공 후 `httpx`로 파일을 받아 `GCS_BUCKET_NAME` 버킷에 업로드하고 GCS URL을 `media_library`에 저장.

---

## 4. 환경 변수 요구사항

| 변수 | 용도 | 필수 여부 |
|---|---|---|
| `REPLICATE_API_TOKEN` | 장면 이미지/영상 생성 | 신규 필수 |
| `GCP_PROJECT_ID` | Firebase / Vertex AI | 기존 필수 |
| `GCS_BUCKET_NAME` | Cloud Storage | 기존 필수 |
| `VERTEX_AI_MODEL` | AI 장면 생성 | 기본값 있음 |
| `FIREBASE_CREDENTIAL_PATH` | 서비스 계정 키 | 로컬 개발 시 필요 |

`REPLICATE_API_TOKEN`이 비어 있으면 `generate-image`/`generate-video`는 Replicate 인증 오류로 실패하고 차감한 보석을 환불합니다.

---

## 5. 변경 금지 항목 (헌법 조항)

아래 파일은 이전 세션에서 확립된 핵심 패턴입니다. **수정 전 반드시 사유를 문서화하세요.**

| 파일 | 이유 |
|---|---|
| `lib/screens/gameplay_screen.dart` (WidgetsBindingObserver) | 세션 스트림 일시정지/재개 패턴 — 변경 시 Firestore 할당량 폭발 위험 |
| `lib/core/api_client.dart` (인터셉터 401 재시도 로직) | Firebase 토큰 갱신 + Firestore 할당량 보호 |
| `app/services/credit_engine.py` (`@firestore.transactional`) | 잔액 동시성 보호 — 트랜잭션 없이 변경 시 이중 지출 가능 |
| `firestore.rules` | 전체 클라이언트 직접 쓰기 차단 — 변경 시 보안 구멍 |
| `app/services/settlement_service.py` (정산 제외 로직) | 동일 IP/기기 어뷰징 방지 로직 |

---

## 6. 핵심 설계 결정

| 결정 | 이유 |
|---|---|
| Firestore `where + orderBy` 복합 쿼리 회피 → 클라이언트 정렬 | 복합 인덱스 생성 없이 즉시 동작하기 위함 |
| `forceNew: false`는 이어하기 슬롯에서만, 나머지는 `forceNew: true` | 실수로 기존 세션을 덮어쓰는 것을 방지 |
| 캐시 구매 기록을 `cashouts` 컬렉션에 `status: paid`로 저장 | `get_revenue_summary()`의 기존 집계 쿼리가 자동으로 차감분 반영 |
| `ugc_draft_*` SharedPreferences 키로 자동 저장 | `contentId` 있을 때는 자동 저장 비활성 (기존 콘텐츠 편집 시 덮어쓰기 방지) |
| 미디어 라우터를 `/api/v1` 접두사로 등록 | 다른 라우터와 동일한 버전 네임스페이스 유지 |

---

## 7. 전체 변경 파일 목록

### 백엔드

```
app/main.py                      # media 라우터 등록
app/models/image.py              # STYLE_MODEL_MAP, StyleInfo.model
app/models/transaction.py        # CASH_PURCHASE_GEM/COIN 타입
app/models/settlement.py         # CashPurchaseType, CASH_PURCHASE_PRODUCTS, CashPurchaseRequest
app/routes/auth.py               # POST /auth/fcm-token
app/routes/content.py            # GET /content/list?q= 키워드 검색
app/routes/credit.py             # POST /credit/cash-purchase
app/routes/game.py               # POST /game/scene/generate-image, generate-video + 필드 경로 버그 수정
app/routes/media.py              # GET /media/library, DELETE /media/{id} + 필드 경로 버그 수정
```

### 프론트엔드

```
lib/core/api_client.dart                  # 신규 메서드 6개
lib/screens/main_navigation.dart          # 탭 2, 4 변경
lib/screens/home_screen.dart             # 이어하기 슬롯, CTA, 출석 배너
lib/screens/gameplay_screen.dart         # 미디어 생성 버튼, 선택지 배지
lib/screens/creator_dashboard.dart       # 수익 레이블 캐시로 변경
lib/screens/ugc_creation_screen.dart     # contentId, 자동저장, 삭제
lib/screens/store_screen.dart            # PRO 캐시 상점, adWatchCount 버그 수정
lib/screens/content_creation_hub.dart    # 신규 — 창작 허브
lib/screens/profile_menu_screen.dart     # 신규 — 프로필 메뉴
lib/screens/media_library_screen.dart    # 신규 — 미디어 보관함
lib/widgets/empty_state.dart             # 신규 — 공통 빈 상태 위젯
lib/providers/home_provider.dart         # FCM, 검색 프로바이더
```

---

## 8. 다음 단계 권장 작업 (우선순위 순)

1. **[즉시]** `REPLICATE_API_TOKEN` 환경 변수 서버에 등록
2. **[단기]** ISSUE-01 해결: `_deduct_gems`/`_refund_gems`를 `CreditEngine` 메서드로 교체
3. **[단기]** ISSUE-06 해결: Replicate URL → GCS 복사 후 저장
4. **[중기]** ISSUE-02 결정: 미디어 삭제 환불 금액 정책 확정
5. **[중기]** ISSUE-05: 성인 인증 외부 SDK 업체 계약 및 연동
6. **[장기]** Sprint 3 기능: 온보딩, 딥링크, 앱 버전 체크, 즐겨찾기
