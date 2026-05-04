class GameScene {
  final String sceneId;
  final String sessionId;
  final String situation;
  final String backgroundImageUrl;
  final List<CharacterOnScene> charactersOnScene;
  final List<DialogueText> dialogue;
  final List<Choice>? choices;

  GameScene({
    required this.sceneId, required this.sessionId, required this.situation,
    required this.backgroundImageUrl, required this.charactersOnScene,
    required this.dialogue, this.choices,
  });

  factory GameScene.fromJson(Map<String, dynamic> json) {
    return GameScene(
      sceneId: json['scene_id'] ?? '',
      sessionId: json['session_id'] ?? '',
      situation: json['situation'] ?? '',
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
  final String mood;        // "angry", "happy", "gloomy" 등
  final String outfit;      // 의상
  final String position;    // "left", "center", "right"
  final String imageUrl;    // 캐릭터 투명 PNG (CDN 주소)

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

  Choice({required this.id, required this.text});

  factory Choice.fromJson(Map<String, dynamic> json) {
    return Choice(
      id: json['id'] ?? 0,
      text: json['text'] ?? '',
    );
  }
}