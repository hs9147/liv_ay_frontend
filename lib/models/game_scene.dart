class GameScene {
  final String sceneId;
  final String sessionId;
  final String situation;
  final String? outcomeDescription;
  final String backgroundImageUrl;
  final List<CharacterOnScene> charactersOnScene;
  final List<DialogueText> dialogue;
  final List<Choice>? choices;

  GameScene({
    required this.sceneId, required this.sessionId, required this.situation,
    this.outcomeDescription,
    required this.backgroundImageUrl, required this.charactersOnScene,
    required this.dialogue, this.choices,
  });

  factory GameScene.fromJson(Map<String, dynamic> json) {
    return GameScene(
      sceneId: json['scene_id'] ?? '',
      sessionId: json['session_id'] ?? '',
      situation: json['situation'] ?? '',
      outcomeDescription: json['outcome_description'] as String?,
      backgroundImageUrl: json['background_image_url'] ?? '',
      charactersOnScene: (json['characters_on_scene'] as List?)
          ?.map((e) => CharacterOnScene.fromJson(e))
          .toList() ?? [],
      dialogue: (json['dialogue'] as List?)
          ?.map((e) => DialogueText.fromJson(e))
          .toList() ?? [],
      choices: (json['choices'] as List?)
          ?.map((e) => Choice.fromJson(e))
          .toList(),
    );
  }
}

// 무대 위 캐릭터의 상세 상태 (연출용 데이터)
class CharacterOnScene {
  final String characterId;
  final String mood;
  final String outfit;
  final String position;
  final String imageUrl;

  CharacterOnScene({
    required this.characterId, required this.mood, required this.outfit,
    required this.position, required this.imageUrl,
  });

  factory CharacterOnScene.fromJson(Map<String, dynamic> json) {
    final state = json['current_state'] ?? {};
    return CharacterOnScene(
      characterId: json['character_id'] ?? '',
      mood: state['mood'] ?? 'neutral',
      outfit: state['outfit'] ?? 'default',
      position: state['position'] ?? 'center',
      imageUrl: json['image_url'] ?? '',
    );
  }
}

// 대사 정보
class DialogueText {
  final String characterId;
  final String text;

  DialogueText({required this.characterId, required this.text});

  factory DialogueText.fromJson(Map<String, dynamic> json) {
    return DialogueText(
      characterId: json['character_id'] ?? '',
      text: json['text'] ?? '',
    );
  }
}

// 선택지 정보
class Choice {
  final int id;
  final String text;
  final bool isCustom;
  final String? choiceType;       // "conservative" | "progressive" | "custom"
  final int? estimatedChange;
  final double? estimatedRisk;

  Choice({
    required this.id,
    required this.text,
    required this.isCustom,
    this.choiceType,
    this.estimatedChange,
    this.estimatedRisk,
  });

  factory Choice.fromJson(Map<String, dynamic> json) {
    final isCustom = json['is_custom'] as bool? ?? false;
    return Choice(
      id: json['id'] ?? 0,
      text: json['text'] ?? '',
      isCustom: isCustom,
      choiceType: isCustom ? 'custom' : json['choice_type'] as String?,
      estimatedChange: (json['estimated_change'] as num?)?.toInt(),
      estimatedRisk: (json['estimated_risk'] as num?)?.toDouble(),
    );
  }
}
