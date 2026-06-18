import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:cached_network_image/cached_network_image.dart';
import '../models/multi_instance.dart';
import '../models/game_scene.dart';
import '../providers/multi_game_provider.dart';
import '../widgets/vote_dialog.dart';
import '../widgets/party_status_bar.dart';
import '../widgets/turn_timer_widget.dart';
import '../widgets/party_chat_panel.dart';
import '../widgets/notification_panel.dart';
import '../l10n/app_localizations.dart';
import 'store_screen.dart';

class MultiGameplayScreen extends ConsumerStatefulWidget {
  final String instanceId;
  final String partyId;

  const MultiGameplayScreen({
    super.key,
    required this.instanceId,
    required this.partyId,
  });

  @override
  ConsumerState<MultiGameplayScreen> createState() =>
      _MultiGameplayScreenState();
}

class _MultiGameplayScreenState extends ConsumerState<MultiGameplayScreen> {
  final _inputController = TextEditingController();
  bool _chatOpen = false;
  bool _hasUnread = false;
  bool _notiOpen = false;
  // 파티 나가기 처리 중 — 화면 비활성화 + 로딩 표시
  bool _leavingParty = false;
  bool _submitting = false;
  String? _myUid;
  Timer? _timeoutTimer;
  int _lastTurnCount = -1;
  final Set<String> _resolvedVoteIds = {};

  @override
  void initState() {
    super.initState();
    _myUid = FirebaseAuth.instance.currentUser?.uid;
  }

  @override
  void dispose() {
    _inputController.dispose();
    _timeoutTimer?.cancel();
    super.dispose();
  }

  // ── 타이머 ────────────────────────────────────────────────────

  void _startTimeoutTimer(Party party, int timeLimitSec) {
    _timeoutTimer?.cancel();
    if (timeLimitSec <= 0 || party.timerState.isPaused) return;
    final room = ref.read(multiGameProvider).room;
    if (room?.gameMode == 'async') return;
    final elapsed = party.timerState.elapsed();
    final remaining = timeLimitSec - elapsed;
    if (remaining <= 0) {
      _handleTimeout();
      return;
    }
    _timeoutTimer = Timer(
      Duration(milliseconds: (remaining * 1000).round()),
      _handleTimeout,
    );
  }

  void _handleTimeout() async {
    await ref.read(multiGameProvider.notifier).processTimeout();
  }

  // ── 행동 제출 ─────────────────────────────────────────────────

  Future<void> _submitChoice(int choiceId) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(multiGameProvider.notifier)
          .submitAction(choiceId: choiceId);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submitCustomText() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    if (_submitting) return;
    _inputController.clear();
    setState(() => _submitting = true);
    try {
      await ref
          .read(multiGameProvider.notifier)
          .submitAction(customText: text);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ── 솔로 전환 ─────────────────────────────────────────────────

  Future<void> _toggleSolo() async {
    await ref.read(multiGameProvider.notifier).toggleSolo();
  }

  // ── 추방 투표 발의 ────────────────────────────────────────────

  void _proposeExpel(String targetUid, String targetNickname) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: Text(AppLocalizations.of(context).gameMultiExpelVoteTitle,
            style: const TextStyle(color: Colors.white)),
        content: Text(
          AppLocalizations.of(context).gameMultiExpelVoteContent(targetNickname),
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context).cancel,
                style: const TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref
                  .read(multiGameProvider.notifier)
                  .proposeExpel(targetUid);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent),
            child: Text(AppLocalizations.of(context).gameMultiExpelVoteButton),
          ),
        ],
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(multiGameProvider);
    final uid = _myUid ?? '';
    final party = state.room?.parties[widget.partyId];
    final room = state.room;

    if (room == null || party == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF0A0A0F),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final timeLimitSec = room.turnTimeLimit;

    // 상태 변화 감지
    ref.listen<MultiGameState>(multiGameProvider, (prev, next) {
      // 룸 종료 감지
      if (next.room?.status == InstanceStatus.ended &&
          prev?.room?.status != InstanceStatus.ended &&
          mounted) {
        _showRoomEndedDialog();
        return;
      }

      final p = next.room?.parties[widget.partyId];
      final prevP = prev?.room?.parties[widget.partyId];
      if (p == null) return;

      // 투표 팝업 감지
      final vote = p.pendingVote;
      final prevVote = prevP?.pendingVote;
      if (vote != null && vote.voteId != prevVote?.voteId && mounted) {
        _showVoteDialog(vote, uid);
      }

      // 투표 결과 알림
      for (final v in p.activeVotes.values) {
        if (v.status != VoteStatus.pending && !_resolvedVoteIds.contains(v.voteId)) {
          _resolvedVoteIds.add(v.voteId);
          if (mounted) _showVoteResultSnackbar(v);
        }
      }

      // 턴 변경 시에만 타이머 재시작 (build 내 호출 방지)
      if (timeLimitSec > 0 && p.turnCount != _lastTurnCount) {
        _lastTurnCount = p.turnCount;
        _startTimeoutTimer(p, timeLimitSec);
      }

      // 에러 처리
      final error = next.error;
      if (error != null && error != prev?.error && mounted) {
        switch (error.type) {
          case MultiGameErrorType.insufficientCoin:
            _showStorePopup(AppLocalizations.of(context).gameInsufficientCoin);
          case MultiGameErrorType.gameInactive:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).gameMultiInactiveError),
              ),
            );
            Navigator.of(context).popUntil((route) => route.isFirst);
          case MultiGameErrorType.permissionDenied:
            // 조용히 무시
            break;
          case MultiGameErrorType.network:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).gameNetworkError),
              ),
            );
        }
        ref.read(multiGameProvider.notifier).clearError();
      }
    });

    final scene = party.displayScene;
    final isProcessing = party.displaySceneStatus == 'processing';
    final myMember = party.members[uid];
    final hasSoloScene = state.soloScene != null;
    final displayScene = hasSoloScene ? state.soloScene : scene;
    final isAsync = room.gameMode == 'async';
    final isSoloMode = myMember?.status == MemberStatus.solo;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: Stack(
        children: [
          // 배경 이미지
          if (displayScene?.backgroundImageUrl.isNotEmpty == true)
            Positioned.fill(
              child: CachedNetworkImage(
                imageUrl: displayScene!.backgroundImageUrl,
                cacheKey: '${displayScene.sceneId}_bg',
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          Positioned.fill(
            child: Container(
                color: const Color(0xFF0A0A0F).withOpacity(0.75)),
          ),

          // 메인 레이아웃
          Column(
            children: [
              SizedBox(height: MediaQuery.of(context).padding.top),

              // 파티 상태 바 (내 파티 제출 현황)
              _buildPartyStatusBar(party, room, uid),

              // 게임 진행현황 (참가자 수 기반 싱글/멀티 + 동기/비동기 모드 배지)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.purpleAccent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          room.roomPlayers.length > 1
                              ? AppLocalizations.of(context)
                                  .gameMultiStatusMulti(
                                      room.roomPlayers.length.toString())
                              : AppLocalizations.of(context)
                                  .gameMultiStatusSingle,
                          style: const TextStyle(
                              color: Colors.purpleAccent, fontSize: 10),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isAsync
                              ? Colors.orangeAccent.withOpacity(0.15)
                              : Colors.blueAccent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isAsync ? '실시간 모드' : '턴제 모드',
                          style: TextStyle(
                            color: isAsync ? Colors.orangeAccent : Colors.blueAccent,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      if (timeLimitSec > 0 && !isAsync) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.timer, color: Colors.white54, size: 10),
                              const SizedBox(width: 3),
                              Text(
                                timeLimitSec >= 3600
                                    ? '${timeLimitSec ~/ 3600}시간'
                                    : '${timeLimitSec ~/ 60}분',
                                style: const TextStyle(color: Colors.white54, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // 동기 모드 방 전체 큐 현황
              if (!isAsync) _buildRoomQueueBar(room, widget.partyId),

              // 타이머
              if (timeLimitSec > 0 && !isAsync)
                TurnTimerWidget(
                  timerState: party.timerState,
                  timeLimitSec: timeLimitSec,
                  isProcessing: isProcessing,
                ),

              // 솔로 모드 / 개별행동 모드 배지
              if (isSoloMode || room.individualActivityAllowed)
                _buildModeBadge(isSoloMode, room.individualActivityAllowed),

              // 장면 영역
              Expanded(
                child: isProcessing
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(
                                color: Colors.white54),
                            SizedBox(height: 12),
                            Text(
                              AppLocalizations.of(context).gameMultiSceneProcessing,
                              style: const TextStyle(color: Colors.white54),
                            ),
                          ],
                        ),
                      )
                    : party.displaySceneStatus == 'error'
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.error_outline, color: Colors.redAccent, size: 40),
                                SizedBox(height: 12),
                                Text(
                                  '씬 생성에 실패했습니다.',
                                  style: TextStyle(color: Colors.redAccent),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  '행동을 다시 제출해 주세요.',
                                  style: TextStyle(color: Colors.white54, fontSize: 12),
                                ),
                              ],
                            ),
                          )
                        : displayScene != null
                            ? _buildSceneView(displayScene, state.isWaiting)
                            : const SizedBox.shrink(),
              ),

              // 행동 입력 / 대기 상태
              if (displayScene != null)
                _buildActionArea(
                    displayScene, myMember, party, room, state.isWaiting),
            ],
          ),

          // 뒤로가기 (나가기 메뉴)
          Positioned(
            left: 12,
            top: MediaQuery.of(context).padding.top + 4,
            child: FloatingActionButton.small(
              onPressed: _showExitMenu,
              backgroundColor: const Color(0xFF2D2D4E),
              child: const Icon(Icons.arrow_back, color: Colors.white),
            ),
          ),

          // 액션 메뉴 (솔로 전환, 추방 투표)
          Positioned(
            left: 16,
            top: MediaQuery.of(context).padding.top + 48,
            child: _buildActionsMenu(room, party, uid),
          ),

          // 채팅 + 알림 버튼
          Positioned(
            right: 16,
            top: MediaQuery.of(context).padding.top + 48,
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    FloatingActionButton.small(
                      heroTag: 'chat',
                      onPressed: () => setState(() {
                        _chatOpen = !_chatOpen;
                        if (_chatOpen) { _hasUnread = false; _notiOpen = false; }
                      }),
                      backgroundColor: const Color(0xFF2D2D4E),
                      child: const Icon(Icons.groups, color: Colors.white),
                    ),
                    if (_hasUnread && !_chatOpen)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'noti',
                  onPressed: () => setState(() {
                    _notiOpen = !_notiOpen;
                    if (_notiOpen) _chatOpen = false;
                  }),
                  backgroundColor: const Color(0xFF2D2D4E),
                  child: const Icon(Icons.notifications_outlined, color: Colors.white),
                ),
              ],
            ),
          ),

          // 패널 오버레이 닫기
          if (_chatOpen || _notiOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() { _chatOpen = false; _notiOpen = false; }),
                child: Container(color: Colors.transparent),
              ),
            ),
          // 채팅 패널 (항상 마운트, 폴링 유지)
          Positioned(
            right: 0,
            top: MediaQuery.of(context).padding.top,
            bottom: 0,
            width: MediaQuery.of(context).size.width * 0.85,
            child: Offstage(
              offstage: !_chatOpen,
              child: PartyChatPanel(
                instanceId: widget.instanceId,
                partyId: widget.partyId,
                room: room,
                myUid: uid,
                onNewMessage: _chatOpen
                    ? null
                    : () => setState(() => _hasUnread = true),
              ),
            ),
          ),
          // 알림 패널
          Positioned(
            right: 0,
            top: MediaQuery.of(context).padding.top,
            bottom: 0,
            width: MediaQuery.of(context).size.width * 0.85,
            child: Offstage(
              offstage: !_notiOpen,
              child: NotificationPanel(instanceId: widget.instanceId),
            ),
          ),

          // 파티 나가기 처리 중 — 화면 비활성화 + 로딩 표시
          if (_leavingParty)
            Positioned.fill(
              child: AbsorbPointer(
                child: Container(
                  color: Colors.black.withOpacity(0.5),
                  child: const Center(
                    child: CircularProgressIndicator(
                      color: Colors.purpleAccent,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPartyStatusBar(
      Party party, MultiInstance room, String myUid) {
    return PartyStatusBar(
      party: party,
      room: room,
      myUid: myUid,
      onMemberLongPress: (memberUid) {
        if (memberUid == myUid) return;
        final player = room.roomPlayers[memberUid];
        final nick = player?.nickname.isNotEmpty == true
            ? player!.nickname
            : memberUid.substring(0, 6);
        _proposeExpel(memberUid, nick);
      },
    );
  }

  Widget _buildPausedBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.amber.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.amberAccent.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.pause_circle_outline, color: Colors.amberAccent, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              AppLocalizations.of(context).gameMultiPartyPaused,
              style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeBadge(bool isSolo, bool isIndividual) {
    String label;
    Color color;
    IconData icon;
    if (isSolo) {
      label = AppLocalizations.of(context).gameMultiModeSolo;
      color = Colors.orangeAccent;
      icon = Icons.person;
    } else {
      label = AppLocalizations.of(context).gameMultiModeIndividual;
      color = Colors.blueAccent;
      icon = Icons.alt_route;
    }
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: color.withOpacity(0.12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 14),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(color: color, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildSceneView(GameScene scene, bool isWaiting) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 상황 설명
          if (scene.situation.isNotEmpty) ...[
            Text(
              scene.situation,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 12),
          ],
          // 대화
          if (scene.dialogue.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white12),
              ),
              child: Text(
                scene.dialogue,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.6,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── 방 전체 동기 큐 현황 바 ──────────────────────────────────────

  Widget _buildRoomQueueBar(MultiInstance room, String myPartyId) {
    final qs = room.syncQueueStatus;
    if (qs.total <= 1) return const SizedBox.shrink();
    final queuedIds = room.turnQueue.map((q) => q.actorId).toSet();
    final allQueued = qs.queued == qs.total && qs.total > 0;

    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: const Color(0xFF1A1A2E),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                AppLocalizations.of(context).gameMultiPartySubmit(
                    qs.queued.toString(), qs.total.toString()),
                style:
                    const TextStyle(color: Colors.white54, fontSize: 11),
              ),
              const Spacer(),
              if (allQueued)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 10, height: 10,
                      child: CircularProgressIndicator(
                          strokeWidth: 1.5, color: Colors.cyanAccent),
                    ),
                    const SizedBox(width: 4),
                    Text(AppLocalizations.of(context).gameMultiProcessingStart,
                        style: const TextStyle(
                            color: Colors.cyanAccent, fontSize: 11)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: room.activeParties.map((e) {
              final pid = e.key;
              final isQueued = queuedIds.contains(pid);
              final isMyParty = pid == myPartyId;
              final label = _partyLabel(pid, e.value, room);
              return Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isQueued
                      ? Colors.greenAccent.withOpacity(0.15)
                      : Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isMyParty
                        ? Colors.purpleAccent.withOpacity(0.5)
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isQueued
                          ? Icons.check_circle_outline
                          : Icons.hourglass_empty,
                      size: 11,
                      color: isQueued
                          ? Colors.greenAccent
                          : Colors.white24,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: isQueued
                            ? Colors.greenAccent
                            : Colors.white38,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _partyLabel(String partyId, Party party, MultiInstance room) {
    final firstMember = party.members.values.firstOrNull;
    if (firstMember == null) {
      return partyId.length > 6 ? partyId.substring(0, 6) : partyId;
    }
    final nick = room.roomPlayers[firstMember.uid]?.nickname ?? '';
    return nick.isNotEmpty
        ? nick
        : (partyId.length > 6 ? partyId.substring(0, 6) : partyId);
  }

  // ── 행동 입력 통합 영역 ────────────────────────────────────────

  Widget _buildActionArea(
    GameScene scene,
    PartyMember? myMember,
    Party party,
    MultiInstance room,
    bool isWaiting,
  ) {
    final isAsync = room.gameMode == 'async';
    final alreadySubmitted = myMember?.actionSubmitted == true;
    final isProcessing = party.displaySceneStatus == 'processing';

    // 실시간 모드: 씬 처리 중 (큐 응답 대기)
    if (isAsync && isProcessing) {
      return Container(
        color: const Color(0xFF10101A),
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, 16 + MediaQuery.of(context).padding.bottom),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 14, height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white38),
            ),
            const SizedBox(width: 8),
            Text(AppLocalizations.of(context).gameMultiSceneGenerating,
                style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ],
        ),
      );
    }

    // 제출 완료 → 대기 상태
    if (alreadySubmitted || isWaiting) {
      final waitingMembers = party.activeMembers
          .where((m) => !m.actionSubmitted)
          .map((m) =>
              room.roomPlayers[m.uid]?.nickname ?? m.uid.substring(0, 6))
          .toList();
      return Container(
        color: const Color(0xFF10101A),
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppLocalizations.of(context).gameMultiActionSubmitted,
              style: const TextStyle(color: Colors.white54),
              textAlign: TextAlign.center,
            ),
            if (waitingMembers.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                AppLocalizations.of(context)
                    .gameMultiWaitingFor(waitingMembers.join(', ')),
                style: const TextStyle(
                    color: Colors.white38, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      );
    }

    // 입력 UI
    return Container(
      color: const Color(0xFF10101A),
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 12 + MediaQuery.of(context).padding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_submitting)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white54),
              ),
            ),
          if (scene.choices != null)
            ...scene.choices!.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _submitting ? null : () => _submitChoice(c.id),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: _submitting ? Colors.white10 : Colors.white24),
                      foregroundColor: _submitting ? Colors.white24 : Colors.white,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                    ),
                    child: Text(c.text),
                  ),
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inputController,
                  enabled: !_submitting,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).gameMultiCustomInputHint,
                    hintStyle:
                        const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: Colors.white10,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                  ),
                  onSubmitted: _submitting ? null : (_) => _submitCustomText(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Icon(Icons.send, color: _submitting ? Colors.white24 : Colors.white70),
                onPressed: _submitting ? null : _submitCustomText,
              ),
            ],
          ),
          // 솔로 전환 버튼 (tempSoloAllowed인 경우)
          if (room.tempSoloAllowed)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: Icon(
                    myMember?.status == MemberStatus.solo
                        ? Icons.group
                        : Icons.person,
                    size: 16,
                    color: Colors.orangeAccent,
                  ),
                  label: Text(
                    myMember?.status == MemberStatus.solo
                        ? AppLocalizations.of(context).gameMultiReturnToParty
                        : AppLocalizations.of(context).gameMultiSwitchToSolo,
                    style: const TextStyle(color: Colors.orangeAccent),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                        color: Colors.orangeAccent, width: 0.8),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: _toggleSolo,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── 나가기 메뉴 ───────────────────────────────────────────────

  void _showExitMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                AppLocalizations.of(context).gameMultiExitMenuTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.cyanAccent),
              title: Text(
                AppLocalizations.of(context).gameMultiExitTemporary,
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                AppLocalizations.of(context).gameMultiExitTemporaryDesc,
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
            ),
            ListTile(
              leading: const Icon(Icons.exit_to_app, color: Colors.redAccent),
              title: Text(
                AppLocalizations.of(context).gameMultiExitEnd,
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                AppLocalizations.of(context).gameMultiExitEndDesc,
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _confirmEndGame();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _confirmEndGame() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: Text(
          AppLocalizations.of(context).gameMultiExitEndConfirmTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          AppLocalizations.of(context).gameMultiExitEndConfirmMessage,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context).cancel,
                style: const TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _leavingParty = true);
              try {
                final room = ref.read(multiGameProvider).room;
                final isHost = room?.isHost(_myUid ?? '') == true;
                if (isHost) {
                  await ref.read(multiGameProvider.notifier).endGame();
                } else {
                  await ref.read(multiGameProvider.notifier).leaveParty();
                }
              } finally {
                if (mounted) setState(() => _leavingParty = false);
              }
              if (mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
            child: Text(AppLocalizations.of(context).gameMultiExitEnd),
          ),
        ],
      ),
    );
  }

  void _showRoomEndedDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(AppLocalizations.of(context).gameMultiRoomEndedTitle),
        content: Text(
          AppLocalizations.of(context).gameMultiRoomEndedMessage,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
            child: Text(AppLocalizations.of(context).confirm),
          ),
        ],
      ),
    );
  }

  void _showStorePopup(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(AppLocalizations.of(context).gameStorePopupTitle),
        content: Text(message, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StoreScreen()),
              );
            },
            child: Text(AppLocalizations.of(context).gameStorePopupCharge),
          ),
        ],
      ),
    );
  }

  void _showVoteResultSnackbar(PartyVote vote) {
    final isExpel = vote.type == VoteType.expel;
    final approved = vote.status == VoteStatus.approved;
    final label = isExpel ? '추방 투표' : '합류 신청';
    final result = approved ? '승인됨' : '거부됨';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label $result'),
        backgroundColor: approved ? Colors.green.shade800 : Colors.red.shade800,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildActionsMenu(MultiInstance room, Party party, String uid) {
    final myMember = party.members[uid];
    final isSolo = myMember?.status == MemberStatus.solo;
    final soloEnabled = room.individualActivityAllowed || room.tempSoloAllowed;
    final otherMembers = party.members.values
        .where((m) => m.uid != uid && m.isActive)
        .toList();

    if (!soloEnabled && otherMembers.isEmpty) return const SizedBox.shrink();

    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, color: Colors.white54),
      color: const Color(0xFF1A1A2E),
      itemBuilder: (_) => [
        if (soloEnabled)
          PopupMenuItem(
            value: 'solo',
            child: Row(
              children: [
                Icon(
                  isSolo ? Icons.group : Icons.person,
                  color: isSolo ? Colors.greenAccent : Colors.orangeAccent,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  isSolo ? '파티 복귀' : '솔로 전환',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
        if (otherMembers.isNotEmpty)
          const PopupMenuItem(
            value: 'expel',
            child: Row(
              children: [
                Icon(Icons.person_remove, color: Colors.redAccent, size: 18),
                SizedBox(width: 8),
                Text('추방 투표', style: TextStyle(color: Colors.white)),
              ],
            ),
          ),
      ],
      onSelected: (value) async {
        if (value == 'solo') {
          await ref.read(multiGameProvider.notifier).toggleSolo();
        } else if (value == 'expel') {
          _showExpelDialog(otherMembers, room);
        }
      },
    );
  }

  void _showExpelDialog(List<PartyMember> members, MultiInstance room) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: const Text('추방 투표', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: members.map((m) {
            final nick = room.roomPlayers[m.uid]?.nickname ?? '';
            final label = nick.isNotEmpty ? nick : m.uid.substring(0, 8);
            return ListTile(
              title: Text(label, style: const TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                ref.read(multiGameProvider.notifier).proposeExpel(m.uid);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showVoteDialog(PartyVote vote, String myUid) {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => VoteDialog(
        vote: vote,
        myUid: myUid,
        onRespond: (response) {
          ref
              .read(multiGameProvider.notifier)
              .respondToVote(vote.voteId, response);
          Navigator.of(context).pop();
        },
      ),
    );
  }
}
