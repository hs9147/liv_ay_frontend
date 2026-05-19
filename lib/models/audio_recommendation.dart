enum VoiceTone {
  active,
  calm,
  kind,
  sickly,
  composed,
  reserved,
  noble,
  mysterious;

  static VoiceTone fromString(String? value) {
    return VoiceTone.values.firstWhere(
      (e) => e.name == value,
      orElse: () => VoiceTone.active,
    );
  }
}

enum AgeGroup {
  child,
  youth,
  adult,
  elderly;

  static AgeGroup fromString(String? value) {
    return AgeGroup.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AgeGroup.adult,
    );
  }
}

class CharacterVoice {
  final VoiceTone tone;
  final AgeGroup ageGroup;

  const CharacterVoice({
    required this.tone,
    required this.ageGroup,
  });

  factory CharacterVoice.fromJson(Map<String, dynamic> json) {
    return CharacterVoice(
      tone: VoiceTone.fromString(json['tone'] as String?),
      ageGroup: AgeGroup.fromString(
        json['age_group'] as String?,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'tone': tone.name,
        'age_group': ageGroup.name,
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

extension VoiceToneLabel on VoiceTone {
  String get label => const ['활발', '냉정', '다정', '병약', '차분', '거침', '고상', '신비'][index];
}

extension AgeGroupLabel on AgeGroup {
  String get label => const ['소년', '청년', '성인', '노인'][index];
}