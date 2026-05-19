enum VoiceTone {
  활발,
  냉정,
  다정,
  병약,
  차분,
  거침,
  고상,
  신비;

  static VoiceTone fromString(String value) {
    return VoiceTone.values.firstWhere(
      (e) => e.name == value,
      orElse: () => VoiceTone.활발,
    );
  }
}

enum AgeGroup {
  소년,
  청년,
  성인,
  노인;

  static AgeGroup fromString(String value) {
    return AgeGroup.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AgeGroup.성인,
    );
  }
}

class CharacterVoice {
  final String tone;
  final String ageGroup;

  const CharacterVoice({
    required this.tone,
    required this.ageGroup,
  });

  factory CharacterVoice.fromJson(Map<String, dynamic> json) {
    return CharacterVoice(
      tone: json['tone'] as String? ?? '활발',
      ageGroup: json['age_group'] as String? ?? '성인',
    );
  }

  Map<String, dynamic> toJson() => {
        'tone': tone,
        'age_group': ageGroup,
      };

  static Map<String, CharacterVoice> mapFromJson(
    Map<String, dynamic> json,
  ) {
    return json.map(
      (name, value) => MapEntry(
        name,
        CharacterVoice.fromJson(
          value as Map<String, dynamic>,
        ),
      ),
    );
  }
}

class AudioRecommendation {
  final String? themeBgmItemId;
  final String? sfxSetItemId;
  final String? uiSetItemId;
  final Map<String, CharacterVoice> characterVoices;
  final List<String> moodKeywords;

  const AudioRecommendation({
    this.themeBgmItemId,
    this.sfxSetItemId,
    this.uiSetItemId,
    this.characterVoices = const {},
    this.moodKeywords = const [],
  });

  factory AudioRecommendation.fromJson(Map<String, dynamic> json) {
    final rawVoices =
        json['character_voices'] as Map<String, dynamic>? ?? {};
    return AudioRecommendation(
      themeBgmItemId: json['theme_bgm_item_id'] as String?,
      sfxSetItemId: json['sfx_set_item_id'] as String?,
      uiSetItemId: json['ui_set_item_id'] as String?,
      characterVoices: CharacterVoice.mapFromJson(rawVoices),
      moodKeywords:
          List<String>.from(json['mood_keywords'] as List? ?? []),
    );
  }
}
