# Android·iOS 캐릭터 3D 참조 렌더링

캐릭터 편집 카드의 **캐릭터 3D** 버튼에서 기존 작업을 불러오거나 관리자가 유료 생성을
요청한다. 콘텐츠·캐릭터 ID는 카드에서 전달하며 Studio 노드 ID를 쓰지 않는다.
전신 이미지와 캐릭터 ID를 먼저 서버에 저장해야 생성할 수 있다. 관리자가 만든 작업 ID를
해당 작가에게 전달하면 작가도 같은 모델을 렌더·검수·적용할 수 있다.

## 역할

- Flutter: Firebase 인증, media-api 통신, GLB SHA-256 확인, 작업 ID 저장, 업로드·검수·적용.
- Android WebView / iOS WKWebView: 앱에 포함한 Three.js 렌더러로 512×768 RGBA PNG 8장 생성.
- 백엔드: FAL 요청·작업 상태·저장·ZIP/PNG/권한/해시 검증. 최종 이미지·비디오 AI 생성도 유지.

모델 생성 API 자체를 기기로 옮기는 기능은 아니다. 렌더링에 전용 Cloud Run/Blender 서버는
필요 없다. 기본 백엔드 모드는 `MODEL3D_RENDERER=client`이며 운영 플래그는 별도 활성화해야 한다.

## 오프라인 렌더 자산

`assets/model3d/renderer.js`는 Studio의 `render.ts` / `profile.ts`를 그대로 번들한 생성 파일이다.
수정은 Studio 원본에서 하고 아래 명령으로 재생성한다. 카메라·조명·색상 규격 변경 시에는
백엔드와 앱의 렌더 프로필도 함께 올린다. 번들 SHA-256과 프로필은 manifest 및 테스트로 검사한다.

```sh
# /Volumes/WORK/Projects/liv_ay_studio
npm ci
npm run build:model3d:mobile -- --outDir ../liv_ay_frontend/assets/model3d
```

라이선스 고지는 빌드가 의존성 원본에서 함께 생성한다. CDN이나 원격 JavaScript는 로드하지 않는다.

## 격리와 수명

GLB는 Flutter가 인증된 `/model3d/jobs/{id}/model`에서 내려받는다. 토큰·API 주소를 WebView에
전달하지 않는다. 렌더 중에만 `127.0.0.1`의 임의 포트에 256-bit 임시 경로를 열어 자산·모델을
전달한다. Host·Origin·경로 검사와 CSP로 외부 통신/탐색을 막고 캐시는 저장하지 않는다.
Android의 HTTP 예외와 iOS ATS 예외는 loopback에만 둔다. 앱 전체 임의 HTTP 허용은 하지 않는다.
debug Android에서만 기존 개발 API 주소 `10.0.2.2`를 추가 허용한다.

기기 화면이 표시된 뒤 시작하며 앱 비활성/잠금/백그라운드/화면 종료 시 렌더·전송을 중단한다.
로컬 서버와 WebView를 해제하고, 다음에 같은 작업 ID를 불러와 재시도한다. 백그라운드 렌더나
자동 재생성은 하지 않는다. 작업 ID만 사용자/콘텐츠/캐릭터별로 저장한다.

GLB 최대 32MiB, 50만 정점, 한 컨텍스트·한 작업, PNG 8장을 순차 처리한다. ZIP 최대 16MiB,
모바일 렌더 제한 3분이다. 실제 모델·저사양 기기 성능은 별도 측정해야 한다.
업로드 중 중단된 경우 상태를 다시 조회한다. ready 결과는 재업로드로 덮어쓰지 않는다.
모든 PNG가 검증·저장된 뒤에만 ready가 되며 실제 정면을 선택해 적용해야 AI 참조가 된다.
클라이언트 렌더와 GLB의 의미적 일치는 작가/관리자가 검수한다.

## 검증

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test

# 기기 ID는 flutter devices로 확인
flutter test integration_test/model3d_render_test.dart -d <android-device-id>
flutter test integration_test/model3d_render_test.dart -d <ios-simulator-id>
```

호스트에서 백엔드 검증기까지 연결하려면 임시 디렉터리를 준비한 뒤 backend에서
아래 수집기를 실행한다. loopback에만 열리고 1MiB 이하 합성 테스트 ZIP만 받는다.

```sh
.venv/bin/python -m tests.model3d_native_collector --output <temporary-output-directory>
# Android: 위 통합 테스트 명령에 추가
--dart-define=MODEL3D_TEST_COLLECTOR=http://10.0.2.2:8768
# iOS 시뮬레이터: 위 통합 테스트 명령에 추가
--dart-define=MODEL3D_TEST_COLLECTOR=http://127.0.0.1:8768
```

수집기는 운영 애플리케이션에 등록하지 않는다. APK/앱 서명·스토어 출시 없이 debug 테스트로
실행하며, 생성한 PNG/ZIP 외의 운영 데이터나 인증 토큰은 전달하지 않는다.

통합 테스트는 Firebase/운영 API/유료 생성 없이 합성 GLB를 실제 시스템 WebView에서 렌더한다.
8개 PNG의 이름·해상도와 ZIP 출력을 확인하고 기기의 임시 폴더에 검증 ZIP을 저장한다.
이는 운영 캐릭터 품질·유료 AI E2E·실물 기기의 성능 검증과 구분한다.

앱 빌드에는 기존 `MEDIA_API_BASE_URL`을 실제 media-api의 `/api/v1` 주소로 주입한다.
스토어 서명·출시·기능 활성화·유료 생성은 이 로컬 구현/검증에 포함되지 않는다.

### 2026-10-17 검증 결과

- Android API 35 에뮬레이터: 네이티브 빌드, 실제 WebView의 8장 PNG/ZIP 생성 통과.
- iOS 26.5 iPhone 17 Pro 시뮬레이터: Xcode 빌드, 실제 WKWebView의 8장 PNG/ZIP 생성 통과.
- 양쪽 ZIP을 호스트의 실제 백엔드 PNG 검증기로 검사하고 인증 업로드·적용 경로의 mock
  계약 테스트에 재사용했다. 운영 API 호출·FAL 과금·실제 캐릭터 품질 검증과는 별개다.
- Flutter 단위·위젯 테스트 및 Studio 회귀 테스트 통과. 실물 Android/iPhone 성능은 미검증.
- 일반 앱도 Android debug APK와 iOS arm64 시뮬레이터 앱 빌드 통과.

로컬 Flutter 3.44.0 / Xcode 27.0의 범용 시뮬레이터 빌드는 Flutter framework의
`arm64 x86_64` 검증 단계에서 실패했다. 프로젝트의 아키텍처 설정은 바꾸지 않고,
아래 두 설정을 담은 임시 xcconfig로 단일 arm64 일반 앱 빌드를 검증했다.

```text
ARCHS = arm64
ONLY_ACTIVE_ARCH = YES
```

```sh
XCODE_XCCONFIG_FILE=<temporary-arm64-xcconfig> flutter build ios --simulator --debug --no-pub
```
