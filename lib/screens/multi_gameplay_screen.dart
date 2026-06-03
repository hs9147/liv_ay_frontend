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
    await ref.read(multiGameProvider.notifier).submitAction(choiceId: choiceId);
  }

  Future<void> _submitCustomText() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    await ref
        .read(multiGameProvider.notifier)
        .submitAction(customText: text);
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

    // 상태 변화 감지 (build 외부 side-effect)
    ref.listen<MultiGameState>(multiGameProvider, (prev, next) {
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
    });

    final scene = party.currentScene;
    final isProcessing = party.currentSceneStatus == 'processing';
    final myMember = party.members[uid];
    final hasSoloScene = state.soloScene != null;
    final displayScene = hasSoloScene ? state.soloScene : scene;
    final isAsync = room.gameMode == 'async';
    final myPartyId = widget.partyId;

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
            child: Container(color: const Color(0xFF0A0A0F).withOpacity(0.75)),
          ),

          // 메인 레이아웃
          Column(
            children: [
              const SizedBox(height: 48),

              // 파티 상태 바 (내 파티 제출 현황)
              PartyStatusBar(
                party: party,
                room: room,
                myUid: uid,
              ),

              // 게임 모드 배지
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isAsync
                          ? Colors.orangeAccent.withOpacity(0.15)
                          : Colors.blueAccent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isAsync ? '비동기 모드' : '동기 모드',
                      style: TextStyle(
                        color: isAsync ? Colors.orangeAccent : Colors.blueAccent,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ),

              // 동기 모드 방 전체 큐 현황
              if (!isAsync)
                _buildRoomQueueBar(room, myPartyId),

              // 타이머
              if (timeLimitSec > 0)
                TurnTimerWidget(
                  timerState: party.timerState,
                  timeLimitSec: timeLimitSec,
                  isProcessing: isProcessing,
                ),

              // 장면 영역
              Expanded(
                child: isProcessing
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: Colors.white54),
                            SizedBox(height: 12),
                            Text(
                              '세계의 변화를 감지합니다...',
                              style: TextStyle(color: Colors.white54),
                            ),
                          ],
                        ),
                      )
                    : party.currentSceneStatus == 'error'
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
                _buildActionArea(displayScene, myMember, party, room, state.isWaiting),
            ],
          ),

          // 액션 메뉴 (솔로 전환, 추방 투표)
          Positioned(
            left: 16,
            top: 96,
            child: _buildActionsMenu(room, party, uid),
          ),

          // 채팅 버튼 (미읽음 뱃지 포함)
          Positioned(
            right: 16,
            top: 96,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                FloatingActionButton.small(
                  onPressed: () => setState(() {
                    _chatOpen = !_chatOpen;
                    if (_chatOpen) _hasUnread = false;
                  }),
                  backgroundColor: const Color(0xFF2D2D4E),
                  child: const Icon(Icons.chat_bubble_outline, color: Colors.white),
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
          ),

          // 채팅 패널 (항상 마운트, 폴링 유지)
          if (_chatOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _chatOpen = false),
                child: Container(color: Colors.transparent),
              ),
            ),
          Positioned(
            right: 0,
            top: 48,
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
    if (qs.total <= 1) return const SizedBox.shrink(); // 파티 1개면 불필요
    final queuedIds = room.turnQueue.map((q) => q.actorId).toSet();
    final allQueued = qs.queued == qs.total && qs.total > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: const Color(0xFF1A1A2E),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                '파티 제출 ${qs.queued}/${qs.total}',
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
              const Spacer(),
              if (allQueued)
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: Colors.cyanAccent,
                      ),
                    ),
                    SizedBox(width: 4),
                    Text(
                      '처리 시작 중...',
                      style: TextStyle(color: Colors.cyanAccent, fontSize: 11),
                    ),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                      isQueued ? Icons.check_circle_outline : Icons.hourglass_empty,
                      size: 11,
                      color: isQueued ? Colors.greenAccent : Colors.white24,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        color: isQueued ? Colors.greenAccent : Colors.white38,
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
    if (firstMember == null) return partyId.length > 6 ? partyId.substring(0, 6) : partyId;
    final nick = room.roomPlayers[firstMember.uid]?.nickname ?? '';
    return nick.isNotEmpty ? nick : (partyId.length > 6 ? partyId.substring(0, 6) : partyId);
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
    final isProcessing = party.currentSceneStatus == 'processing';

    // 비동기 모드: 씬 처리 중 (제출 후 응답 대기)
    if (isAsync && isProcessing) {
      return Container(
        color: const Color(0xFF10101A),
        padding: const EdgeInsets.all(16),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white38),
            ),
            SizedBox(width: 8),
            Text('씬 생성 중...', style: TextStyle(color: Colors.white54, fontSize: 13)),
          ],
        ),
      );
    }

    // 제출 완료 → 대기 상태
    if (alreadySubmitted || isWaiting) {
      final waitingMembers = party.activeMembers
          .where((m) => !m.actionSubmitted)
          .map((m) => room.roomPlayers[m.uid]?.nickname ?? m.uid.substring(0, 6))
          .toList();
      return Container(
        color: const Color(0xFF10101A),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '행동을 제출했습니다.',
              style: TextStyle(color: Colors.white54),
              textAlign: TextAlign.center,
            ),
            if (waitingMembers.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '대기 중: ${waitingMembers.join(', ')}',
                style: const TextStyle(color: Colors.white38, fontSize: 12),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (scene.choices != null)
            ...scene.choices!.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _submitChoice(c.id),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white24),
                      foregroundColor: Colors.white,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: '직접 행동 입력...',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: Colors.white10,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  onSubmitted: (_) => _submitCustomText(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.send, color: Colors.white70),
                onPressed: _submitCustomText,
              ),
            ],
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
