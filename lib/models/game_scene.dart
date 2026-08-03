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
  // 다음 행동 1회의 코인 단가 (백엔드가 현재 free_play 상태까지 반영해 확정한 값).
  // 로컬 잔액으로 지불 가능 여부를 먼저 판단하는 데 쓴다. 0이면 단가 미상으로 보고
  // 사전 판단을 건너뛴다(서버 판정에 맡김).
  final int choiceCoinCost;
  final int customTextCoinCost;
  final int hintCoinCost;
  // 이 턴을 쓰고 남은 일일 플레이 횟수. 코인 잔액과 같은 방식으로 들고 있다가
  // 다음 행동을 서버에 보내기 전에 막는 데 쓴다. null은 서버가 알려주지 않은
  // 경우(이어하기·멀티 등)라 사전 판단을 건너뛰고 서버 판정에 맡긴다.
  final int? dailyRemaining;
  final int turnCount;
  final String? warningMessage;
  final bool gameClear;
  final bool freePlay;
  final String? endingStory;

  GameScene({
    required this.sceneId, required this.situation,
    this.outcomeDescription,
    required this.backgroundImageUrl, required this.charactersOnScene,
    required this.dialogue, this.choices,
    this.bgmHint, this.sfxHints = const [], this.ttsConfigs = const [],
    this.coinBalance = 0,
    this.choiceCoinCost = 0, this.customTextCoinCost = 0, this.hintCoinCost = 0,
    this.dailyRemaining,
    this.turnCount = 0,
    this.warningMessage,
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
      choiceCoinCost: ((json['coin_costs'] as Map?)?['choice'] as num?)?.toInt() ?? 0,
      customTextCoinCost:
          ((json['coin_costs'] as Map?)?['custom_text'] as num?)?.toInt() ?? 0,
      hintCoinCost: ((json['coin_costs'] as Map?)?['hint'] as num?)?.toInt() ?? 0,
      dailyRemaining: (json['daily_remaining'] as num?)?.toInt(),
      turnCount: (json['turn_count'] as num?)?.toInt() ?? 0,
      warningMessage: json['warning_message'] as String?,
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
