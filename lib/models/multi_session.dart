/// 간단 멀티플레이어 세션 정보 (POST /game/start·join 응답 매핑).
class MultiSessionInfo {
  final String sessionId;
  final String lobbyStatus;    // 'lobby' | 'playing'
  final String hostUid;
  final List<String> players;
  final int maxPlayers;
  final String conflictResolution; // 'host' | 'majority' | 'first'
  final String? contentTitle;
  final String? contentId;

  const MultiSessionInfo({
    required this.sessionId,
    required this.lobbyStatus,
    required this.hostUid,
    required this.players,
    required this.maxPlayers,
    required this.conflictResolution,
    this.contentTitle,
    this.contentId,
  });

  factory MultiSessionInfo.fromJson(Map<String, dynamic> json) =>
      MultiSessionInfo(
        sessionId: json['session_id'] as String? ?? '',
        lobbyStatus: json['lobby_status'] as String? ?? 'lobby',
        hostUid: json['host_uid'] as String? ?? '',
        players: List<String>.from(json['players'] as List? ?? []),
        maxPlayers: json['max_players'] as int? ?? 4,
        conflictResolution:
            json['conflict_resolution'] as String? ?? 'majority',
        contentTitle: json['content_title'] as String?,
        contentId: json['content_id'] as String?,
      );

  String get conflictResolutionLabel => switch (conflictResolution) {
        'host' => '호스트 결정',
        'majority' => '다수결',
        'first' => '선착순',
        _ => conflictResolution,
      };
}
