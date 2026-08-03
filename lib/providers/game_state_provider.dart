import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/game_scene.dart';
import 'user_provider.dart';
import '../services/audio_manager.dart';

// ── Error types ────────────────────────────────────────────────────────────────────

enum GameErrorType {
  insufficientCoin,
  insufficientGem,
  rateLimit,
  network,
  firstPolicyRejected, // 선착순 정책 — 다른 플레이어가 먼저 제출
  dailyLimitReached, // 일일 플레이 한도 소진
}

// ── Immutable state ───────────────────────────────────────────────────────────

class GameState {
  final String sessionId;
  final String contentId;
  final GameScene? currentScene;
  final bool isProcessing;
  final bool isPostProcessing; // AI 생성 완료 후 후처리(저장) 진행 중
  final bool isEndingGame;
  final Map<String, String> charIdToName;
  final Map<String, String> eventIdToName;
  final String? protagonistCharId;
  final Set<String> knownCharIds; // 지금까지 장면에 등장한 캐릭터 ID (주소록용)
  final Map<String, dynamic> debugState;
  final bool shouldShowRating;
  final GameErrorType? fatalError;
  // 스트리밍 중간 상태 (분할 호출 구성요소별 점진 표시용)
  // NOTE: 현재 미사용. 향후 분할 호출 개선 시 사용 예정.
  final String? streamingSituation;
  final String? streamingOutcome;
  final List<dynamic>? streamingDialogue;
  final List<dynamic>? streamingChoices;
  // 멀티플레이어 전용
  final bool isWaiting; // 다른 플레이어의 제출 대기 중
  final List<String> actionQueue; // 제출 완료된 플레이어 uid 목록
  final String? warningMessage; // 안전 필터 경고 메시지
  final bool isFreePlay;
  final bool isGameClear;
  final String? endingStory;

  const GameState({
    this.sessionId = '',
    this.contentId = '',
    this.currentScene,
    this.isProcessing = false,
    this.isPostProcessing = false,
    this.isEndingGame = false,
    this.charIdToName = const {},
    this.eventIdToName = const {},
    this.protagonistCharId,
    this.knownCharIds = const {},
    this.streamingSituation,
    this.streamingOutcome,
    this.streamingDialogue,
    this.streamingChoices,
    this.debugState = const {},
    this.shouldShowRating = false,
    this.fatalError,
    this.isWaiting = false,
    this.actionQueue = const [],
    this.warningMessage,
    this.isFreePlay = false,
    this.isGameClear = false,
    this.endingStory,
  });

  GameState copyWith({
    String? sessionId,
    String? contentId,
    GameScene? Function()? currentScene,
    bool? isProcessing,
    bool? isPostProcessing,
    bool? isEndingGame,
    Map<String, String>? charIdToName,
    Map<String, String>? eventIdToName,
    String? Function()? protagonistCharId,
    Set<String>? knownCharIds,
    Map<String, dynamic>? debugState,
    bool? shouldShowRating,
    GameErrorType? Function()? fatalError,
    String? Function()? streamingSituation,
    String? Function()? streamingOutcome,
    List<dynamic>? Function()? streamingDialogue,
    List<dynamic>? Function()? streamingChoices,
    bool? isWaiting,
    List<String>? actionQueue,
    String? Function()? warningMessage,
    bool? isFreePlay,
    bool? isGameClear,
    String? Function()? endingStory,
  }) {
    return GameState(
      sessionId: sessionId ?? this.sessionId,
      contentId: contentId ?? this.contentId,
      currentScene: currentScene != null ? currentScene() : this.currentScene,
      isProcessing: isProcessing ?? this.isProcessing,
      isPostProcessing: isPostProcessing ?? this.isPostProcessing,
      isEndingGame: isEndingGame ?? this.isEndingGame,
      charIdToName: charIdToName ?? this.charIdToName,
      eventIdToName: eventIdToName ?? this.eventIdToName,
      protagonistCharId: protagonistCharId != null ? protagonistCharId() : this.protagonistCharId,
      knownCharIds: knownCharIds ?? this.knownCharIds,
      debugState: debugState ?? this.debugState,
      shouldShowRating: shouldShowRating ?? this.shouldShowRating,
      fatalError: fatalError != null ? fatalError() : this.fatalError,
      streamingSituation: streamingSituation != null ? streamingSituation() : this.streamingSituation,
      streamingOutcome: streamingOutcome != null ? streamingOutcome() : this.streamingOutcome,
      streamingDialogue: streamingDialogue != null ? streamingDialogue() : this.streamingDialogue,
      streamingChoices: streamingChoices != null ? streamingChoices() : this.streamingChoices,
      isWaiting: isWaiting ?? this.isWaiting,
      actionQueue: actionQueue ?? this.actionQueue,
      warningMessage: warningMessage != null ? warningMessage() : this.warningMessage,
      isFreePlay: isFreePlay ?? this.isFreePlay,
      isGameClear: isGameClear ?? this.isGameClear,
      endingStory: endingStory != null ? endingStory() : this.endingStory,
    );
  }
}

// ── Notifier ────────────────────────────────────────────────────────────────────────

class GameStateNotifier extends Notifier<GameState> {
  @override
  GameState build() => const GameState();

  /// 장면에 등장한 캐릭터 ID를 기존 주소록 집합에 누적.
  Set<String> _mergeKnownChars(GameScene? scene, Set<String> existing) {
    if (scene == null || scene.charactersOnScene.isEmpty) return existing;
    final merged = {...existing};
    for (final c in scene.charactersOnScene) {
      if (c.characterId.isNotEmpty) merged.add(c.characterId);
    }
    return merged;
  }

  /// Widget props에서 초기 상태 설정. initState()에서 호출.
  void initFromWidgetProps(
    String sessionId,
    String contentId,
    Map<String, dynamic>? initialScene,
  ) {
    final scene = initialScene != null
        ? GameScene.fromJson(Map<String, dynamic>.from(initialScene))
        : null;
    final debugState = Map<String, dynamic>.from(
      initialScene?['debug'] as Map? ?? {},
    );
    if (initialScene?['char_states'] != null) {
      debugState['char_states'] = initialScene!['char_states'];
    }
    if (initialScene?['bgm_hint'] != null) debugState['bgm_hint'] = initialScene!['bgm_hint'];
    if (initialScene?['sfx_hints'] != null) debugState['sfx_hints'] = initialScene!['sfx_hints'];
    if (initialScene?['tts_configs'] != null) debugState['tts_configs'] = initialScene!['tts_configs'];
    final warning = initialScene?['warning_message'] as String?;
    state = GameState(
      sessionId: sessionId,
      contentId: contentId,
      currentScene: scene,
      knownCharIds: _mergeKnownChars(scene, const {}),
      debugState: debugState,
      warningMessage: warning,
      isFreePlay: initialScene?['free_play'] == true,
      isGameClear: initialScene?['game_clear'] == true,
    );
    // 게임 시작 시점의 기준 잔액. 화면의 ref.listen은 첫 build 이후에야 붙는데
    // 이 호출은 initState에서 먼저 일어나므로, 여기서 직접 반영해야 놓치지 않는다.
    final balance = (initialScene?['coin_balance'] as num?)?.toInt();
    if (balance != null) {
      ref.read(userProvider.notifier).syncBalance(balance);
    }
    if (initialScene != null) _handleAudio(initialScene);
  }

  /// 선택지 탭 또는 커스텀 텍스트 제출을 서버에 전달 (REST API).
  Future<void> applyAction({int? choiceId, String? customText}) async {
    if (state.isProcessing) return;

    // 멀티와 동일하게 로컬 잔액으로 먼저 판단한다. 서버 실제 값과 어긋나면
    // 402가 돌아와 insufficientCoin으로 처리된다.
    // 인자 없는 호출(이어하기)은 서버도 현재 씬만 재반환하므로 과금이 없다.
    final isCustom = customText != null && customText.isNotEmpty;
    final currentScene = state.currentScene;
    final isAction = isCustom || choiceId != null;
    final int cost;
    if (!isAction) {
      cost = 0;
    } else {
      cost = isCustom
          ? (currentScene?.customTextCoinCost ?? 0)
          : (currentScene?.choiceCoinCost ?? 0);
    }
    state = state.copyWith(
      isProcessing: true,
      fatalError: () => null,
      shouldShowRating: false,
    );

    // 잔액 부족 판정은 fatalError를 비운 뒤에 세운다. 화면 리스너가 직전 값과
    // 다를 때만 반응하므로, 먼저 비우지 않으면 연속 시도에서 무시된다.
    if (cost > 0 && ref.read(userProvider).coins < cost) {
      state = state.copyWith(
        isProcessing: false,
        fatalError: () => GameErrorType.insufficientCoin,
      );
      return;
    }

    // 일일 한도도 같은 방식으로 미리 막는다. 직전 응답이 알려준 잔여 횟수가
    // 0이면 이 행동은 서버에서 반드시 거절된다 — 코인이 차감됐다 롤백되는
    // 왕복을 만들지 않는다. 코인 단가와 달리 한도는 가격과 무관하므로
    // cost가 아니라 실제 행동 여부로 판단한다(자유 플레이도 한도를 쓴다).
    // 인자 없는 이어하기는 서버가 현재 씬만 재반환하므로 제외한다.
    final remaining = currentScene?.dailyRemaining;
    if (isAction && remaining != null && remaining <= 0) {
      state = state.copyWith(
        isProcessing: false,
        fatalError: () => GameErrorType.dailyLimitReached,
      );
      return;
    }

    // 표시 잔액을 먼저 줄이고, 응답의 coin_balance로 실제 값을 덮어쓴다.
    // 실패 시에는 서버가 차감을 롤백하므로 로컬 값도 되돌린다.
    if (cost > 0) ref.read(userProvider.notifier).adjustCoins(-cost);

    try {
      final result = await ref.read(apiClientProvider).nextTurn(
        state.sessionId,
        choiceId: choiceId,
        customText: customText,
      );

      _handleAudio(result);
      // 서버가 확정한 잔액으로 맞춘다 — 이어하기(과금 없음)의 기준 잔액이자,
      // 과금 턴에서는 낙관적 차감을 실제 값으로 정정하는 지점이다.
      final balance = (result['coin_balance'] as num?)?.toInt();
      if (balance != null) {
        ref.read(userProvider.notifier).syncBalance(balance);
      }
      final scene = GameScene.fromJson(Map<String, dynamic>.from(result));
      state = state.copyWith(
        isProcessing: false,
        currentScene: () => scene,
        knownCharIds: _mergeKnownChars(scene, state.knownCharIds),
        shouldShowRating: (result['should_show_rating'] as bool?) ?? false,
        warningMessage: () => result['warning_message'] as String?,
        isFreePlay: (result['free_play'] as bool?) ?? state.isFreePlay,
        isGameClear: (result['game_clear'] as bool?) ?? state.isGameClear,
        endingStory: () => result['ending_story'] as String?,
        debugState: (result['debug'] as Map<String, dynamic>?) ?? state.debugState,
      );
    } on ApiException catch (e) {
      if (cost > 0) ref.read(userProvider.notifier).adjustCoins(cost);
      state = state.copyWith(
        isProcessing: false,
        fatalError: () => _classifyApiError(e),
      );
    } catch (e) {
      if (cost > 0) ref.read(userProvider.notifier).adjustCoins(cost);
      state = state.copyWith(
        isProcessing: false,
        fatalError: () => e is DioException
            ? _classifyError(e)
            : GameErrorType.network,
      );
    }
  }



  /// Firestore `current_scene` 데이터로 장면을 적용 (멀티플레이어 전용).
  void applySceneFromFirestore(Map<String, dynamic> sceneData) {
    try {
      _handleAudio(sceneData);
    } catch (_) {}
    final scene = GameScene.fromJson(Map<String, dynamic>.from(sceneData));
    state = state.copyWith(
      isWaiting: false,
      isProcessing: false,
      currentScene: () => scene,
      shouldShowRating: sceneData['should_show_rating'] == true,
      warningMessage: () => sceneData['warning_message'] as String?,
    );
  }

  /// Firestore `action_queue` 변화 반영.
  void updateActionQueue(List<String> uids) {
    state = state.copyWith(actionQueue: uids);
  }

  void clearWarning() {
    state = state.copyWith(warningMessage: () => null);
  }

  void dismissGameClear() {
    state = state.copyWith(isGameClear: false);
  }

  /// 선착순 정책 거부(403) 시 대기 상태로 전환.
  void setWaiting() {
    state = state.copyWith(isWaiting: true, isProcessing: false);
  }

  /// 게임 종료 API 호출. 결과 맵(match_rate, message)를 반환.
  Future<Map<String, dynamic>?> endGame() async {
    state = state.copyWith(isEndingGame: true);
    try {
      final result = await ref.read(apiClientProvider).endGame(state.sessionId);
      state = state.copyWith(isEndingGame: false);
      return result;
    } on DioException catch (_) {
      state = state.copyWith(isEndingGame: false);
      rethrow;
    }
  }

  /// 콘텐츠의 캐릭터 ID → 이름 맵 로드.
  Future<void> loadCharacterNames(String contentId) async {
    try {
      final detail = await ref.read(apiClientProvider).getContentDetail(contentId);
      final characters = (detail['characters'] as List?) ?? [];
      final map = <String, String>{};
      String? protagonistId;
      final lang = ref.read(userProvider).gameLanguage;
      for (final char in characters) {
        final id = char['character_id'] as String? ?? '';
        final staticMap = (char['static'] ?? char['external']) as Map?;
        final nameI18n = staticMap?['name_i18n'] as Map?;
        final name = (nameI18n?[lang] as String?) ??
            (staticMap?['name'] as String?) ??
            id;
        if (id.isNotEmpty) {
          map[id] = name;
          if (char['is_protagonist'] == true) protagonistId = id;
        }
      }
      final events = (detail['events'] as List?) ?? [];
      final eventMap = <String, String>{};
      for (final ev in events) {
        final id = ev['event_id'] as String? ?? '';
        final name = ev['name'] as String? ?? '';
        if (id.isNotEmpty && name.isNotEmpty) eventMap[id] = name;
      }
      state = state.copyWith(
        charIdToName: map,
        eventIdToName: eventMap,
        protagonistCharId: () => protagonistId,
      );
    } catch (_) {}
  }

  void _handleAudio(Map<String, dynamic> res) {
    final audio = ref.read(audioManagerProvider);
    final bgm = res['bgm_hint'] as Map<String, dynamic>?;
    if (bgm != null) {
      if (bgm['action'] == 'stop') {
        audio.stopBgm();
      } else {
        final url = bgm['url'] as String?;
        if (url != null && url.isNotEmpty) audio.playBgm(url);
      }
    }
    final sfxList = res['sfx_hints'] as List? ?? [];
    for (final e in sfxList) {
      final name = e is Map
          ? (e['hint'] ?? '')?.toString() ?? ''
          : e?.toString() ?? '';
      if (name.isNotEmpty) audio.playSfx(name);
    }
  }

  GameErrorType _classifyApiError(ApiException e) {
    if (e.statusCode == 402) return GameErrorType.insufficientCoin;
    if (e.statusCode == 403) return GameErrorType.firstPolicyRejected;
    if (e.statusCode == 429) return GameErrorType.rateLimit;
    // 한도·예산 초과는 서버가 400으로 내보낸다. 상태 코드만 보면 네트워크
    // 오류로 분류돼 "통신에 실패했다"고 잘못 안내된다 — 코드로 구분한다.
    if (e.code == 'DAILY_USAGE_LIMIT_EXCEEDED') {
      return GameErrorType.dailyLimitReached;
    }
    if (e.code == 'SERVER_DAILY_BUDGET_EXCEEDED') return GameErrorType.rateLimit;
    return GameErrorType.network;
  }

  GameErrorType _classifyError(DioException e) {
    if (e.error is ApiException) {
      return _classifyApiError(e.error as ApiException);
    }
    return GameErrorType.network;
  }
}

// ── Provider ────────────────────────────────────────────────────────────────────────

final gameStateProvider =
    NotifierProvider.autoDispose<GameStateNotifier, GameState>(
      GameStateNotifier.new,
    );
