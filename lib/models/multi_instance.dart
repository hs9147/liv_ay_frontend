import 'game_scene.dart';

enum InstanceStatus { waiting, active, paused, ended }

enum MemberStatus { active, solo, left, expelled, aiControlled }

enum VoteType { expel, join }

enum VoteStatus { pending, approved, rejected }

enum VoteResponseValue { agree, reject, abstain, pending }

class PartyMember {
  final String uid;
  final String? characterId;
  final MemberStatus status;
  final bool actionSubmitted;
  final Map<String, dynamic>? submittedAction;

  const PartyMember({
    required this.uid,
    this.characterId,
    this.status = MemberStatus.active,
    this.actionSubmitted = false,
    this.submittedAction,
  });

  factory PartyMember.fromJson(Map<String, dynamic> json) {
    final raw = json['status'] as String? ?? 'active';
    final status = switch (raw) {
      'solo' => MemberStatus.solo,
      'left' => MemberStatus.left,
      'expelled' => MemberStatus.expelled,
      'ai_controlled' => MemberStatus.aiControlled,
      _ => MemberStatus.active,
    };
    return PartyMember(
      uid: json['uid'] as String? ?? '',
      characterId: json['character_id'] as String?,
      status: status,
      actionSubmitted: json['action_submitted'] as bool? ?? false,
      submittedAction: json['submitted_action'] as Map<String, dynamic>?,
    );
  }

  bool get isActive => status == MemberStatus.active || status == MemberStatus.solo;
}

class PartyVote {
  final String voteId;
  final VoteType type;
  final String targetUid;
  final String proposerUid;
  final int proposedAtTurn;
  final Map<String, VoteResponseValue> responses;
  final VoteStatus status;

  const PartyVote({
    required this.voteId,
    required this.type,
    required this.targetUid,
    required this.proposerUid,
    required this.proposedAtTurn,
    required this.responses,
    this.status = VoteStatus.pending,
  });

  factory PartyVote.fromJson(Map<String, dynamic> json) {
    final rawResponses = json['responses'] as Map<String, dynamic>? ?? {};
    final responses = rawResponses.map((k, v) {
      final r = switch (v as String? ?? 'pending') {
        'agree' => VoteResponseValue.agree,
        'reject' => VoteResponseValue.reject,
        'abstain' => VoteResponseValue.abstain,
        _ => VoteResponseValue.pending,
      };
      return MapEntry(k, r);
    });
    final rawStatus = json['status'] as String? ?? 'pending';
    final status = switch (rawStatus) {
      'approved' => VoteStatus.approved,
      'rejected' => VoteStatus.rejected,
      _ => VoteStatus.pending,
    };
    return PartyVote(
      voteId: json['vote_id'] as String? ?? '',
      type: (json['type'] as String?) == 'join' ? VoteType.join : VoteType.expel,
      targetUid: json['target_uid'] as String? ?? '',
      proposerUid: json['proposer_uid'] as String? ?? '',
      proposedAtTurn: json['proposed_at_turn'] as int? ?? 0,
      responses: responses,
      status: status,
    );
  }
}

class TimerState {
  final bool isPaused;
  final DateTime? turnStartedAt;
  final double elapsedBeforePause;

  const TimerState({
    this.isPaused = false,
    this.turnStartedAt,
    this.elapsedBeforePause = 0.0,
  });

  factory TimerState.fromJson(Map<String, dynamic> json) {
    DateTime? startedAt;
    final raw = json['turn_started_at'];
    if (raw is String) startedAt = DateTime.tryParse(raw)?.toLocal();
    return TimerState(
      isPaused: json['is_paused'] as bool? ?? false,
      turnStartedAt: startedAt,
      elapsedBeforePause: (json['elapsed_before_pause'] as num?)?.toDouble() ?? 0.0,
    );
  }

  double elapsed() {
    final base = elapsedBeforePause;
    if (isPaused || turnStartedAt == null) return base;
    return base + DateTime.now().difference(turnStartedAt!).inMilliseconds / 1000;
  }
}

class Party {
  final String partyId;
  final String status;
  final int turnCount;
  final int consecutiveNoResponse;
  final GameScene? currentScene;
  final String? currentSceneStatus; // 'ready' | 'processing' | 'error'
  final TimerState timerState;
  final Map<String, PartyMember> members;
  final Map<String, PartyVote> activeVotes;

  const Party({
    required this.partyId,
    this.status = 'active',
    this.turnCount = 0,
    this.consecutiveNoResponse = 0,
    this.currentScene,
    this.currentSceneStatus,
    required this.timerState,
    required this.members,
    required this.activeVotes,
  });

  factory Party.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'] as Map<String, dynamic>? ?? {};
    final members = rawMembers.map(
      (k, v) => MapEntry(k, PartyMember.fromJson(v as Map<String, dynamic>)),
    );
    final rawVotes = json['active_votes'] as Map<String, dynamic>? ?? {};
    final votes = rawVotes.map(
      (k, v) => MapEntry(k, PartyVote.fromJson(v as Map<String, dynamic>)),
    );
    final rawScene = json['current_scene'] as Map<String, dynamic>?;
    final sceneStatus = rawScene?['status'] as String?;
    GameScene? scene;
    if (rawScene != null && sceneStatus != 'processing' && sceneStatus != 'error') {
      try {
        scene = GameScene.fromJson(rawScene);
      } catch (_) {}
    }
    return Party(
      partyId: json['party_id'] as String? ?? '',
      status: json['status'] as String? ?? 'active',
      turnCount: json['turn_count'] as int? ?? 0,
      consecutiveNoResponse: json['consecutive_no_response'] as int? ?? 0,
      currentScene: scene,
      currentSceneStatus: sceneStatus,
      timerState: TimerState.fromJson(
        json['timer_state'] as Map<String, dynamic>? ?? {},
      ),
      members: members,
      activeVotes: votes,
    );
  }

  List<PartyMember> get activeMembers =>
      members.values.where((m) => m.isActive).toList();

  bool get allSubmitted =>
      activeMembers.isNotEmpty &&
      activeMembers.every((m) => m.actionSubmitted);

  PartyVote? get pendingVote =>
      activeVotes.values.where((v) => v.status == VoteStatus.pending).firstOrNull;
}

class RoomPlayer {
  final String uid;
  final String nickname;
  final String? partyId;

  const RoomPlayer({
    required this.uid,
    this.nickname = '',
    this.partyId,
  });

  factory RoomPlayer.fromJson(Map<String, dynamic> json) => RoomPlayer(
    uid: json['uid'] as String? ?? '',
    nickname: json['nickname'] as String? ?? '',
    partyId: json['party_id'] as String?,
  );
}

class MultiInstance {
  final String instanceId;
  final String roomCode;
  final String contentId;
  final String hostUid;
  final InstanceStatus status;
  final String gameMode;
  final int turnTimeLimit;
  final String timeoutChange;
  final int maxPlayers;
  final int partySizeLimit;
  final bool allowLateJoin;
  final bool allowPartyChange;
  final String characterSelection;
  final bool characterSelectionPublic;
  final Map<String, RoomPlayer> roomPlayers;
  final Map<String, Party> parties;

  const MultiInstance({
    required this.instanceId,
    required this.roomCode,
    required this.contentId,
    required this.hostUid,
    required this.status,
    this.gameMode = 'sync',
    this.turnTimeLimit = 0,
    this.timeoutChange = 'none',
    this.maxPlayers = 4,
    this.partySizeLimit = 4,
    this.allowLateJoin = false,
    this.allowPartyChange = true,
    this.characterSelection = 'player',
    this.characterSelectionPublic = true,
    required this.roomPlayers,
    required this.parties,
  });

  factory MultiInstance.fromJson(Map<String, dynamic> json) {
    final rawStatus = json['status'] as String? ?? 'waiting';
    final status = switch (rawStatus) {
      'active' => InstanceStatus.active,
      'paused' => InstanceStatus.paused,
      'ended' => InstanceStatus.ended,
      _ => InstanceStatus.waiting,
    };
    final rawPlayers = json['room_players'] as Map<String, dynamic>? ?? {};
    final roomPlayers = rawPlayers.map(
      (k, v) => MapEntry(k, RoomPlayer.fromJson(v as Map<String, dynamic>)),
    );
    final rawParties = json['parties'] as Map<String, dynamic>? ?? {};
    final parties = rawParties.map(
      (k, v) => MapEntry(k, Party.fromJson(v as Map<String, dynamic>)),
    );
    return MultiInstance(
      instanceId: json['instance_id'] as String? ?? '',
      roomCode: json['room_code'] as String? ?? '',
      contentId: json['content_id'] as String? ?? '',
      hostUid: json['host_uid'] as String? ?? '',
      status: status,
      gameMode: json['game_mode'] as String? ?? 'sync',
      turnTimeLimit: json['turn_time_limit'] as int? ?? 0,
      timeoutChange: json['timeout_change'] as String? ?? 'none',
      maxPlayers: json['max_players'] as int? ?? 4,
      partySizeLimit: json['party_size_limit'] as int? ?? 4,
      allowLateJoin: json['allow_late_join'] as bool? ?? false,
      allowPartyChange: json['allow_party_change'] as bool? ?? true,
      characterSelection: json['character_selection'] as String? ?? 'player',
      characterSelectionPublic: json['character_selection_public'] as bool? ?? true,
      roomPlayers: roomPlayers,
      parties: parties,
    );
  }

  bool isHost(String uid) => hostUid == uid;

  Party? myParty(String uid) {
    final partyId = roomPlayers[uid]?.partyId;
    if (partyId == null) return null;
    return parties[partyId];
  }

  String? myPartyId(String uid) => roomPlayers[uid]?.partyId;

  int get totalPlayers => roomPlayers.length;
}
