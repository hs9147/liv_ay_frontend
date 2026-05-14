📘 Liv_ay (라이브에이) 프론트엔드 인수인계서

**문서 버전:** v1.0  
**최종 업데이트:** 2026년 5월  
**작성자:** 프론트엔드 리드 (Gemini)  

---

## 1. 프로젝트 개요 및 기술 스택
Liv_ay는 유저가 직접 세계관과 캐릭터를 창조하고(UGC), AI가 시나리오와 이미지를 생성하며 대화를 이어나가는 **AI 기반 비주얼 노벨 플랫폼**입니다.

### 🛠 기술 스택
*   **Framework:** Flutter (크로스 플랫폼 UI)
*   **State Management:** Riverpod 2.0 (`Notifier` / `NotifierProvider`)
*   **Network:** Dio (REST API 클라이언트 및 인터셉터)
*   **BaaS & Auth:** Firebase Auth (구글/이메일 로그인), Firebase Core
*   **Database 접근:** Firestore SDK (일부 Public 데이터 읽기 전용)
*   **Local Storage:** SharedPreferences (별점 팝업 상태 등 영속성 관리)
*   **Monetization:** `in_app_purchase` (결제), `google_mobile_ads` (보상형 광고)
*   **Device Info:** `device_info_plus` (어뷰징 방지용 기기 ID 추출)

---

## 2. 프론트엔드 아키텍처 및 폴더 구조
프로젝트는 기능과 역할을 명확히 분리하여 유지보수를 극대화한 구조를 따릅니다.

```text
lib/
 ┣ 📂 core/             # 앱 전역 코어 로직
 ┃ ┣ 📜 api_client.dart # Dio 통신 클라이언트 (토큰 관리, 에러 인터셉터)
 ┃ ┗ 📜 skins.dart      # 장르별 대화창 UI 스킨(Theme) 정의
 ┣ 📂 models/           # 데이터 모델 (JSON 직렬화/역직렬화)
 ┃ ┣ 📜 user_profile.dart
 ┃ ┣ 📜 content_summary.dart
 ┃ ┗ 📜 game_scene.dart # AI 응답 및 연출용 데이터 모델
 ┣ 📂 providers/        # Riverpod 상태 관리 (Business Logic)
 ┃ ┣ 📜 user_provider.dart # 전역 재화 및 유저 상태 관리
 ┃ ┗ 📜 home_provider.dart # 홈 화면 콘텐츠 스트림 제공
 ┣ 📂 services/         # 서드파티 연동 및 매니저
 ┃ ┣ 📜 rating_manager.dart   # 로컬 별점 팝업 카운팅 로직
 ┃ ┣ 📜 purchase_manager.dart # 인앱 결제 영수증 검증
 ┃ ┗ 📜 ad_manager.dart       # 보상형 광고 재생
 ┣ 📂 screens/          # UI 화면 뷰 (View)
 ┃ ┣ 📜 auth_screen.dart
 ┃ ┣ 📜 home_screen.dart
 ┃ ┣ 📜 gameplay_screen.dart  # Stage Director (2D 연출 엔진) 적용
 ┃ ┗ 📜 ugc_creation_screen.dart # 3-Step AI 평가 로직
 ┗ 📜 main.dart         # 진입점, Firebase 초기화, 전역 Theme 설정

3. 핵심 비즈니스 로직 설계 사상
3.1. Firestore 읽기 비용(Read Cost) 최적화
문제: 모든 대화 세션과 콘텐츠를 Firestore snapshot으로 실시간 구독하면 트래픽 비용이 폭발함.
해결: 프론트엔드는 Firestore를 DB가 아닌 '캐시'로 취급함.
게임 세션 및 대화 기록은 백엔드 API (POST /game/next)를 통해서만 통신.
홈 화면 리스트(contents_public) 등 가벼운 메타데이터만 Firestore에서 읽어옴.
3.2. 어뷰징 방지 및 예외 처리 (device_id)
정책: 첫 계정에만 가입 보상(50코인 등) 및 UGC 창작 보상(100코인)을 지급.
구현: device_info_plus를 통해 ANDROID_ID / identifierForVendor를 추출하여 가입 시 백엔드에 전달.
예외(Fallback): 권한 거부 등으로 ID 추출 실패 시 "unknown_device" 문자열을 전송. 백엔드는 이를 수용하여 가입은 시켜주되 is_reward_eligible = false로 처리하여 보상만 차단하도록 안전망 구축.
4. 모듈별 구현 세부사항
4.1. 네트워크 통신 (ApiClient - Dio)
토큰 자동 주입: InterceptorsWrapper를 통해 매 요청마다 FirebaseAuth.instance.currentUser?.getIdToken()을 헤더(Authorization: Bearer)에 자동 주입.
글로벌 에러 핸들링:
402 (Payment Required): 코인/보석 부족 시 전역에서 캐치하여 상점 유도 팝업 트리거.
429 (Too Many Requests): UGC 재평가 1시간 쿨타임 및 광고 5회 한도 초과 시 처리.
4.2. 재화 상태 관리 (userProvider - Riverpod 2.0)
Notifier<UserState>를 사용하여 코인, 보석, 광고 시청 횟수, 보상 자격을 단일 진실 공급원(Single Source of Truth)으로 관리.
선차감 검증 로직: spendCoin(10) 호출 시, 프론트엔드 단에서 잔액을 먼저 검사. 부족하면 false를 반환하여 백엔드 API 요청 자체를 1차 차단함.
4.3. 2D 렌더링 엔진 (StageDirector - GameplayScreen)
AI 이미지 생성 비용(1보석)을 극적으로 절감하기 위해 고안된 프론트엔드의 핵심 기술.

원리: 배경 이미지 위에 배경이 투명한 캐릭터 PNG를 Stack으로 겹쳐 렌더링.
AI 지시어(Directives) 수용: 백엔드에서 {"mood": "angry", "position": "center"} JSON을 반환.
연출:
ColorFiltered: 캐릭터의 기분(우울, 화남 등)에 따라 색상 필터 동적 적용.
AnimatedContainer & Matrix4: angry 상태일 때 프론트 자체 엔진으로 캐릭터를 위아래로 흔드는(Shake) 애니메이션을 부여. (새 이미지 생성 안 함)
4.4. 로컬 상태 관리 (RatingManager)
요구사항: 게임 5턴+1분 경과 시 별점 팝업 노출 (이후 10턴마다 추가 노출, 최대 3회).
해결: 백엔드 DB 비용을 아끼기 위해 SharedPreferences를 활용. 앱을 강제 종료해도 기기에 턴 수(rating_turn_count)와 세션 시작 시간(rating_session_start)이 영구 저장되어 기획 의도 완벽 달성.
4.5. UGC 창작 스튜디오 통신 (3-Step)
POST /content: 세계관/캐릭터 정보 전송 (임시 저장 ID 반환)
POST /content/{id}/evaluate: AI 흥행 기대치 프롬프트 채점 (수 초 소요, 60점 통과 기준)
POST /content/{id}/publish: 통과된 콘텐츠를 정식 발행
5. 인앱 결제 및 광고 (Monetization)
보상형 광고 (AdManager): google_mobile_ads 연동. 광고를 끝까지 시청한 콜백(onUserEarnedReward)이 떨어지면, 백엔드(POST /auth/ad-watch)에 검증을 요청하여 20코인 획득.
인앱 결제 (PurchaseManager): in_app_purchase 연동. 스토어 결제 성공 시 발급받은 영수증 원문(serverVerificationData)을 백엔드(POST /credit/purchase)로 전송. 영수증 검증은 100% 백엔드가 수행하여 메모리 해킹을 방지.
6. 🚀 향후 작업 및 런칭 체크리스트
현재 코드는 프로덕션 레디(Production-Ready) 상태이나, 실제 앱 출시 전 아래 외부 설정값 교체가 필수적입니다.

API URL 교체: api_client.dart 내부의 baseUrl을 실제 Cloud Run 배포 도메인으로 변경.
Firebase 연결: 스토어 출시용 google-services.json (AOS) 및 GoogleService-Info.plist (iOS) 덮어쓰기.
광고 ID 교체: ad_manager.dart 내부의 테스트용 AdMob 단위 ID를 실제 발급받은 보상형 광고 ID로 교체.
인앱 상품 등록: Google Play Console과 App Store Connect에 코드 상의 ID(gem_6_5500 등)와 동일한 상품 등록 및 세금 정보 입력.
약관 링크 삽입: 앱 내 환경설정이나 가입 화면에 "AI 생성물 면책조항"이 포함된 이용약관 URL 추가.