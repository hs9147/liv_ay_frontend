enum SessionType { single, multi }

class GameSession {
  final String sessionId;
  final String contentId;
  final int slot;
  final SessionType sessionType;
  final List<String> players;
  final String hostUid;

  const GameSession({
    required this.sessionId,
    required this.contentId,
    required this.slot,
    this.sessionType = SessionType.single,
    required this.players,
    required this.hostUid,
  });

  factory GameSession.fromJson(Map<String, dynamic> json) {
    final rawType = json['session_type'] as String? ?? 'single';
    final uid = json['uid'] as String? ?? '';
    final players = List<String>.from(
      (json['players'] as List?)?.cast<String>() ?? (uid.isNotEmpty ? [uid] : []),
    );
    return GameSession(
      sessionId: json['session_id'] as String? ?? '',
      contentId: json['content_id'] as String? ?? '',
      slot: json['slot'] as int? ?? 1,
      sessionType: rawType == 'multi' ? SessionType.multi : SessionType.single,
      players: players,
      hostUid: json['host_uid'] as String? ?? uid,
    );
  }
}
