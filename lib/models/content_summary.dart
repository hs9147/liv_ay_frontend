class ContentSummary {
  final String contentId;
  final String authorUid;
  final String authorNickname;
  final String title;
  final String synopsis;
  final String backgroundDescription;
  final String era;
  final String genre;
  final int evalScore;
  final bool isAdult;
  final bool isFeatured;
  final int playCount;
  final String? thumbnailUrl;
  final int maxPlayers;
  final String status;
  final double avgRating;
  final int ratingCount;
  final bool authorIsProCreator;

  ContentSummary({
    required this.contentId, required this.authorUid, this.authorNickname = '',
    required this.title,
    required this.synopsis, this.backgroundDescription = '', this.era = '',
    this.genre = '',
    required this.evalScore, required this.isAdult,
    required this.isFeatured, required this.playCount, this.thumbnailUrl,
    this.maxPlayers = 1, this.status = 'published',
    this.avgRating = 0.0, this.ratingCount = 0,
    this.authorIsProCreator = false,
  });

  bool get isMultiplayer => maxPlayers > 1;

  factory ContentSummary.fromJson(Map<String, dynamic> json) {
    return ContentSummary(
      contentId: json['content_id'] ?? '',
      authorUid: json['author_uid'] ?? '',
      authorNickname: json['author_nickname'] ?? '',
      title: json['title'] ?? '',
      synopsis: json['synopsis'] ?? '',
      backgroundDescription: json['background_description'] ?? '',
      era: json['era'] ?? '',
      genre: json['genre'] ?? '',
      evalScore: json['eval_score'] ?? 0,
      isAdult: json['is_adult'] ?? false,
      isFeatured: json['is_featured'] ?? false,
      playCount: json['play_count'] ?? 0,
      thumbnailUrl: json['thumbnail_url'],
      maxPlayers: json['max_players'] ?? 1,
      status: json['status'] ?? 'published',
      avgRating: (json['avg_rating'] as num?)?.toDouble() ?? 0.0,
      ratingCount: json['rating_count'] ?? 0,
      authorIsProCreator: json['author_is_pro_creator'] ?? false,
    );
  }
}