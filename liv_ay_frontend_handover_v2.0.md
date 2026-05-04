📘 Liv-ay (라이브에이) 프론트엔드 인수인계서 (v2.0)
최종 업데이트: 2026년 5월
문서 목적: 프론트엔드(Flutter) 아키텍처 개편 내역, 핵심 설계 철학 및 유지보수 가이드라인 전달

1. 프로젝트 개요 및 기술 스택
Liv-ay는 유저의 입력에 따라 AI가 대화와 이미지를 생성하는 비주얼 노벨 플랫폼입니다.
AI API 호출 비용과 재화(코인/보석) 관리가 핵심이므로, **"보안과 비용 통제"**에 극도로 최적화된 아키텍처를 가지고 있습니다.

Framework: Flutter 3.22+
State Management: Riverpod (StreamProvider, FutureProvider 활용)
Network: Dio (커스텀 인터셉터, 401/402/429 중앙 제어)
Backend / BaaS: FastAPI(Cloud Run) + Firebase (Auth, Firestore 읽기 전용)
Monetization: in_app_purchase (인앱결제), google_mobile_ads (보상형 광고)
🚨 2. 핵심 설계 철학 (반드시 숙지)
본 프로젝트는 초기에 클라이언트 주도형이었으나, **어뷰징 방지 및 서버 DB 비용 최적화를 위해 "100% 서버 통제형(Server-Driven) 구조"**로 전면 개편되었습니다.

클라이언트는 "바보(View)"입니다.
프론트엔드 메모리에서 코인을 차감하거나 턴(Turn) 수를 계산하지 않습니다.
모든 유저 행동은 API 호출(POST) 트리거일 뿐이며, 화면 렌더링은 Firestore Stream과 API 응답에 전적으로 의존합니다.
Firestore는 "읽기 전용(Read-Only)"입니다.
Flutter에서 Firestore로 write, update, delete를 절대 수행하지 마세요. (보안 룰로 차단됨)
"비용 방어"가 최우선입니다.
무의미한 Firestore 실시간 구독(Stream)은 DB 읽기 요금 폭탄을 유발합니다. 백그라운드 전환 시 반드시 Stream을 Pause 해야 합니다.
3. 핵심 디렉토리 및 로직 안내
📂 lib/core/api_client.dart (네트워크 및 예외 처리 심장부)
토큰 관리: 매 요청마다 Firebase Auth의 캐시된 토큰을 Header에 주입합니다. (getIdToken(true)를 매번 쓰지 마세요. Firebase 할당량 초과 원인이 됩니다.)
401 재시도: 토큰 만료 시 자동으로 getIdToken(true)로 갱신 후 원래 API를 재요청(Retry)합니다.
비즈니스 에러 맵핑: 402(재화 부족), 429(한도 초과) 응답을 ApiException으로 감싸서 UI 단으로 던집니다. UI는 이를 캐치해 상점 팝업 등을 띄웁니다.
📂 lib/screens/gameplay_screen.dart (게임 플레이 및 최적화 코어)
이 화면은 우리 앱에서 가장 복잡하고 중요한 2가지 기술이 적용되어 있습니다. 수정 시 주의하세요.

낙관적 UI (Optimistic UI): Firestore 동기화 속도(지연)를 극복하기 위해, API 응답 JSON으로 먼저 화면을 그립니다(_optimisticScene). 이후 Firestore DB가 갱신되면 임시 뷰를 날리고 DB 데이터를 사용합니다.
생명주기(Lifecycle) 기반 요금 방어: WidgetsBindingObserver를 통해 앱이 백그라운드로 내려가면 _sessionSub?.pause()를 호출하여 Firestore 요금 누수를 완벽히 차단합니다.
📂 lib/providers/user_provider.dart (재화 표시)
과거의 클라이언트 상태 저장 코드는 모두 폐기되었습니다.
현재는 오직 FirebaseFirestore.instance.collection('users').doc(uid).snapshots()를 구독하는 StreamProvider만 존재합니다. 잔액 동기화는 100% 서버가 책임집니다.
📂 lib/widgets/rating_stars.dart (평가 팝업)
로컬 스토리지(SharedPreferences)를 이용한 턴 수 체크 로직은 제거되었습니다.
API(POST /game/next) 응답에 should_show_rating: true 플래그가 내려올 때만 팝업을 띄우며, 409(중복 평가) 에러 수신 시 성공과 동일하게 팝업을 조용히 닫습니다.
❌ 4. 절대 금지 사항 (Anti-Patterns)
유지보수 중 다음의 코드를 작성하면 즉시 어뷰징에 뚫리거나 요금 폭탄을 맞게 됩니다.

클라이언트 재화 계산 절대 금지
❌ userCoins -= 10;
✅ apiClient.nextTurn() 호출 후 서버가 잔액을 차감하고 Firestore를 업데이트할 때까지 기다리세요.
로컬 스토리지를 로직에 활용 금지
❌ prefs.setInt('turn_count', turn + 1);
✅ 유저의 상태 추적은 모두 백엔드의 몫입니다.
필요 없는 Stream 방치 금지
❌ StreamBuilder를 남용하여 생명주기를 벗어난 구독 유지
✅ gameplay_screen.dart처럼 StreamSubscription을 수동으로 통제하고, dispose() 시 반드시 cancel() 하세요.
홈 화면 쿼리 변경 시 주의
is_published, is_featured, featured_until 등을 엮어쓰는 홈 화면 쿼리는 **Firestore 복합 색인(Composite Index)**이 필수입니다. 쿼리 조건을 추가/변경할 경우 Firebase Console에서 색인도 함께 업데이트해야 앱이 터지지 않습니다.
🚀 5. 런칭 전 필수 확인 체크리스트
본 코드는 프로덕션 레디(Production-Ready) 상태이나, 환경 설정 교체가 필요합니다.

[ ] API URL 교체: api_client.dart 내부의 baseUrl을 실제 Cloud Run 배포 도메인으로 변경.
[ ] 인앱 결제(IAP) 상품 등록: Google Play Console과 App Store Connect에 코드 상의 ID(gem_6_5500 등)와 동일하게 상품 및 가격 등록.
[ ] 광고 단위 ID 교체: ad_manager.dart 내부의 테스트용 AdMob 단위 ID를 실제 발급받은 보상형 광고 ID로 교체.
[ ] Firebase 키 파일 세팅: google-services.json (Android) 및 GoogleService-Info.plist (iOS) 실환경 파일 덮어쓰기.

(이 문서는 Liv-ay 프론트엔드의 헌법과 같습니다. 아키텍처를 변경해야 할 이슈가 발생하면, 반드시 백엔드 리드 및 기획/운영팀과 '어뷰징 및 DB 비용'에 대한 사전 검토를 거치시기 바랍니다.)