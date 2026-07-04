class GameScene {
  final String sceneId;
  final String situation;
  final String? outcomeDescription;
  final String backgroundImageUrl;
  final List<CharacterOnScene> charactersOnScene;
  final String dialogue;
  final List<Choice>? choices;
  final Map<String, dynamic>? bgmHint;
  final List<String> sfxHints;
  final List<Map<String, dynamic>> ttsConfigs;
  final int coinBalance;
  final int turnCount;
  final String? warningMessage;
  final String? warningId;
  final bool gameClear;
  final bool freePlay;
  final String? endingStory;

  GameScene({
    required this.sceneId, required this.situation,
    this.outcomeDescription,
    required this.backgroundImageUrl, required this.charactersOnScene,
    required this.dialogue, this.choices,
    this.bgmHint, this.sfxHints = const [], this.ttsConfigs = const [],
    this.coinBalance = 0, this.turnCount = 0,
    this.warningMessage,
    this.warningId,
    this.gameClear = false,
    this.freePlay = false,
    this.endingStory,
  });

  factory GameScene.fromJson(Map<String, dynamic> json) {
    return GameScene(
      sceneId: json['scene_id'] ?? '',
      situation: json['situation'] ?? '',
      outcomeDescription: json['outcome_description'] as String?,
      backgroundImageUrl: json['background_image_url'] ?? '',
      charactersOnScene: (json['characters_on_scene'] as List?)
          ?.map((e) => CharacterOnScene.fromJson(e))
          .toList() ?? [],
      dialogue: json['dialogue'] ?? '',
      choices: (json['choices'] as List?)
          ?.map((e) => Choice.fromJson(e))
          .toList(),
      bgmHint: json['bgm_hint'] as Map<String, dynamic>?,
      sfxHints: (json['sfx_hints'] as List? ?? [])
          .map((e) => e is Map
              ? (e['hint'] ?? '')?.toString() ?? ''
              : e?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toList(),
      ttsConfigs: (json['tts_configs'] as List?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList() ?? [],
      coinBalance: (json['coin_balance'] as num?)?.toInt() ?? 0,
      turnCount: (json['turn_count'] as num?)?.toInt() ?? 0,
      warningMessage: json['warning_message'] as String?,
      warningId: json['warning_id'] as String?,
      gameClear: json['game_clear'] == true,
      freePlay: json['free_play'] == true,
      endingStory: json['ending_story'] as String?,
    );
  }
}

// 무대 위 캐릭터의 상세 상태 (연출용 데이터)
class CharacterOnScene {
  final String characterId;
  final int index;
  final String mood;
  final String outfit;
  final String position;
  final int positionIndex;
  final String imageUrl;

  CharacterOnScene({
    required this.characterId,
    required this.index,
    required this.mood,
    required this.outfit,
    required this.position,
    required this.positionIndex,
    required this.imageUrl,
  });

  factory CharacterOnScene.fromJson(Map<String, dynamic> json) {
    final state = json['current_state'] as Map? ?? {};
    return CharacterOnScene(
      characterId: json['character_id']?.toString() ?? '',
      index: (json['index'] as num?)?.toInt() ?? 0,
      mood: state['mood']?.toString() ?? 'neutral',
      outfit: state['outfit']?.toString() ?? 'default',
      position: state['position']?.toString() ?? 'center',
      positionIndex: (state['position_index'] as num?)?.toInt() ?? 0,
      imageUrl: json['image_url']?.toString() ?? '',
    );
  }
}

// 선택지 정보
class Choice {
  final int id;
  final String text;
  final String? choiceType;       // "conservative" | "progressive" | "move"
  final int? estimatedChange;
  final double? estimatedRisk;
  final bool isCustom;

  Choice({
    required this.id,
    required this.text,
    this.choiceType,
    this.estimatedChange,
    this.estimatedRisk,
    this.isCustom = false,
  });

  factory Choice.fromJson(Map<String, dynamic> json) {
    return Choice(
      id: json['id'] ?? 0,
      text: json['text'] ?? '',
      choiceType: (json['choice_type'] as String?),
      estimatedChange: (json['estimated_change'] as num?)?.toInt(),
      estimatedRisk: (json['estimated_risk'] as num?)?.toDouble(),
      isCustom: json['is_custom'] == true,
    );
  }
}
