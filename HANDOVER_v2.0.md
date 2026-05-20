# Liv-ay 프론트엔드 핸드오버 문서 — v2.0

> **브랜치:** `claude/multiplayer-v2-party-system-n3wAZ`
> **작성일:** 2026-05-20
> **커버 범위:** v2.0 멀티플레이 Room/Party 시스템

---

## v2.0 — 멀티플레이 파티 시스템

### 아키텍처 원칙

- **Firestore 직접 접근 없음** — 모든 데이터는 백엔드 REST API를 통해서만 읽고 씀.
- **실시간 업데이트**: `GET /api/v1/multi/room/{id}/stream` SSE 스트림 구독.
- **상태 관리**: `multiGameProvider` (Riverpod `StateNotifierProvider`).

---

## 신규 파일

### 모델

| 파일 | 내용 |
|------|------|
| `lib/models/multi_instance.dart` | `MultiInstance`, `Party`, `PartyMember`, `TimerState`, `PartyVote`, `RoomPlayer` |
| `lib/models/chat_message.dart` | `ChatMessage` (type: party / dm / system) |

### 화면

| 파일 | 내용 |
|------|------|
| `lib/screens/multi_lobby_screen.dart` | 로비: 방 생성/입장, 파티 목록, 캐릭터 선택, 게임 시작 |
| `lib/screens/multi_gameplay_screen.dart` | 게임플레이: 씬 표시, 행동 입력, 타이머, 투표 팝업, 채팅 |

### 위젯

| 파일 | 내용 |
|------|------|
| `lib/widgets/party_status_bar.dart` | 파티 멤버 아바타 + 상태 아이콘 (active/solo/waiting/ai) |
| `lib/widgets/turn_timer_widget.dart` | 남은 시간 LinearProgressIndicator |
| `lib/widgets/vote_dialog.dart` | 방출/합류 투표 다이얼로그 |
| `lib/widgets/party_chat_panel.dart` | 파티 채팅 + 1:1 DM 탭 패널 |

### 프로바이더

| 파일 | 내용 |
|------|------|
| `lib/providers/multi_game_provider.dart` | SSE 구독 기반 `MultiGameNotifier` |

### 수정 파일

| 파일 | 변경 내용 |
|------|----------|
| `lib/core/api_client.dart` | 멀티플레이 API 메서드 전체 추가 |
| `pubspec.yaml` | `http: ^1.2.2` 추가 |

---

## 모델 구조 (`lib/models/multi_instance.dart`)

```dart
class MultiInstance {
  final String instanceId, roomCode, contentId, hostUid;
  final InstanceStatus status;
  final String gameMode;           // sync | async
  final int turnTimeLimit;         // 0 = 제한 없음
  final int maxPlayers;            // Room 최대 인원 (1-10)
  final int partySizeLimit;        // 파티당 최대 인원 (1-5)
  final bool allowLateJoin, allowPartyChange;
  final Map<String, RoomPlayer> roomPlayers;  // 전체 참가자
  final Map<String, Party> parties;           // 파티들

  Party? myParty(String uid) => ...;
  String? myPartyId(String uid) => roomPlayers[uid]?.partyId;
  bool isHost(String uid) => hostUid == uid;
}

class Party {
  final String partyId, status;
  final int turnCount;
  final GameScene? currentScene;
  final String? currentSceneStatus;  // ready | processing | error
  final TimerState timerState;
  final Map<String, PartyMember> members;
  final Map<String, PartyVote> activeVotes;

  // pendingVote: activeVotes에서 status == pending인 첫 번째 투표
  PartyVote? get pendingVote => ...;
}

class TimerState {
  final bool isPaused;
  final DateTime? turnStartedAt;
  final double elapsedBeforePause;

  double elapsed() {
    if (isPaused || turnStartedAt == null) return elapsedBeforePause;
    return elapsedBeforePause +
        DateTime.now().difference(turnStartedAt!).inMilliseconds / 1000.0;
  }
}
```

---

## 프로바이더 (`lib/providers/multi_game_provider.dart`)

```dart
class MultiGameState {
  final MultiInstance? room;   // Room 전체 상태
  final bool isLoading;
  final String? error;
  final bool isWaiting;        // sync 모드: 파티원 대기 중
  final GameScene? soloScene;  // 개인행동 시 별도 씬
}

class MultiGameNotifier extends StateNotifier<MultiGameState> {
  bool _disposed = false;
  StreamSubscription<String>? _sseSub;
  http.Client? _sseClient;

  // SSE 구독: GET /multi/room/{id}/stream
  // Firebase ID 토큰을 Authorization 헤더로 전달
  // 이벤트: data: {MultiInstance JSON}\n\n
  // 에러/완료 시: 5초/3초 후 재연결 (disposed 체크)
  void _listenSse(String instanceId) async { ... }
}
```

**주요 메서드:**

| 메서드 | 설명 |
|--------|------|
| `createRoom(config)` | 방 생성 후 SSE 구독 시작 |
| `joinRoomByCode(roomCode)` | 코드로 입장 후 SSE 구독 시작 |
| `joinRoomById(instanceId)` | ID로 입장 후 SSE 구독 시작 |
| `startGame()` | 게임 시작 (호스트 전용) |
| `createParty()` | 새 파티 생성 |
| `requestJoinParty(partyId)` | 파티 합류 신청 |
| `submitAction({choiceId, customText})` | 행동 제출 |
| `processTimeout()` | 타임아웃 처리 |
| `respondToVote(voteId, response)` | 투표 응답 |

---

## 화면 흐름

### 멀티 로비 (`multi_lobby_screen.dart`)

```
진입 조건: instanceId 파라미터 또는 신규 방 생성
상태 소스: multiGameProvider (SSE 실시간)

[Room 현황]
  - roomPlayers: 파티 소속/미소속 구분 표시
  - 룸 코드 표시 + 복사 버튼

[파티 패널]
  - 파티별 멤버 목록
  - 버튼: 새 파티 생성 / 기존 파티 합류 신청
  - character_selection="player": 캐릭터 선택 드롭다운

[호스트 전용]
  - 게임 시작 버튼 (모든 파티원 character_id 설정 완료 시 활성화)
```

### 게임플레이 (`multi_gameplay_screen.dart`)

```
상단: PartyStatusBar (파티 멤버 상태)
      TurnTimerWidget (turn_time_limit > 0인 경우)
중앙: 씬 표시 (party.currentScene 또는 soloScene)
      processing 중: "세계의 변화를 감지합니다..." + 스피너
하단: 행동 입력 (선택지 버튼 + 커스텀 텍스트)
      대기 중: "파티원을 기다리는 중..."
우측: 채팅 FAB → PartyChatPanel 슬라이드인

투표 팝업: ref.listen에서 pendingVote 변경 감지 → VoteDialog 표시
타이머:   ref.listen에서 turnCount 변경 감지 → _startTimeoutTimer() 호출
          (build() 내 호출 금지 — 리빌드마다 초기화되는 버그 방지)
```

**타이머 구현 패턴:**

```dart
int _lastTurnCount = -1;

// ref.listen 콜백 안에서만 호출
if (timeLimitSec > 0 && p.turnCount != _lastTurnCount) {
  _lastTurnCount = p.turnCount;
  _startTimeoutTimer(p, timeLimitSec);
}
```

---

## API 클라이언트 추가 메서드 (`lib/core/api_client.dart`)

```dart
// Room
Future<Map<String,dynamic>> createRoom(Map<String,dynamic> config)
Future<Map<String,dynamic>> getRoom(String instanceId)
Future<List<dynamic>> getRoomsByContent(String contentId)
Future<Map<String,dynamic>> joinRoomByCode(String roomCode)
Future<Map<String,dynamic>> joinRoomById(String instanceId)
Future<void> startMultiGame(String instanceId)
String roomStreamUrl(String instanceId)  // SSE URL 반환

// Party
Future<Map<String,dynamic>> createParty(String instanceId)
Future<Map<String,dynamic>> requestJoinParty(String instanceId, String partyId)
Future<void> leaveParty(String instanceId, String partyId)
Future<void> toggleSoloMode(String instanceId, String partyId)
Future<void> selectMultiCharacter(String instanceId, String partyId, String characterId)

// Vote
Future<void> proposeExpel(String instanceId, String partyId, String targetUid)
Future<void> respondToVote(String instanceId, String partyId, String voteId, String response)

// Game
Future<Map<String,dynamic>> submitMultiAction(String instanceId, String partyId, {int? choiceId, String? customText})
Future<void> processMultiTimeout(String instanceId, String partyId)

// Chat
Future<Map<String,dynamic>> sendPartyChat(String instanceId, String partyId, String content)
Future<List<dynamic>> getPartyChat(String instanceId, String partyId, {String? beforeId})
Future<Map<String,dynamic>> sendDm(String instanceId, String targetUid, String content)
Future<List<dynamic>> getDm(String instanceId, String targetUid, {String? beforeId})
```

---

## 주의사항

- `Party.pendingVote`는 `activeVotes`에서 `status == "pending"`인 첫 번째 항목. 다중 동시 투표가 있을 경우 하나씩 처리됨.
- `currentSceneStatus == "processing"` 동안은 행동 입력 UI 숨김.
- `soloScene != null`이면 공유 씬 대신 soloScene 표시.
- SSE 재연결은 `_disposed` 플래그로 제어 (dispose 후 재연결 방지).
