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
}

// ── Immutable state ───────────────────────────────────────────────────────────

class GameState {
  final String sessionId;
  final String contentId;
  final GameScene? currentScene;
  final bool isProcessing;
  final bool isEndingGame;
  final Map<String, String> charIdToName;
  final Map<String, String> eventIdToName;
  final String? protagonistCharId;
  final Set<String> knownCharIds; // 지금까지 장면에 등장한 캐릭터 ID (주소록용)
  final Map<String, dynamic> debugState;
  final bool shouldShowRating;
  final GameErrorType? fatalError;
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
    this.isEndingGame = false,
    this.charIdToName = const {},
    this.eventIdToName = const {},
    this.protagonistCharId,
    this.knownCharIds = const {},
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
    bool? isEndingGame,
    Map<String, String>? charIdToName,
    Map<String, String>? eventIdToName,
    String? Function()? protagonistCharId,
    Set<String>? knownCharIds,
    Map<String, dynamic>? debugState,
    bool? shouldShowRating,
    GameErrorType? Function()? fatalError,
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
      isEndingGame: isEndingGame ?? this.isEndingGame,
      charIdToName: charIdToName ?? this.charIdToName,
      eventIdToName: eventIdToName ?? this.eventIdToName,
      protagonistCharId: protagonistCharId != null ? protagonistCharId() : this.protagonistCharId,
      knownCharIds: knownCharIds ?? this.knownCharIds,
      debugState: debugState ?? this.debugState,
      shouldShowRating: shouldShowRating ?? this.shouldShowRating,
      fatalError: fatalError != null ? fatalError() : this.fatalError,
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
    if (initialScene != null) _handleAudio(initialScene);
  }

  /// 선택지 탭 또는 커스텀 텍스트 제출을 서버에 전달 (v4.0 SSE 스트리밍 & 점진적 렌더링).
  Future<void> applyAction({int? choiceId, String? customText}) async {
    if (state.isProcessing) return;
    state = state.copyWith(
      isProcessing: true,
      fatalError: () => null,
      shouldShowRating: false,
    );

    try {
      final stream = ref.read(apiClientProvider).nextTurnStream(
        state.sessionId,
        choiceId: choiceId,
        customText: customText,
      );

      Map<String, dynamic> accumulatedSceneMap = {
        'scene_id': state.currentScene?.sceneId ?? '',
        'situation': '',
        'outcome_description': state.currentScene?.outcomeDescription,
        'background_image_url': state.currentScene?.backgroundImageUrl ?? '',
        'characters_on_scene': [],
        'dialogue': '',
        'choices': [],
      };

      await for (final packet in stream) {
        if (packet['type'] == 'early_return') {
          final res = Map<String, dynamic>.from(packet['data'] as Map? ?? {});
          if (res['status'] == 'waiting') {
            state = state.copyWith(isProcessing: false, isWaiting: true);
            return;
          }
          _handleAudio(res);
          GameScene? scene = state.currentScene;
          if (res['scene_id'] != null || res['situation'] != null) {
            scene = GameScene.fromJson(Map<String, dynamic>.from(res));
          }
          state = state.copyWith(
            isProcessing: false,
            isWaiting: false,
            currentScene: () => scene,
            knownCharIds: _mergeKnownChars(scene, state.knownCharIds),
          );
          return;
        }

        final mode = packet['outputMode'] as String?;
        final status = packet['status'] as String?;

        if (mode == 'SITUATION') {
          if (status == 'streaming' && packet['delta'] != null) {
            final delta = packet['delta'] as String;
            accumulatedSceneMap['situation'] =
                (accumulatedSceneMap['situation'] as String? ?? '') + delta;
          } else if (packet['content'] != null) {
            accumulatedSceneMap['situation'] = packet['content'] as String;
          }
        } else if (mode == 'OUTCOME' && packet['content'] != null) {
          accumulatedSceneMap['outcome_description'] = packet['content'] as String;
        } else if (mode == 'DIALOG' && packet['content'] != null) {
          final rawDialogue = packet['content'];
          if (rawDialogue is List) {
            final dialogueLines = rawDialogue.map((d) {
              if (d is Map) {
                final cid = (d['character_id'] ?? '')?.toString().trim() ?? '';
                final speech = (d['speech'] ?? '')?.toString().trim() ?? '';
                final isRawId = cid.startsWith('char_') || cid.startsWith('temp_');
                if (cid.isNotEmpty && !isRawId) {
                  return '$cid: $speech';
                }
                return speech;
              }
              return d.toString();
            }).where((s) => s.isNotEmpty).join('\n');
            accumulatedSceneMap['dialogue'] = dialogueLines;
          } else {
            accumulatedSceneMap['dialogue'] = rawDialogue.toString();
          }
        } else if (mode == 'CHOICE' && packet['content'] != null) {
          accumulatedSceneMap['choices'] = packet['content'];
        } else if (mode == 'STATUS' && packet['content'] != null) {
          // Status update received
        }

        final scene = GameScene.fromJson(Map<String, dynamic>.from(accumulatedSceneMap));
        state = state.copyWith(
          currentScene: () => scene,
          knownCharIds: _mergeKnownChars(scene, state.knownCharIds),
        );

        if (packet['type'] == 'complete') {
          _handleAudio(accumulatedSceneMap);
          state = state.copyWith(isProcessing: false, isWaiting: false);
          return;
        }
      }

      _handleAudio(accumulatedSceneMap);
      state = state.copyWith(isProcessing: false, isWaiting: false);


    } catch (e) {
      // SSE 스트리밍 연결 실패 시 기존 REST API('/game/next')로 자동 폴백
      try {
        final res = await ref.read(apiClientProvider).nextTurn(
          state.sessionId,
          choiceId: choiceId,
          customText: customText,
        );

        if (res['status'] == 'waiting') {
          state = state.copyWith(isProcessing: false, isWaiting: true);
          return;
        }

        _handleAudio(res);

        GameScene? scene = state.currentScene;
        if (res['scene_id'] != null || res['situation'] != null) {
          scene = GameScene.fromJson(Map<String, dynamic>.from(res));
        }

        final newIsFreePlay = res['free_play'] == true;
        state = state.copyWith(
          isProcessing: false,
          isWaiting: false,
          currentScene: () => scene,
          knownCharIds: _mergeKnownChars(scene, state.knownCharIds),
          shouldShowRating: res['should_show_rating'] == true,
          warningMessage: () => res['warning_message'] as String?,
          isFreePlay: newIsFreePlay,
          isGameClear: res['game_clear'] == true,
          endingStory: () => res['ending_story'] as String?,
        );
      } catch (fallbackErr) {
        state = state.copyWith(
          isProcessing: false,
          fatalError: () => fallbackErr is DioException
              ? _classifyError(fallbackErr)
              : GameErrorType.network,
        );
      }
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

  GameErrorType _classifyError(DioException e) {
    if (e.error is ApiException) {
      final code = (e.error as ApiException).statusCode;
      if (code == 402) return GameErrorType.insufficientCoin;
      if (code == 403) return GameErrorType.firstPolicyRejected;
      if (code == 429) return GameErrorType.rateLimit;
    }
    return GameErrorType.network;
  }
}

// ── Provider ────────────────────────────────────────────────────────────────────────

final gameStateProvider =
    NotifierProvider.autoDispose<GameStateNotifier, GameState>(
      GameStateNotifier.new,
    );
