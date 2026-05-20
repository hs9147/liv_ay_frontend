import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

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
  String? _myUid;
  Timer? _timeoutTimer;
  int _lastTurnCount = -1;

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

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: Stack(
        children: [
          // 배경 이미지
          if (displayScene?.backgroundImageUrl.isNotEmpty == true)
            Positioned.fill(
              child: Image.network(
                displayScene!.backgroundImageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          Positioned.fill(
            child: Container(color: const Color(0xFF0A0A0F).withOpacity(0.75)),
          ),

          // 메인 레이아웃
          Column(
            children: [
              const SizedBox(height: 48),

              // 파티 상태 바
              PartyStatusBar(
                party: party,
                room: room,
                myUid: uid,
              ),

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
                    : displayScene != null
                        ? _buildSceneView(displayScene, state.isWaiting)
                        : const SizedBox.shrink(),
              ),

              // 행동 입력
              if (!isProcessing && displayScene != null && !state.isWaiting)
                _buildActionInput(displayScene, myMember),

              // 대기 중 메시지
              if (state.isWaiting && !isProcessing)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    '행동을 제출했습니다. 파티원을 기다리는 중...',
                    style: TextStyle(color: Colors.white70),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),

          // 채팅 버튼
          Positioned(
            right: 16,
            top: 96,
            child: FloatingActionButton.small(
              onPressed: () => setState(() => _chatOpen = !_chatOpen),
              backgroundColor: const Color(0xFF2D2D4E),
              child: const Icon(Icons.chat_bubble_outline, color: Colors.white),
            ),
          ),

          // 채팅 패널 (오버레이)
          if (_chatOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _chatOpen = false),
                child: Container(color: Colors.transparent),
              ),
            ),
          if (_chatOpen)
            Positioned(
              right: 0,
              top: 48,
              bottom: 0,
              width: MediaQuery.of(context).size.width * 0.85,
              child: PartyChatPanel(
                instanceId: widget.instanceId,
                partyId: widget.partyId,
                room: room,
                myUid: uid,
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
          Text(
            scene.situation,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          // 대화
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

  Widget _buildActionInput(GameScene scene, PartyMember? myMember) {
    final alreadySubmitted = myMember?.actionSubmitted == true;
    return Container(
      color: const Color(0xFF10101A),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: alreadySubmitted
          ? const Text(
              '행동을 제출했습니다.',
              style: TextStyle(color: Colors.white54),
              textAlign: TextAlign.center,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 선택지 버튼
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                          ),
                          child: Text(c.text),
                        ),
                      ),
                    ),
                  ),
                // 커스텀 입력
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
