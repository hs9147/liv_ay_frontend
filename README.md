# liv_ay_frontend

Liv-ay 비주얼 노벨 게임 플랫폼의 Flutter 클라이언트. FastAPI 백엔드(`liv_ay_backend`)와
통신하며 iOS / Android / Web을 지원한다.

## 기술 스택

- Flutter (Dart SDK `^3.11.5`) · Riverpod 3 (상태 관리)
- Firebase (Auth · Firestore 리스너 · Cloud Messaging)
- Dio (REST) · `package:http` (SSE 스트리밍) · in_app_purchase · google_mobile_ads

## 로컬 실행

```bash
flutter pub get
flutter run --dart-define-from-file=.env
```

### 서버 주소는 `.env`가 준다

주소는 **둘**이고, 저장소의 [`.env`](./.env)가 둘 다 들고 있다. 공개 Cloud Run 주소뿐이라
커밋한다(`liv_ay_universe`와 같은 관례). `run`·`build`·`test` 어디서든
`--dart-define-from-file=.env`를 붙인다 — 값은 **컴파일 시점에** 박히므로 실행 중에
고칠 방법이 없다.

| 변수 | 가리키는 곳 | 빠지면 |
|---|---|---|
| `API_BASE_URL` | ① app-api (`liv-ay-backend`) | 아래 폴백으로 떨어진다 |
| `MEDIA_API_BASE_URL` | ③ media-api (`liv-ay-media-api`) | `baseUrl`로 떨어지고 **app-api가 404로 답한다** |

**`MEDIA_API_BASE_URL`은 선택 항목이 아니다.** 미디어 표면(생성·보관함·BGM·표식)은
app-api에서 media-api로 내려갔다. 비운 채 빌드하면 앱은 뜨지만 미디어가 전부 404다
(`lib/core/api_client.dart`의 `mediaBaseUrl`). 비워도 되는 경우는 로컬에서 media-api를
따로 띄우지 않을 때뿐이다.

두 값 모두 접미사 `/api/v1`까지 포함한다 — `liv_ay_universe`의 `.env`가 **루트만** 담는
것과 다르니 옮겨 붙이지 말 것.

### `API_BASE_URL` 미지정 시 폴백

| 환경 | 폴백 |
|---|---|
| 디버그 · Android 에뮬레이터 | `http://10.0.2.2:8000/api/v1` (호스트 루프백) |
| 디버그 · 그 외(웹/데스크톱/실기기) | `http://localhost:8000/api/v1` |
| 릴리스 | `https://182.211.50.119:8000/api/v1` |

실기기에서 개발 머신의 LAN 백엔드로 붙거나 스테이징/운영을 가리키려면 `API_BASE_URL`을
주입한다. 운영 릴리스는 raw-IP 폴백 대신 정식 도메인을 `API_BASE_URL`로 주입하는 것을 권장한다
(raw-IP는 TLS 인증서 검증이 취약).

## 테스트 · 정적 분석

```bash
flutter analyze
flutter test
```

## 프로젝트 구조 (`lib/`)

- `core/` — `api_client.dart`(REST/SSE 클라이언트 + Dio 인터셉터: 인증 토큰, 멱등성 키, 재시도), 색상/전역
- `providers/` — Riverpod Notifier/FutureProvider (게임 상태, 유저, 홈 목록 등)
- `screens/` — 화면 위젯 (홈, UGC 생성, 게임플레이, 멀티, 스토어 등)
- `services/` — 광고·오디오·구매·딥링크 매니저
- `models/` · `l10n/` — 데이터 모델 · 다국어 리소스
