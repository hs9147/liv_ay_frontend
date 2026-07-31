import 'package:flutter/foundation.dart';
import 'game_scene.dart';

enum InstanceStatus { waiting, active, paused, ended }

enum MemberStatus { active, solo, left, expelled, aiControlled }

enum VoteType { expel, join }

enum VoteStatus { pending, approved, rejected }

enum VoteResponseValue { agree, reject, abstain, pending }

// ── v2.7: turn_queue 항목 ────────────────────────────────────────

class QueueItem {
  final String actorId;   // party_id (sync) 또는 uid (async/solo)
  final String actorType; // 'party' | 'solo'
  final DateTime submittedAt;
  final List<Map<String, dynamic>> membersActions;

  const QueueItem({
    required this.actorId,
    required this.actorType,
    required this.submittedAt,
    this.membersActions = const [],
  });

  factory QueueItem.fromJson(Map<String, dynamic> json) {
    DateTime submitted = DateTime.now();
    final rawTime = json['submitted_at'] as String?;
    if (rawTime != null) {
      submitted = DateTime.tryParse(rawTime)?.toLocal() ?? submitted;
    }
    return QueueItem(
      actorId: json['actor_id'] as String? ?? '',
      actorType: json['actor_type'] as String? ?? 'party',
      submittedAt: submitted,
      membersActions: (json['members_actions'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
    );
  }
}

class PartyMember {
  final String uid;
  final String? characterId;
  final String? characterName;
  final MemberStatus status;
  final bool actionSubmitted;
  final Map<String, dynamic>? submittedAction;
  final DateTime? joinedAt;
  final bool isReady;

  const PartyMember({
    required this.uid,
    this.characterId,
    this.characterName,
    this.status = MemberStatus.active,
    this.actionSubmitted = false,
    this.submittedAction,
    this.joinedAt,
    this.isReady = false,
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
    DateTime? joinedAt;
    final rawJoined = json['joined_at'] as String?;
    if (rawJoined != null) joinedAt = DateTime.tryParse(rawJoined)?.toLocal();
    return PartyMember(
      uid: json['uid'] as String? ?? '',
      characterId: json['character_id'] as String?,
      characterName: json['character_name'] as String?,
      status: status,
      actionSubmitted: json['action_submitted'] as bool? ?? false,
      submittedAction: json['submitted_action'] as Map<String, dynamic>?,
      joinedAt: joinedAt,
      isReady: json['is_ready'] as bool? ?? false,
    );
  }

  bool get isActive => status == MemberStatus.active || status == MemberStatus.solo;

  PartyMember copyWith({
    String? uid,
    String? Function()? characterId,
    String? Function()? characterName,
    MemberStatus? status,
    bool? actionSubmitted,
    Map<String, dynamic>? Function()? submittedAction,
    DateTime? Function()? joinedAt,
    bool? isReady,
  }) =>
      PartyMember(
        uid: uid ?? this.uid,
        characterId: characterId != null ? characterId() : this.characterId,
        characterName:
            characterName != null ? characterName() : this.characterName,
        status: status ?? this.status,
        actionSubmitted: actionSubmitted ?? this.actionSubmitted,
        submittedAction:
            submittedAction != null ? submittedAction() : this.submittedAction,
        joinedAt: joinedAt != null ? joinedAt() : this.joinedAt,
        isReady: isReady ?? this.isReady,
      );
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
  final DateTime? pausedAt;

  const TimerState({
    this.isPaused = false,
    this.turnStartedAt,
    this.elapsedBeforePause = 0.0,
    this.pausedAt,
  });

  factory TimerState.fromJson(Map<String, dynamic> json) {
    DateTime? startedAt;
    final rawStart = json['turn_started_at'];
    if (rawStart is String) startedAt = DateTime.tryParse(rawStart)?.toLocal();
    DateTime? pausedAt;
    final rawPaused = json['paused_at'];
    if (rawPaused is String) pausedAt = DateTime.tryParse(rawPaused)?.toLocal();
    return TimerState(
      isPaused: json['is_paused'] as bool? ?? false,
      turnStartedAt: startedAt,
      elapsedBeforePause: (json['elapsed_before_pause'] as num?)?.toDouble() ?? 0.0,
      pausedAt: pausedAt,
    );
  }

  double elapsed() {
    final base = elapsedBeforePause;
    if (isPaused || turnStartedAt == null) return base;
    return base + DateTime.now().difference(turnStartedAt!).inMilliseconds / 1000;
  }
}

/// 파티가 마주친 NPC/단역 (직접 입력 주소록용)
class KnownCharacter {
  final String characterId;
  final String name;
  const KnownCharacter({required this.characterId, required this.name});

  factory KnownCharacter.fromJson(Map<String, dynamic> json) => KnownCharacter(
        characterId: json['character_id'] as String? ?? '',
        name: json['name'] as String? ?? '',
      );
}

class Party {
  final String partyId;
  final String? name;
  final String status;
  final int turnCount;
  final int consecutiveNoResponse;
  final GameScene? currentScene;
  final String? currentSceneStatus; // 'ready' | 'processing' | 'error'
  final GameScene? displayScene; // 화면 표시용 치환본 ─ 렌더링에는 항상 이걸 사용
  final String? displaySceneStatus; // 'ready' | 'processing' | 'error'
  final TimerState timerState;
  final Map<String, PartyMember> members;
  final Map<String, PartyVote> activeVotes;
  final List<KnownCharacter> knownCharacters;

  const Party({
    required this.partyId,
    this.name,
    this.status = 'active',
    this.turnCount = 0,
    this.consecutiveNoResponse = 0,
    this.currentScene,
    this.currentSceneStatus,
    this.displayScene,
    this.displaySceneStatus,
    required this.timerState,
    required this.members,
    required this.activeVotes,
    this.knownCharacters = const [],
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
    final knownCharacters = (json['known_characters'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(KnownCharacter.fromJson)
        .where((k) => k.characterId.isNotEmpty && k.name.isNotEmpty)
        .toList();
    final rawScene = json['current_scene'] as Map<String, dynamic>?;
    final sceneStatus = rawScene?['status'] as String?;
    GameScene? scene;
    if (rawScene != null && sceneStatus != 'processing' && sceneStatus != 'error') {
      try {
        scene = GameScene.fromJson(rawScene);
      } catch (e) {
        debugPrint('[Party] current_scene parse error: $e / keys=${rawScene.keys}');
      }
    }
    final rawDisplayScene = json['display_scene'] as Map<String, dynamic>?;
    final displaySceneStatus = rawDisplayScene?['status'] as String?;
    GameScene? displayScene;
    if (rawDisplayScene != null &&
        displaySceneStatus != 'processing' &&
        displaySceneStatus != 'error') {
      try {
        displayScene = GameScene.fromJson(rawDisplayScene);
      } catch (e) {
        debugPrint('[Party] display_scene parse error: $e / keys=${rawDisplayScene.keys}');
      }
    }
    return Party(
      partyId: json['party_id'] as String? ?? '',
      name: json['name'] as String?,
      status: json['status'] as String? ?? 'active',
      turnCount: json['turn_count'] as int? ?? 0,
      consecutiveNoResponse: json['consecutive_no_response'] as int? ?? 0,
      currentScene: scene,
      currentSceneStatus: sceneStatus,
      displayScene: displayScene,
      displaySceneStatus: displaySceneStatus,
      timerState: TimerState.fromJson(
        json['timer_state'] as Map<String, dynamic>? ?? {},
      ),
      members: members,
      activeVotes: votes,
      knownCharacters: knownCharacters,
    );
  }

  List<PartyMember> get activeMembers =>
      members.values.where((m) => m.isActive).toList();

  /// 파티 리더 = 가장 먼저 합류한 활성/솔로 멤버 (생성자). 추방 발의 권한자.
  String? get leaderUid {
    final actives = activeMembers;
    if (actives.isEmpty) return null;
    actives.sort((a, b) {
      final aj = a.joinedAt, bj = b.joinedAt;
      if (aj == null && bj == null) return 0;
      if (aj == null) return 1;
      if (bj == null) return -1;
      return aj.compareTo(bj);
    });
    return actives.first.uid;
  }

  bool get allSubmitted =>
      activeMembers.isNotEmpty &&
      activeMembers.every((m) => m.actionSubmitted);

  PartyVote? get pendingVote =>
      activeVotes.values.where((v) => v.status == VoteStatus.pending).firstOrNull;

  Party copyWith({
    String? partyId,
    String? Function()? name,
    String? status,
    int? turnCount,
    int? consecutiveNoResponse,
    GameScene? Function()? currentScene,
    String? Function()? currentSceneStatus,
    GameScene? Function()? displayScene,
    String? Function()? displaySceneStatus,
    TimerState? timerState,
    Map<String, PartyMember>? members,
    Map<String, PartyVote>? activeVotes,
    List<KnownCharacter>? knownCharacters,
  }) =>
      Party(
        partyId: partyId ?? this.partyId,
        name: name != null ? name() : this.name,
        status: status ?? this.status,
        turnCount: turnCount ?? this.turnCount,
        consecutiveNoResponse:
            consecutiveNoResponse ?? this.consecutiveNoResponse,
        currentScene: currentScene != null ? currentScene() : this.currentScene,
        currentSceneStatus: currentSceneStatus != null
            ? currentSceneStatus()
            : this.currentSceneStatus,
        displayScene: displayScene != null ? displayScene() : this.displayScene,
        displaySceneStatus: displaySceneStatus != null
            ? displaySceneStatus()
            : this.displaySceneStatus,
        timerState: timerState ?? this.timerState,
        members: members ?? this.members,
        activeVotes: activeVotes ?? this.activeVotes,
        knownCharacters: knownCharacters ?? this.knownCharacters,
      );
}

class RoomPlayer {
  final String uid;
  final String nickname;
  final String? partyId;
  final DateTime? joinedAt;

  const RoomPlayer({
    required this.uid,
    this.nickname = '',
    this.partyId,
    this.joinedAt,
  });

  factory RoomPlayer.fromJson(Map<String, dynamic> json) {
    DateTime? joinedAt;
    final raw = json['joined_at'];
    if (raw is String) joinedAt = DateTime.tryParse(raw)?.toLocal();
    return RoomPlayer(
      uid: json['uid'] as String? ?? '',
      nickname: json['nickname'] as String? ?? '',
      partyId: json['party_id'] as String?,
      joinedAt: joinedAt,
    );
  }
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
  // v2.7
  final List<QueueItem> turnQueue;
  final bool individualActivityAllowed;
  final bool tempSoloAllowed;
  final String gameRules;
  final bool isPublic;
  final String roomName;
  final bool isFreePlay;
  final String gameLanguage;
  // 본인의 최신 씬 생성 실패 알림(있을 때만). Room SSE 스트림에서만 채워지며,
  // display_scene은 성공한 최종 씬만 담기 때문에 실패는 이 필드로 분리해서 받는다.
  final String? errorNotificationId;
  final String? errorNotificationBody;
  // 차감 실패/환불 후의 서버 잔액. 씬 생성 실패 시에는 display_scene이 갱신되지
  // 않으므로 이 값으로 로컬 잔액을 서버 값에 맞춘다.
  final int? errorNotificationCoinBalance;
  // 다음 행동 1회의 코인 단가 (백엔드가 현재 free_play 상태까지 반영해 확정한 값).
  // 멀티는 코인 차감이 백그라운드라 행동 제출 응답에 잔액이 없다. 이 단가로 로컬
  // 잔액에서 지불 가능 여부를 판단하고 낙관적으로 차감한다. 0이면 단가 미상으로
  // 보고 사전 판단을 건너뛴다(서버 판정에 맡김).
  final int choiceCoinCost;
  final int customTextCoinCost;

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
    this.turnQueue = const [],
    this.individualActivityAllowed = false,
    this.tempSoloAllowed = false,
    this.gameRules = '',
    this.isPublic = true,
    this.roomName = '',
    this.isFreePlay = false,
    this.gameLanguage = 'ko',
    this.errorNotificationId,
    this.errorNotificationBody,
    this.errorNotificationCoinBalance,
    this.choiceCoinCost = 0,
    this.customTextCoinCost = 0,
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
    final rawQueue = json['turn_queue'] as List? ?? [];
    final turnQueue = rawQueue
        .map((e) => QueueItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return MultiInstance(
      instanceId: json['instance_id'] as String? ?? '',
      roomCode: json['room_code'] as String? ?? '',
      contentId: json['content_id'] as String? ?? '',
      hostUid: json['host_uid'] as String? ?? '',
      status: status,
      gameMode: json['game_mode'] as String? ?? 'sync',
      turnTimeLimit: ((json['turn_time_limit'] as int? ?? 0) * 60), // 백엔드는 분 단위, 프론트는 초 단위
      timeoutChange: json['timeout_change'] as String? ?? 'none',
      maxPlayers: json['max_players'] as int? ?? 4,
      partySizeLimit: json['party_size_limit'] as int? ?? 4,
      allowLateJoin: json['allow_late_join'] as bool? ?? false,
      allowPartyChange: json['allow_party_change'] as bool? ?? true,
      characterSelection: json['character_selection'] as String? ?? 'player',
      characterSelectionPublic: json['character_selection_public'] as bool? ?? true,
      roomPlayers: roomPlayers,
      parties: parties,
      turnQueue: turnQueue,
      individualActivityAllowed: json['individual_activity_allowed'] as bool? ?? false,
      tempSoloAllowed: json['temp_solo_allowed'] as bool? ?? false,
      gameRules: json['game_rules'] as String? ?? '',
      isPublic: json['is_public'] as bool? ?? true,
      roomName: json['room_name'] as String? ?? '',
      isFreePlay: (json['layer2_state'] as Map?)?['free_play'] == true,
      gameLanguage: json['game_language'] as String? ?? 'ko',
      errorNotificationId: (json['error_notification'] as Map?)?['id'] as String?,
      errorNotificationBody: (json['error_notification'] as Map?)?['body'] as String?,
      errorNotificationCoinBalance:
          ((json['error_notification'] as Map?)?['coin_balance'] as num?)?.toInt(),
      choiceCoinCost: ((json['coin_costs'] as Map?)?['choice'] as num?)?.toInt() ?? 0,
      customTextCoinCost:
          ((json['coin_costs'] as Map?)?['custom_text'] as num?)?.toInt() ?? 0,
    );
  }

  MultiInstance copyWith({
    String? instanceId,
    String? roomCode,
    String? contentId,
    String? hostUid,
    InstanceStatus? status,
    String? gameMode,
    int? turnTimeLimit,
    String? timeoutChange,
    int? maxPlayers,
    int? partySizeLimit,
    bool? allowLateJoin,
    bool? allowPartyChange,
    String? characterSelection,
    bool? characterSelectionPublic,
    Map<String, RoomPlayer>? roomPlayers,
    Map<String, Party>? parties,
    List<QueueItem>? turnQueue,
    bool? individualActivityAllowed,
    bool? tempSoloAllowed,
    String? gameRules,
    bool? isPublic,
    String? roomName,
  }) =>
      // errorNotification*/coinCost*는 인자로 받지 않고 항상 원본 값을 이어받는다.
      // _mergeScenesDuringProcessing이 copyWith로 파티만 교체하므로, 여기서
      // 넘겨주지 않으면 실패 알림과 코인 단가가 스냅샷마다 유실된다.
      MultiInstance(
        instanceId: instanceId ?? this.instanceId,
        roomCode: roomCode ?? this.roomCode,
        contentId: contentId ?? this.contentId,
        hostUid: hostUid ?? this.hostUid,
        status: status ?? this.status,
        gameMode: gameMode ?? this.gameMode,
        turnTimeLimit: turnTimeLimit ?? this.turnTimeLimit,
        timeoutChange: timeoutChange ?? this.timeoutChange,
        maxPlayers: maxPlayers ?? this.maxPlayers,
        partySizeLimit: partySizeLimit ?? this.partySizeLimit,
        allowLateJoin: allowLateJoin ?? this.allowLateJoin,
        allowPartyChange: allowPartyChange ?? this.allowPartyChange,
        characterSelection: characterSelection ?? this.characterSelection,
        characterSelectionPublic:
            characterSelectionPublic ?? this.characterSelectionPublic,
        roomPlayers: roomPlayers ?? this.roomPlayers,
        parties: parties ?? this.parties,
        turnQueue: turnQueue ?? this.turnQueue,
        individualActivityAllowed:
            individualActivityAllowed ?? this.individualActivityAllowed,
        tempSoloAllowed: tempSoloAllowed ?? this.tempSoloAllowed,
        gameRules: gameRules ?? this.gameRules,
        isPublic: isPublic ?? this.isPublic,
        roomName: roomName ?? this.roomName,
        errorNotificationId: errorNotificationId,
        errorNotificationBody: errorNotificationBody,
        errorNotificationCoinBalance: errorNotificationCoinBalance,
        choiceCoinCost: choiceCoinCost,
        customTextCoinCost: customTextCoinCost,
      );

  bool isHost(String uid) => hostUid == uid;

  Party? myParty(String uid) {
    final partyId = roomPlayers[uid]?.partyId;
    if (partyId == null) return null;
    return parties[partyId];
  }

  String? myPartyId(String uid) => roomPlayers[uid]?.partyId;

  int get totalPlayers => roomPlayers.length;

  // v2.7 큐 헬퍼
  bool isPartyQueued(String partyId) =>
      turnQueue.any((q) => q.actorId == partyId);

  /// 활성 파티 목록 (액티브 멤버가 1명 이상인 파티)
  List<MapEntry<String, Party>> get activeParties => parties.entries
      .where((e) => e.value.members.values.any((m) => m.isActive))
      .toList();

  /// 동기 모드 방 전체 큐 현황: { total, queued }
  ({int total, int queued}) get syncQueueStatus {
    final ap = activeParties;
    final queuedIds = turnQueue.map((q) => q.actorId).toSet();
    return (
      total: ap.length,
      queued: ap.where((e) => queuedIds.contains(e.key)).length,
    );
  }
}
