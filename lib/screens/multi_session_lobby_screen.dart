import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../models/multi_session.dart';
import 'gameplay_screen.dart';

/// 멀티플레이어 세션 로비 — 호스트/참여자 공용.
///
/// - 호스트: 세션 ID 공유, 플레이어 목록 확인, 게임 시작
/// - 참여자: 플레이어 목록 확인, 호스트 시작 대기 (Firestore Stream 자동 전환)
class MultiSessionLobbyScreen extends ConsumerStatefulWidget {
  final MultiSessionInfo session;
  final String contentId;
  final String? myUid;

  const MultiSessionLobbyScreen({
    super.key,
    required this.session,
    required this.contentId,
    this.myUid,
  });

  @override
  ConsumerState<MultiSessionLobbyScreen> createState() =>
      _MultiSessionLobbyScreenState();
}

class _MultiSessionLobbyScreenState
    extends ConsumerState<MultiSessionLobbyScreen> {
  late List<String> _players;
  late String _lobbyStatus;
  bool _isStarting = false;
  bool _hasNavigated = false;

  StreamSubscription<DocumentSnapshot>? _firestoreSub;

  String get _sessionId => widget.session.sessionId;
  String get _hostUid => widget.session.hostUid;
  bool get _isHost =>
      (widget.myUid ?? FirebaseAuth.instance.currentUser?.uid) == _hostUid;

  @override
  void initState() {
    super.initState();
    _players = List<String>.from(widget.session.players);
    _lobbyStatus = widget.session.lobbyStatus;
    _subscribeFirestore();
  }

  @override
  void dispose() {
    _firestoreSub?.cancel();
    super.dispose();
  }

  void _subscribeFirestore() {
    _firestoreSub = FirebaseFirestore.instance
        .collection('gameSessions')
        .doc(_sessionId)
        .snapshots()
        .listen((snapshot) {
      if (!mounted || !snapshot.exists) return;
      final data = snapshot.data()!;

      final newPlayers =
          List<String>.from(data['players'] as List? ?? _players);
      final newStatus = data['lobby_status'] as String? ?? _lobbyStatus;

      if (mounted) {
        setState(() {
          _players = newPlayers;
          _lobbyStatus = newStatus;
        });
      }

      // 참여자: lobby_status가 'playing'으로 바뀌면 자동 진입
      if (!_isHost && newStatus == 'playing' && !_hasNavigated) {
        final sceneData =
            data['current_scene'] as Map<String, dynamic>?;
        final sceneStatus = sceneData?['status'] as String?;

        // 씬이 ready면 Firestore 데이터로 진입, 아니면 initialScene 없이 진입
        _navigateToGameplay(
          initialScene:
              sceneStatus == 'ready' ? sceneData : null,
        );
      }
    });
  }

  Future<void> _startGame() async {
    if (_isStarting || !_isHost) return;
    if (_players.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).sessionMinPlayers)),
      );
      return;
    }

    setState(() => _isStarting = true);
    try {
      final res = await apiClient.startMultiGame(_sessionId);
      if (!mounted) return;

      final firstScene = res['first_scene'] as Map<String, dynamic>?;
      _navigateToGameplay(initialScene: firstScene);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _isStarting = false);
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : AppLocalizations.of(context).sessionStartFailed;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  void _navigateToGameplay({Map<String, dynamic>? initialScene}) {
    if (_hasNavigated) return;
    _hasNavigated = true;

    final myUid =
        widget.myUid ?? FirebaseAuth.instance.currentUser?.uid ?? '';

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => GameplayScreen(
          contentId: widget.contentId,
          sessionId: _sessionId,
          initialScene: initialScene,
          isMulti: true,
          multiPlayers: _players,
          hostUid: _hostUid,
          myUid: myUid,
          conflictResolution: widget.session.conflictResolution,
        ),
      ),
    );
  }

  void _copySessionId() {
    Clipboard.setData(ClipboardData(text: _sessionId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).sessionIdCopied)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canStart = _isHost && _players.length >= 2 && !_isStarting;
    final maxPlayers = widget.session.maxPlayers;
    final contentTitle = widget.session.contentTitle ?? '';
    final resolution = widget.session.conflictResolutionLabel;
    final myUid =
        widget.myUid ?? FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF12122A),
        title: Text(AppLocalizations.of(context).multiLobbyAppbarTitle,
            style: const TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── 콘텐츠 정보 ──────────────────────────────────────
              if (contentTitle.isNotEmpty) ...[
                Text(AppLocalizations.of(context).sessionContentLabel,
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 12)),
                const SizedBox(height: 4),
                Text(contentTitle,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
              ],

              // ── 세션 ID & 정보 ──────────────────────────────────
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E2C),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_isHost) ...[
                      Text(AppLocalizations.of(context).sessionIdLabel,
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 12)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _sessionId,
                              style: const TextStyle(
                                color: Colors.cyanAccent,
                                fontSize: 13,
                                fontFamily: 'monospace',
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _copySessionId,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white12,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.copy,
                                      color: Colors.white70, size: 14),
                                  const SizedBox(width: 4),
                                  Text(AppLocalizations.of(context).sessionCopyButton,
                                      style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Colors.white12, height: 20),
                    ],
                    Row(
                      children: [
                        _infoChip(AppLocalizations.of(context).sessionConflictLabel, resolution),
                        const SizedBox(width: 12),
                        _infoChip(
                          AppLocalizations.of(context).sessionParticipantsLabel,
                          AppLocalizations.of(context).sessionPlayersCount(_players.length.toString(), maxPlayers.toString()),
                          highlight: _players.length >= 2,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── 참여자 목록 ─────────────────────────────────────
              Text(AppLocalizations.of(context).sessionParticipantsLabel,
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: maxPlayers,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    if (i < _players.length) {
                      final uid = _players[i];
                      final isHost = uid == _hostUid;
                      final isMe = uid == myUid;
                      return _buildPlayerTile(
                          uid, isHost: isHost, isMe: isMe);
                    }
                    return _buildEmptySlot();
                  },
                ),
              ),

              // ── 하단 액션 ───────────────────────────────────────
              const SizedBox(height: 16),
              if (_isHost)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: _isStarting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.play_arrow, size: 20),
                    label: Text(
                      _isStarting ? AppLocalizations.of(context).sessionStarting : AppLocalizations.of(context).multiLobbyStartGame,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canStart
                          ? Colors.purpleAccent
                          : Colors.white12,
                      foregroundColor: canStart
                          ? Colors.white
                          : Colors.white38,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: canStart ? _startGame : null,
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2C),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white38),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        AppLocalizations.of(context).sessionWaitingForHost,
                        style: const TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlayerTile(
    String uid, {
    required bool isHost,
    required bool isMe,
  }) {
    final initial =
        uid.isNotEmpty ? uid.substring(0, 1).toUpperCase() : '?';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.purpleAccent.withValues(alpha: 0.1)
            : const Color(0xFF1E1E2C),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isMe ? Colors.purpleAccent.withValues(alpha: 0.4) : Colors.white12,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isMe
                  ? Colors.purpleAccent.withValues(alpha: 0.3)
                  : Colors.white12,
            ),
            alignment: Alignment.center,
            child: Text(initial,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  uid,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
                if (isHost || isMe)
                  Row(
                    children: [
                      if (isHost)
                        _badge(AppLocalizations.of(context).sessionHostBadge, Colors.amber),
                      if (isMe) ...[
                        if (isHost) const SizedBox(width: 4),
                        _badge(AppLocalizations.of(context).sessionMeBadge, Colors.purpleAccent),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySlot() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 34,
              height: 34,
              child: Icon(Icons.person_outline,
                  color: Colors.white24, size: 22),
            ),
            const SizedBox(width: 12),
            Text(AppLocalizations.of(context).sessionWaitingSlot,
                style: const TextStyle(color: Colors.white24)),
          ],
        ),
      );

  Widget _infoChip(String label, String value, {bool highlight = false}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style:
                  const TextStyle(color: Colors.white38, fontSize: 11)),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: highlight ? Colors.greenAccent : Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );

  Widget _badge(String text, Color color) => Container(
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(text,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.bold)),
      );
}
