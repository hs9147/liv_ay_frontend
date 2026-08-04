import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:flutter/widgets.dart';

import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../models/multi_instance.dart';
import '../models/game_scene.dart';
import 'user_provider.dart';

// ── Errors ────────────────────────────────────────────────────

enum MultiGameErrorType {
  insufficientCoin, // 402 또는 코인 부족
  dailyLimitReached, // 일일 플레이 한도 소진
  gameInactive,     // 400 + code == GAME_NOT_ACTIVE: 방/게임이 실제로 종료된 경우
  permissionDenied, // 403: 권한 없음 (조용히 무시)
  conflict,         // 409 또는 그 외 400: 메시지만 표시, 방 목록으로 이동하지 않음
  network,
}

class MultiGameError {
  final MultiGameErrorType type;
  final String message;
  final String? code;
  final Map<String, dynamic> params;

  const MultiGameError(this.type, this.message, {this.code, this.params = const {}});

  String localizedMessage(BuildContext context) {
    final c = code;
    if (c == null) return message;
    return AppLocalizations.of(context).errorMessageOrNull(c, params) ?? message;
  }
}

// ── State ─────────────────────────────────────────────────────

class MultiGameState {
  final MultiInstance? room;
  final bool isLoading;
  final MultiGameError? error;
  final bool isWaiting;        // sync 모드: 다른 파티원 제출 대기 중
  final GameScene? soloScene;  // 개인행동 중 별도 장면
  final String? warningMessage; // 안전 필터 경고 메시지
  final bool isSelectingCharacter;
  final bool isTogglingSolo;
  // 이번 행동을 쓰고 남은 일일 플레이 횟수. 코인 잔액과 같은 방식으로 들고
  // 있다가 다음 행동을 서버에 보내기 전에 막는다. null이면 아직 모르는
  // 상태라 사전 판단을 건너뛰고 서버 판정에 맡긴다.
  final int? dailyRemaining;

  const MultiGameState({
    this.room,
    this.isLoading = false,
    this.error,
    this.isWaiting = false,
    this.soloScene,
    this.warningMessage,
    this.isSelectingCharacter = false,
    this.isTogglingSolo = false,
    this.dailyRemaining,
  });

  MultiGameState copyWith({
    MultiInstance? Function()? room,
    bool? isLoading,
    MultiGameError? Function()? error,
    bool? isWaiting,
    GameScene? Function()? soloScene,
    String? Function()? warningMessage,
    bool? isSelectingCharacter,
    bool? isTogglingSolo,
    int? Function()? dailyRemaining,
  }) => MultiGameState(
    room: room != null ? room() : this.room,
    isLoading: isLoading ?? this.isLoading,
    error: error != null ? error() : this.error,
    isWaiting: isWaiting ?? this.isWaiting,
    soloScene: soloScene != null ? soloScene() : this.soloScene,
    warningMessage: warningMessage != null ? warningMessage() : this.warningMessage,
    isSelectingCharacter: isSelectingCharacter ?? this.isSelectingCharacter,
    isTogglingSolo: isTogglingSolo ?? this.isTogglingSolo,
    dailyRemaining:
        dailyRemaining != null ? dailyRemaining() : this.dailyRemaining,
  );

  Party? myParty(String uid) => room?.myParty(uid);
  String? myPartyId(String uid) => room?.myPartyId(uid);
}

// ── Notifier ──────────────────────────────────────────────────

class MultiGameNotifier extends Notifier<MultiGameState> {
  late final ApiClient _api;
  StreamSubscription<String>? _sseSub;
  http.Client? _sseClient;
  bool _disposed = false;
  // 잔액을 이미 반영한 씬 실패 알림 id (같은 알림 반복 적용 방지)
  String? _lastCoinSyncedErrorId;

  @override
  MultiGameState build() {
    _api = apiClient;
    ref.onDispose(() {
      _disposed = true;
      _sseSub?.cancel();
      _sseClient?.close();
    });
    return const MultiGameState();
  }

  String get _currentUid => FirebaseAuth.instance.currentUser?.uid ?? '';

  // ── 에러 분류 ────────────────────────────────────────────────

  MultiGameError _classifyError(Object e) {
    if (e is DioException && e.error is ApiException) {
      final api = e.error as ApiException;
      switch (api.statusCode) {
        case 402:
          return MultiGameError(MultiGameErrorType.insufficientCoin, api.message,
              code: api.code, params: api.params);
        case 403:
          return MultiGameError(MultiGameErrorType.permissionDenied, api.message,
              code: api.code, params: api.params);
        case 409:
          return MultiGameError(MultiGameErrorType.conflict, api.message,
              code: api.code, params: api.params);
        case 400:
          // GAME_NOT_ACTIVE(방/게임이 실제로 종료됨)만 방 목록으로 강제 이동시키고,
          // 그 외 400(파티/캐릭터 관련 등)은 메시지만 표시해 화면에 남긴다.
          if (api.code == 'GAME_NOT_ACTIVE') {
            return MultiGameError(MultiGameErrorType.gameInactive, api.message,
                code: api.code, params: api.params);
          }
          // 한도·예산 초과도 400이다. 아래 'coin' 문자열 추정에 걸리지 않도록
          // 코드로 먼저 가른다.
          if (api.code == 'DAILY_USAGE_LIMIT_EXCEEDED') {
            return MultiGameError(MultiGameErrorType.dailyLimitReached,
                api.message, code: api.code, params: api.params);
          }
          final isCoinError = api.message.toLowerCase().contains('coin');
          return MultiGameError(
            isCoinError ? MultiGameErrorType.insufficientCoin : MultiGameErrorType.conflict,
            api.message,
            code: api.code, params: api.params,
          );
        default:
          return MultiGameError(MultiGameErrorType.network, api.message,
              code: api.code, params: api.params);
      }
    }
    return MultiGameError(MultiGameErrorType.network, e.toString());
  }

  // ── Room 관리 ────────────────────────────────────────────────

  Future<String?> createRoom(Map<String, dynamic> config) async {
    state = state.copyWith(isLoading: true, error: () => null);
    try {
      final res = await _api.createRoom(config);
      final instanceId = res['instance_id'] as String;
      await _loadRoom(instanceId);
      _subscribeRoomStream(instanceId);
      return instanceId;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: () => _classifyError(e));
      return null;
    }
  }

  Future<bool> joinRoomByCode(String roomCode) async {
    state = state.copyWith(isLoading: true, error: () => null);
    try {
      final res = await _api.joinRoomByCode(roomCode);
      final instanceId = res['instance_id'] as String;
      await _loadRoom(instanceId);
      _subscribeRoomStream(instanceId);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: () => _classifyError(e));
      return false;
    }
  }

  Future<bool> joinRoomById(String instanceId) async {
    state = state.copyWith(isLoading: true, error: () => null);
    try {
      await _api.joinRoomById(instanceId);
      await _loadRoom(instanceId);
      _subscribeRoomStream(instanceId);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: () => _classifyError(e));
      return false;
    }
  }

  Future<void> startGame() async {
    final instanceId = state.room?.instanceId;
    if (instanceId == null) return;
    state = state.copyWith(isLoading: true, error: () => null);
    try {
      // 스트리밍으로 게임 시작
      final stream = _api.startMultiGameStream(instanceId);
      await for (final packet in stream) {
        final type = packet['type'] as String?;

        if (type == 'error') {
          throw Exception(packet['message']?.toString() ?? 'Unknown error');
        }

        if (type == 'complete') {
          // complete 패킷 수신 - SSE 스트림이 자동으로 상태 업데이트
          break;
        }
      }
      state = state.copyWith(isLoading: false);
    } catch (e) {
      debugPrint('MultiGame startGame error: $e');
      state = state.copyWith(isLoading: false, error: () => _classifyError(e));
      rethrow;
    }
  }

  // ── Party 관리 ────────────────────────────────────────────────

  Future<String?> createParty() async {
    final instanceId = state.room?.instanceId;
    if (instanceId == null) return null;
    try {
      final res = await _api.createParty(instanceId);
      return res['party_id'] as String?;
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
      return null;
    }
  }

  Future<void> toggleReady(String partyId) async {
    final instanceId = state.room?.instanceId;
    if (instanceId == null) return;
    try {
      await _api.toggleReady(instanceId, partyId);
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
    }
  }

  Future<bool> requestJoinParty(String partyId) async {
    final instanceId = state.room?.instanceId;
    if (instanceId == null) return false;
    try {
      await _api.requestJoinParty(instanceId, partyId);
      return true;
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
      return false;
    }
  }

  Future<bool> renameRoom(String name) async {
    final instanceId = state.room?.instanceId;
    if (instanceId == null) return false;
    try {
      await _api.renameRoom(instanceId, name);
      return true;
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
      return false;
    }
  }

  Future<bool> renameParty(String partyId, String name) async {
    final instanceId = state.room?.instanceId;
    if (instanceId == null) return false;
    try {
      await _api.renameParty(instanceId, partyId, name);
      return true;
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
      return false;
    }
  }

  /// 반환: 별점 요청 여부(should_show_rating).
  Future<bool> leaveParty() async {
    final instanceId = state.room?.instanceId;
    final partyId = state.myPartyId(_currentUid);
    if (instanceId == null || partyId == null) return false;
    try {
      final res = await _api.leaveParty(instanceId, partyId);
      return res['should_show_rating'] == true;
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
      return false;
    }
  }

  /// 반환: 별점 요청 여부(should_show_rating).
  Future<bool> endGame() async {
    final instanceId = state.room?.instanceId;
    if (instanceId == null) return false;
    try {
      final res = await _api.endMultiGame(instanceId);
      return res['should_show_rating'] == true;
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
      return false;
    }
  }

  Future<void> kickMember(String partyId, String targetUid) async {
    final instanceId = state.room?.instanceId;
    if (instanceId == null) return;
    try {
      await _api.kickFromParty(instanceId, partyId, targetUid);
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
    }
  }

  Future<void> toggleSolo() async {
    final instanceId = state.room?.instanceId;
    final partyId = state.myPartyId(_currentUid);
    if (instanceId == null || partyId == null) return;
    if (state.isTogglingSolo) return;

    state = state.copyWith(isTogglingSolo: true);
    try {
      final res = await _api.toggleSoloMode(instanceId, partyId);
      // 파티로 복귀하면 솔로 전용 씬은 더 이상 사용하지 않음
      if (res['status'] == 'active') {
        state = state.copyWith(soloScene: () => null);
      }
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
    } finally {
      state = state.copyWith(isTogglingSolo: false);
    }
  }

  Future<void> selectCharacter(String characterId) async {
    final instanceId = state.room?.instanceId;
    final partyId = state.myPartyId(_currentUid);
    if (instanceId == null || partyId == null) return;
    if (state.isSelectingCharacter) return;

    final previousRoom = state.room;
    _applyLocalCharacterSelection(partyId, _currentUid, characterId);
    state = state.copyWith(isSelectingCharacter: true);
    try {
      await _api.selectMultiCharacter(instanceId, partyId, characterId);
    } catch (e) {
      state = state.copyWith(
        room: () => previousRoom,
        error: () => _classifyError(e),
      );
    } finally {
      state = state.copyWith(isSelectingCharacter: false);
    }
  }

  void _applyLocalCharacterSelection(
      String partyId, String uid, String characterId) {
    final room = state.room;
    if (room == null) return;
    final party = room.parties[partyId];
    final member = party?.members[uid];
    if (party == null || member == null) return;

    final updatedMembers = Map<String, PartyMember>.from(party.members)
      ..[uid] = member.copyWith(characterId: () => characterId);
    final updatedParties = Map<String, Party>.from(room.parties)
      ..[partyId] = party.copyWith(members: updatedMembers);
    state = state.copyWith(room: () => room.copyWith(parties: updatedParties));
  }

  // ── 행동 제출 ─────────────────────────────────────────────────

  Future<bool> submitAction({int? choiceId, String? customText}) async {
    final room = state.room;
    final instanceId = room?.instanceId;
    final partyId = state.myPartyId(_currentUid);
    if (instanceId == null || partyId == null) return false;

    // 멀티는 코인 차감이 백그라운드라 제출 응답으로는 잔액 부족을 알 수 없다.
    // 로컬 잔액과 방이 내려준 단가로 먼저 판단하고, 서버 실제 값과 어긋나면
    // scene_error 알림에 실려 오는 잔액으로 다시 맞춘다.
    final cost = (customText != null && customText.isNotEmpty)
        ? room!.customTextCoinCost
        : room!.choiceCoinCost;
    final alreadySubmitted =
        room.parties[partyId]?.members[_currentUid]?.actionSubmitted ?? false;
    if (!alreadySubmitted && cost > 0 && ref.read(userProvider).coins < cost) {
      state = state.copyWith(
        isLoading: false,
        error: () => const MultiGameError(
          MultiGameErrorType.insufficientCoin,
          'INSUFFICIENT_COIN_BALANCE',
          code: 'INSUFFICIENT_COIN_BALANCE',
        ),
      );
      return false;
    }

    // 일일 한도도 로컬 값으로 먼저 막는다. 이미 제출한 턴을 고쳐 내는 것은
    // 서버가 파티 턴당 한 번만 소비하므로 한도를 다시 쓰지 않는다.
    final remaining = state.dailyRemaining;
    if (!alreadySubmitted && remaining != null && remaining <= 0) {
      state = state.copyWith(
        isLoading: false,
        error: () => const MultiGameError(
          MultiGameErrorType.dailyLimitReached,
          'DAILY_USAGE_LIMIT_EXCEEDED',
          code: 'DAILY_USAGE_LIMIT_EXCEEDED',
        ),
      );
      return false;
    }

    state = state.copyWith(isLoading: true, error: () => null);
    try {
      // 스트리밍으로 행동 제출
      Map<String, dynamic>? completeData;

      final stream = _api.submitMultiActionStream(
        instanceId,
        partyId,
        choiceId: choiceId,
        customText: customText,
      );

      await for (final packet in stream) {
        final type = packet['type'] as String?;

        if (type == 'error') {
          throw Exception(packet['message']?.toString() ?? 'Unknown error');
        }

        if (type == 'complete') {
          completeData = packet['data'] as Map<String, dynamic>?;
          break;
        }
      }

      if (completeData == null) {
        throw Exception('No complete data received');
      }

      final waiting = completeData['waiting'] as bool? ?? false;
      GameScene? newSoloScene;
      if (completeData['is_solo'] == true) {
        final rawDisplayScene = completeData['display_scene'] as Map<String, dynamic>?;
        if (rawDisplayScene != null) {
          try {
            newSoloScene = GameScene.fromJson(rawDisplayScene);
          } catch (_) {}
        }
      }
      final warning = completeData['warning_message'] as String?
          ?? newSoloScene?.warningMessage;

      // 솔로 턴은 요청 안에서 차감까지 끝나므로 응답 잔액을 그대로 반영한다.
      // 그 외에는 차감이 백그라운드로 진행되므로 표시 잔액을 먼저 줄여두고,
      // 실제 값은 Room SSE(display_scene / scene_error)가 도착하면 덮어쓴다.
      // 동기 모드는 파티 전원 제출 전까지 행동을 바꿔 다시 낼 수 있는데 서버는
      // 파티 턴당 한 번만 차감하므로, 이미 제출한 턴에는 다시 차감하지 않는다.
      final soloBalance = (completeData['coin_balance'] as num?)?.toInt();
      if (soloBalance != null) {
        ref.read(userProvider.notifier).syncBalance(soloBalance);
      } else if (cost > 0 && completeData['blocked'] != true && !alreadySubmitted) {
        ref.read(userProvider.notifier).adjustCoins(-cost);
      }

      final newRemaining = (completeData['daily_remaining'] as num?)?.toInt();
      state = state.copyWith(
        isLoading: false,
        isWaiting: waiting,
        soloScene: () => newSoloScene,
        warningMessage: () => warning,
        dailyRemaining: newRemaining != null ? () => newRemaining : null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: () => _classifyError(e));
      return false;
    }
  }

  Future<void> processTimeout() async {
    final instanceId = state.room?.instanceId;
    final partyId = state.myPartyId(_currentUid);
    if (instanceId == null || partyId == null) return;
    try {
      await _api.processMultiTimeout(instanceId, partyId);
    } catch (_) {}
  }

  // ── 투표 ─────────────────────────────────────────────────────

  Future<void> proposeExpel(String targetUid) async {
    final instanceId = state.room?.instanceId;
    final partyId = state.myPartyId(_currentUid);
    if (instanceId == null || partyId == null) return;
    try {
      await _api.proposeExpel(instanceId, partyId, targetUid);
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
    }
  }

  Future<void> respondToVote(String voteId, String response) async {
    final instanceId = state.room?.instanceId;
    final partyId = state.myPartyId(_currentUid);
    if (instanceId == null || partyId == null) return;
    try {
      await _api.respondToVote(instanceId, partyId, voteId, response);
    } catch (e) {
      state = state.copyWith(error: () => _classifyError(e));
    }
  }

  // ── SSE 스트림 ────────────────────────────────────────────────

  void _subscribeRoomStream(String instanceId) {
    _cancelSse();
    _listenSse(instanceId);
  }

  void _listenSse(String instanceId, {bool forceTokenRefresh = false}) async {
    // 재연결 진입 시 이전 구독/클라이언트를 정리해 누수를 방지한다.
    _cancelSse();
    final url = _api.roomStreamUrl(instanceId);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    String? token;
    try {
      // 재연결마다 강제 갱신하면 매번 네트워크 왕복이 발생하므로 기본은 캐시된 토큰을 쓰고,
      // 인증 실패(401)로 재연결하는 경우에만 강제 갱신한다.
      token = await user.getIdToken(forceTokenRefresh);
    } catch (e) {
      debugPrint('SSE token refresh failed: $e');
      Future.delayed(const Duration(seconds: 5), () {
        if (!_disposed) _listenSse(instanceId);
      });
      return;
    }

    _sseClient = http.Client();

    final request = http.Request('GET', Uri.parse(url));
    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Accept'] = 'text/event-stream';
    request.headers['Cache-Control'] = 'no-cache';

    try {
      final response = await _sseClient!.send(request);
      if (response.statusCode != 200) {
        debugPrint('SSE HTTP ${response.statusCode}');
        if (response.statusCode == 404 || response.statusCode == 410) return;
        final needsFreshToken = response.statusCode == 401;
        Future.delayed(const Duration(seconds: 5), () {
          if (!_disposed) _listenSse(instanceId, forceTokenRefresh: needsFreshToken);
        });
        return;
      }

      String buffer = '';

      _sseSub = response.stream
          .transform(const Utf8Decoder())
          .listen(
        (chunk) {
          buffer += chunk;
          while (buffer.contains('\n\n')) {
            final idx = buffer.indexOf('\n\n');
            final block = buffer.substring(0, idx).trim();
            buffer = buffer.substring(idx + 2);
            // SSE comment lines (keepalive) 무시
            if (block.isEmpty || block.startsWith(':')) continue;
            for (final line in block.split('\n')) {
              if (line.startsWith('data: ')) {
                final jsonStr = line.substring(6).trim();
                if (jsonStr.isEmpty) continue;
                try {
                  final data = jsonDecode(jsonStr) as Map<String, dynamic>;
                  final room = _mergeScenesDuringProcessing(
                    MultiInstance.fromJson(data),
                  );
                  final myPartyId = room.myPartyId(_currentUid);
                  final party = myPartyId != null ? room.parties[myPartyId] : null;
                  final partyScene = party?.displayScene;
                  _syncCoinBalance(room, party);
                  state = state.copyWith(
                    room: () => room,
                    isLoading: false,
                    isWaiting: _shouldKeepWaiting(room),
                    warningMessage: partyScene?.warningMessage != null
                        ? () => partyScene!.warningMessage
                        : null,
                  );
                } catch (e) {
                  debugPrint('SSE parse error: $e');
                }
              }
            }
          }
        },
        onError: (e) {
          debugPrint('SSE error: $e');
          Future.delayed(const Duration(seconds: 5), () {
            if (!_disposed) _listenSse(instanceId);
          });
        },
        onDone: () {
          if (_disposed) return;
          if (state.room?.status == InstanceStatus.ended) return;
          Future.delayed(const Duration(seconds: 3), () {
            if (!_disposed) _listenSse(instanceId);
          });
        },
      );
    } catch (e) {
      debugPrint('SSE connection failed: $e');
      Future.delayed(const Duration(seconds: 5), () {
        if (!_disposed) _listenSse(instanceId);
      });
    }
  }

  /// 멀티는 코인 차감/환불이 백그라운드라 이 스트림이 유일한 잔액 동기화 경로다.
  /// - 씬 생성 실패: display_scene이 갱신되지 않으므로 실패 알림에 실려 온 잔액을 쓴다.
  ///   같은 알림이 이후 스냅샷마다 반복해서 실려 오므로 새 알림일 때만 반영한다.
  /// - 처리 중(processing): _mergeScenesDuringProcessing이 직전 씬을 유지하므로
  ///   그 씬의 잔액은 차감 전 값이다. 낙관적 차감을 되돌리지 않도록 건너뛴다.
  void _syncCoinBalance(MultiInstance room, Party? party) {
    final errorId = room.errorNotificationId;
    final errorBalance = room.errorNotificationCoinBalance;
    if (errorId != null && errorId != _lastCoinSyncedErrorId) {
      _lastCoinSyncedErrorId = errorId;
      if (errorBalance != null) {
        ref.read(userProvider.notifier).syncBalance(errorBalance);
        return;
      }
    }
    if (party?.displaySceneStatus == 'processing') return;
    final sceneBalance = party?.displayScene?.coinBalance ?? 0;
    if (sceneBalance > 0) {
      ref.read(userProvider.notifier).syncBalance(sceneBalance);
    }
  }

  bool _shouldKeepWaiting(MultiInstance room) {
    final partyId = room.myPartyId(_currentUid);
    if (partyId == null) return false;
    final party = room.parties[partyId];
    if (party == null) return false;
    final me = party.members[_currentUid];
    // 내가 제출하지 않았으면 대기 불필요
    if (me?.actionSubmitted != true) return false;
    // 씬 상태가 없거나 준비 완료면 대기 해제
    final sceneStatus = party.displaySceneStatus;
    if (sceneStatus == null || sceneStatus == 'ready') return false;
    // 비동기 모드: 내 씬 처리 중이면 대기
    if (room.gameMode == 'async') {
      return sceneStatus == 'processing';
    }
    // 동기 모드: 씬 처리 중이면 대기 유지
    return sceneStatus == 'processing';
  }

  void _cancelSse() {
    _sseSub?.cancel();
    _sseSub = null;
    _sseClient?.close();
    _sseClient = null;
  }

  /// processing 중인 파티의 displayScene을 이전 상태에서 유지한다.
  MultiInstance _mergeScenesDuringProcessing(MultiInstance incoming) {
    final prev = state.room;
    if (prev == null) return incoming;
    final merged = <String, Party>{};
    bool changed = false;
    for (final entry in incoming.parties.entries) {
      final newParty = entry.value;
      final oldParty = prev.parties[entry.key];
      if (newParty.displaySceneStatus == 'processing' &&
          newParty.displayScene == null &&
          oldParty?.displayScene != null) {
        merged[entry.key] = newParty.copyWith(
          displayScene: () => oldParty!.displayScene,
        );
        changed = true;
      } else {
        merged[entry.key] = newParty;
      }
    }
    return changed ? incoming.copyWith(parties: merged) : incoming;
  }

  // ── 내부 헬퍼 ─────────────────────────────────────────────────

  Future<void> _loadRoom(String instanceId) async {
    final data = await _api.getRoom(instanceId);
    final room = MultiInstance.fromJson(data);
    // 게임 시작·이어하기(방 진입) 시점의 기준 잔액. 이후 턴은 로컬에서 차감하고
    // display_scene으로 오는 서버 값으로 맞춘다.
    final balance = (data['coin_balance'] as num?)?.toInt();
    if (balance != null) {
      ref.read(userProvider.notifier).syncBalance(balance);
    }
    // 방 진입 시점의 기준 잔여 횟수. 이후 갱신은 행동 제출 응답이 실어 온다.
    final remaining = (data['daily_remaining'] as num?)?.toInt();
    state = state.copyWith(
      room: () => room,
      isLoading: false,
      dailyRemaining: remaining != null ? () => remaining : null,
    );
    await _refreshSoloSceneIfNeeded(instanceId, room);
  }

  /// 재입장 시 내가 솔로 상태라면 마지막 솔로 씬을 별도로 조회한다.
  /// (solo_scenes/{uid}는 Room SSE/REST 본문에 포함되지 않음)
  Future<void> _refreshSoloSceneIfNeeded(
      String instanceId, MultiInstance room) async {
    final party = room.myParty(_currentUid);
    final myStatus = party?.members[_currentUid]?.status;
    if (myStatus != MemberStatus.solo) return;
    try {
      final data = await _api.getSoloScene(instanceId);
      final rawScene = data['display_scene'] as Map<String, dynamic>? ??
          data['scene'] as Map<String, dynamic>?;
      if (rawScene == null) return;
      final scene = GameScene.fromJson(rawScene);
      state = state.copyWith(soloScene: () => scene);
    } catch (e) {
      debugPrint('solo scene fetch failed: $e');
    }
  }

  void clearError() => state = state.copyWith(error: () => null);
  void clearWarning() => state = state.copyWith(warningMessage: () => null);

  /// 방에서 나간다. 백엔드에 통지 후 로컬 상태를 초기화한다.
  /// (백엔드는 남은 참가자가 없으면 방을 삭제한다.)
  Future<void> leaveRoom() async {
    final instanceId = state.room?.instanceId;
    _cancelSse();
    state = const MultiGameState();
    if (instanceId != null) {
      try {
        await _api.leaveRoom(instanceId);
      } catch (_) {}
    }
  }

  void reset() {
    _cancelSse();
    state = const MultiGameState();
  }

}

// ── Provider ──────────────────────────────────────────────────

final multiGameProvider =
    NotifierProvider<MultiGameNotifier, MultiGameState>(
  MultiGameNotifier.new,
);
