// 새 게임(원작 시점 + 자유플레이) 응답 모델. 서버: liv_ay_backend app/domains/play.

class PlayLine {
  final String speaker;
  final String? characterId;
  final String text;
  final String emotion;

  PlayLine.fromJson(Map<String, dynamic> j)
    : speaker = j['speaker'] as String? ?? '',
      characterId = j['character_id'] as String?,
      text = j['text'] as String? ?? '',
      emotion = j['emotion'] as String? ?? 'neutral';
}

class PlayScene {
  final String narration;
  final String? backgroundImageUrl; // 장면 그림·영상 키프레임(만들었을 때만)
  final List<PlayLine> dialogue;
  final List<String> choices;
  final String place; // 지금 장소(서버가 이어 받는다)
  final String time; // 지금 때(계절·시간대·날씨)

  PlayScene.fromJson(Map<String, dynamic> j)
    : narration = j['narration'] as String? ?? '',
      place = j['place'] as String? ?? '',
      time = j['time'] as String? ?? '',
      backgroundImageUrl = j['background_image_url'] as String?,
      dialogue = ((j['dialogue'] as List?) ?? [])
          .map((e) => PlayLine.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      choices = ((j['choices'] as List?) ?? []).map((e) => '$e').toList();
}

/// 장면에 있는 원작 인물. 초상화·목소리는 처음 등장 후 만들어지면 채워진다.
class PlayCharacter {
  final String characterId;
  final String name;
  final Map<String, int>
  stats; // joy·anger·sadness·pleasure·favor·hostility·trust·fear
  String? imageUrl;
  Map<String, dynamic>? voice;

  PlayCharacter.fromJson(Map<String, dynamic> j)
    : characterId = j['character_id'] as String? ?? '',
      name = j['name'] as String? ?? '',
      stats = {
        for (final k in const [
          'joy',
          'anger',
          'sadness',
          'pleasure',
          'favor',
          'hostility',
          'trust',
          'fear',
        ])
          k: (j[k] as num?)?.toInt() ?? 50,
      },
      imageUrl = j['image_url'] as String?,
      voice = (j['voice'] as Map?)?.cast<String, dynamic>();
}

class PlayResult {
  final String sessionId;
  final int turn;
  final int pointer;
  final int chapters;
  final PlayScene scene;
  final List<PlayCharacter> present;
  final List<String> newCharacterIds;
  final List<String> facts;

  PlayResult.fromJson(Map<String, dynamic> j)
    : sessionId = j['session_id'] as String? ?? '',
      turn = (j['turn'] as num?)?.toInt() ?? 0,
      pointer = (j['pointer'] as num?)?.toInt() ?? 1,
      chapters = (j['chapters'] as num?)?.toInt() ?? 1,
      scene = PlayScene.fromJson(
        Map<String, dynamic>.from((j['scene'] ?? j['last_scene'] ?? {}) as Map),
      ),
      present = ((j['present'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => PlayCharacter.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      newCharacterIds = ((j['new_characters'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => '${e['character_id']}')
          .toList(),
      facts = ((j['facts'] as List?) ?? []).map((e) => '$e').toList();
}

/// 원작 인물 카드(도서관).
class CanonCard {
  final String characterId;
  final String name;
  final List<String> aliases;
  String faction;
  String description;
  final int firstChapter;
  final int lastChapter;
  final int? deathChapter;
  final int appearances;

  CanonCard.fromJson(Map<String, dynamic> j)
    : characterId = j['character_id'] as String? ?? '',
      name = j['name'] as String? ?? '',
      aliases = ((j['aliases'] as List?) ?? []).map((e) => '$e').toList(),
      faction = j['faction'] as String? ?? '',
      description = j['description'] as String? ?? '',
      firstChapter = (j['first_chapter'] as num?)?.toInt() ?? 1,
      lastChapter = (j['last_chapter'] as num?)?.toInt() ?? 1,
      deathChapter = (j['death_chapter'] as num?)?.toInt(),
      appearances = (j['appearances'] as num?)?.toInt() ?? 0;
}
