import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../core/api_client.dart';
import '../models/game_scene.dart';
import '../services/audio_manager.dart';

// ── Error types ────────────────────────────────────────────────────────────────────

enum GameErrorType { insufficientCoin, insufficientGem, rateLimit, network }

// ── Immutable state ───────────────────────────────────────────────────────────

class GameState {
  final String sessionId;
  final String contentId;
  final GameScene? currentScene;
  final bool isProcessing;
  final bool isEndingGame;
  final List<String> unlockedCharacters;
  final Map<String, String> charIdToName;
  final Map<String, dynamic> debugState;
  final bool shouldShowRating;
  final GameErrorType? fatalError;

  const GameState({
    this.sessionId = '',
    this.contentId = '',
    this.currentScene,
    this.isProcessing = false,
    this.isEndingGame = false,
    this.unlockedCharacters = const [],
    this.charIdToName = const {},
    this.debugState = const {},
    this.shouldShowRating = false,
    this.fatalError,
  });

  GameState copyWith({
    String? sessionId,
    String? contentId,
    GameScene? Function()? currentScene,
    bool? isProcessing,
    bool? isEndingGame,
    List<String>? unlockedCharacters,
    Map<String, String>? charIdToName,
    Map<String, dynamic>? debugState,
    bool? shouldShowRating,
    GameErrorType? Function()? fatalError,
  }) {
    return GameState(
      sessionId: sessionId ?? this.sessionId,
      contentId: contentId ?? this.contentId,
      currentScene: currentScene != null ? currentScene() : this.currentScene,
      isProcessing: isProcessing ?? this.isProcessing,
      isEndingGame: isEndingGame ?? this.isEndingGame,
      unlockedCharacters: unlockedCharacters ?? this.unlockedCharacters,
      charIdToName: charIdToName ?? this.charIdToName,
      debugState: debugState ?? this.debugState,
      shouldShowRating: shouldShowRating ?? this.shouldShowRating,
      fatalError: fatalError != null ? fatalError() : this.fatalError,
    );
  }
}

// ── Notifier ────────────────────────────────────────────────────────────────────────

class GameStateNotifier extends StateNotifier<GameState> {
  final Ref _ref;

  GameStateNotifier(this._ref) : super(const GameState());

  /// Widget props에서 초기 상태 설정. initState()에서 호출.
  void initFromWidgetProps(
    String sessionId,
    String contentId,
    Map<String, dynamic>? initialScene,
    List<String> initialUnlocked,
  ) {
    final scene = initialScene != null
        ? GameScene.fromJson(Map<String, dynamic>.from(initialScene))
        : null;
    final debugState = Map<String, dynamic>.from(
      initialScene?['debug'] as Map? ?? {},
    );
    state = GameState(
      sessionId: sessionId,
      contentId: contentId,
      currentScene: scene,
      unlockedCharacters: List<String>.from(initialUnlocked),
      debugState: debugState,
    );
  }

  /// 선택지 탭 또는 커스텀 텍스트 제출을 서버에 전달.
  Future<void> applyAction({int? choiceId, String? customText}) async {
    if (state.isProcessing) return;
    state = state.copyWith(
      isProcessing: true,
      fatalError: () => null,
      shouldShowRating: false,
    );
    try {
      final res = await apiClient.nextTurn(
        state.sessionId,
        state.contentId,
        choiceId: choiceId,
        customText: customText,
      );

      _handleAudio(res);

      GameScene? scene = state.currentScene;
      if (res['scene_id'] != null || res['situation'] != null) {
        scene = GameScene.fromJson(Map<String, dynamic>.from(res));
      }

      state = state.copyWith(
        isProcessing: false,
        currentScene: () => scene,
        unlockedCharacters: res['unlocked_characters'] != null
            ? List<String>.from(res['unlocked_characters'] as List)
            : state.unlockedCharacters,
        debugState: () {
          final base = res['debug'] != null
              ? Map<String, dynamic>.from(res['debug'] as Map)
              : Map<String, dynamic>.from(state.debugState);
          if (res['char_states'] != null) {
            base['char_states'] = res['char_states'];
          }
          return base;
        }(),
        shouldShowRating: res['should_show_rating'] == true,
      );
    } on DioException catch (e) {
      state = state.copyWith(
        isProcessing: false,
        fatalError: () => _classifyError(e),
      );
    }
  }

  /// 게임 종료 API 호출. 결과 맵(match_rate, message)를 반환.
  Future<Map<String, dynamic>?> endGame() async {
    state = state.copyWith(isEndingGame: true);
    try {
      final result = await apiClient.endGame(state.sessionId, state.contentId);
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
      final detail = await apiClient.getContentDetail(contentId);
      final characters = (detail['characters'] as List?) ?? [];
      final map = <String, String>{};
      for (final char in characters) {
        final id = char['character_id'] as String? ?? '';
        final name =
            ((char['static'] ?? char['external']) as Map?)?['name'] as String? ??
                id;
        if (id.isNotEmpty) map[id] = name;
      }
      state = state.copyWith(charIdToName: map);
    } catch (_) {}
  }

  void _handleAudio(Map<String, dynamic> res) {
    final audio = _ref.read(audioManagerProvider);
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
          ? (e['name'] ?? e['event'] ?? e['sfx'] ?? '')?.toString() ?? ''
          : e?.toString() ?? '';
      if (name.isNotEmpty) audio.playSfx(name);
    }
  }

  GameErrorType _classifyError(DioException e) {
    if (e.error is ApiException) {
      final code = (e.error as ApiException).statusCode;
      if (code == 402) return GameErrorType.insufficientCoin;
      if (code == 429) return GameErrorType.rateLimit;
    }
    return GameErrorType.network;
  }
}

// ── Provider ────────────────────────────────────────────────────────────────────────

final gameStateProvider =
    StateNotifierProvider.autoDispose<GameStateNotifier, GameState>(
  (ref) => GameStateNotifier(ref),
);
