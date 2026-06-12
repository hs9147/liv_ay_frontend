class ContentSummary {
  final String contentId;
  final String authorUid;
  final String authorNickname;
  final String title;
  final String synopsis;
  final int evalScore; // 흥행 기대치 점수
  final bool isAdult;
  final bool isFeatured; // 기대작 여부 (90점 이상)
  final int playCount;
  final String? thumbnailUrl;
  final int maxPlayers;
  final String status; // draft | saved | registered | published

  ContentSummary({
    required this.contentId, required this.authorUid, this.authorNickname = '',
    required this.title,
    required this.synopsis, required this.evalScore, required this.isAdult,
    required this.isFeatured, required this.playCount, this.thumbnailUrl,
    this.maxPlayers = 1, this.status = 'published',
  });

  bool get isMultiplayer => maxPlayers > 1;

  factory ContentSummary.fromJson(Map<String, dynamic> json) {
    return ContentSummary(
      contentId: json['content_id'] ?? '',
      authorUid: json['author_uid'] ?? '',
      authorNickname: json['author_nickname'] ?? '',
      title: json['title'] ?? '',
      synopsis: json['synopsis'] ?? '',
      evalScore: json['eval_score'] ?? 0,
      isAdult: json['is_adult'] ?? false,
      isFeatured: json['is_featured'] ?? false,
      playCount: json['play_count'] ?? 0,
      thumbnailUrl: json['thumbnail_url'],
      maxPlayers: json['max_players'] ?? 1,
      status: json['status'] ?? 'published',
    );
  }
}