import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/api_client.dart';
import '../models/multi_instance.dart';
import '../providers/multi_game_provider.dart';
import 'multi_gameplay_screen.dart';

class MultiLobbyScreen extends ConsumerStatefulWidget {
  final String contentId;
  final String? instanceId; // null이면 새 방 생성

  const MultiLobbyScreen({
    super.key,
    required this.contentId,
    this.instanceId,
  });

  @override
  ConsumerState<MultiLobbyScreen> createState() => _MultiLobbyScreenState();
}

class _MultiLobbyScreenState extends ConsumerState<MultiLobbyScreen> {
  final _codeController = TextEditingController();
  String? _myUid;
  List<Map<String, dynamic>> _contentCharacters = [];
  bool _loadingCharacters = false;

  @override
  void initState() {
    super.initState();
    _myUid = FirebaseAuth.instance.currentUser?.uid;
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    if (widget.instanceId != null) {
      await ref
          .read(multiGameProvider.notifier)
          .joinRoomById(widget.instanceId!);
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  // ── UI Helpers ────────────────────────────────────────────────

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('초대 코드가 복사되었습니다.')));
  }

  Future<void> _joinByCode() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length != 6) return;
    final ok = await ref.read(multiGameProvider.notifier).joinRoomByCode(code);
    if (!ok && mounted) {
      final err = ref.read(multiGameProvider).error ?? '입장 실패';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _createParty() async {
    final partyId = await ref.read(multiGameProvider.notifier).createParty();
    if (partyId == null && mounted) {
      final err = ref.read(multiGameProvider).error ?? '파티 생성 실패';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _joinParty(String partyId) async {
    await ref.read(multiGameProvider.notifier).requestJoinParty(partyId);
  }

  Future<void> _startGame(String instanceId) async {
    await ref.read(multiGameProvider.notifier).startGame();
  }

  Future<void> _loadCharacters() async {
    if (_loadingCharacters || _contentCharacters.isNotEmpty) return;
    setState(() => _loadingCharacters = true);
    try {
      final detail = await apiClient.getContentDetail(widget.contentId);
      final chars = (detail['characters'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [];
      if (mounted) setState(() => _contentCharacters = chars);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingCharacters = false);
    }
  }

  Future<void> _showCharacterPicker() async {
    if (_contentCharacters.isEmpty) await _loadCharacters();
    if (!mounted || _contentCharacters.isEmpty) return;

    final charId = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              '캐릭터 선택',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _contentCharacters.length,
              itemBuilder: (ctx, i) {
                final c = _contentCharacters[i];
                final cId = c['character_id'] as String? ?? '';
                final stat = c['static'] as Map<String, dynamic>? ?? {};
                final name = stat['name'] as String? ?? cId;
                final isProtag = c['is_protagonist'] as bool? ?? false;
                return ListTile(
                  title: Text(name, style: const TextStyle(color: Colors.white)),
                  subtitle: isProtag
                      ? const Text('주인공', style: TextStyle(color: Colors.amber, fontSize: 11))
                      : null,
                  onTap: () => Navigator.pop(ctx, cId),
                );
              },
            ),
          ),
        ],
      ),
    );

    if (charId != null && mounted) {
      await ref.read(multiGameProvider.notifier).selectCharacter(charId);
    }
  }

  String _myCharacterLabel(Party party, String uid) {
    final charId = party.members[uid]?.characterId;
    if (charId == null) return '캐릭터 선택';
    final c = _contentCharacters.firstWhere(
      (c) => c['character_id'] == charId,
      orElse: () => {},
    );
    final name = (c['static'] as Map<String, dynamic>?)?['name'] as String?;
    return name ?? charId;
  }

  void _goToGame(String instanceId, String partyId) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => MultiGameplayScreen(
          instanceId: instanceId,
          partyId: partyId,
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(multiGameProvider);
    final room = state.room;

    // 게임 시작 감지 → 화면 전환
    ref.listen<MultiGameState>(multiGameProvider, (prev, next) {
      final uid = _myUid;
      if (uid == null) return;
      final r = next.room;
      if (r == null) return;
      if (r.status == InstanceStatus.active) {
        final partyId = r.myPartyId(uid);
        if (partyId != null) {
          _goToGame(r.instanceId, partyId);
        }
      }
    });

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('멀티플레이 로비', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (room != null)
            IconButton(
              icon: const Icon(Icons.copy, color: Colors.white70),
              tooltip: '초대 코드 복사',
              onPressed: () => _copyCode(room.roomCode),
            ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : room == null
              ? _buildJoinOrCreate()
              : _buildLobby(room),
    );
  }

  Widget _buildJoinOrCreate() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ElevatedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('새 방 만들기'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: const Color(0xFF7B2FBE),
            ),
            onPressed: () async {
              final result = await ref
                  .read(multiGameProvider.notifier)
                  .createRoom({
                'content_id': widget.contentId,
                'game_mode': 'sync',
                'max_players': 10,
                'party_size_limit': 5,
                'allow_party_change': true,
                'character_selection': 'player',
                'character_selection_public': true,
              });
              if (result == null && mounted) {
                final err = ref.read(multiGameProvider).error ?? '방 생성 실패';
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(err)));
              }
            },
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeController,
                  decoration: InputDecoration(
                    hintText: '초대 코드 (6자리)',
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: Colors.white10,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(color: Colors.white, letterSpacing: 2),
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _joinByCode,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2D6BE4),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                child: const Text('입장'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLobby(MultiInstance room) {
    final uid = _myUid ?? '';
    final myPartyId = room.myPartyId(uid);
    final isHost = room.isHost(uid);
    final canStart = isHost &&
        room.status == InstanceStatus.waiting &&
        room.roomPlayers.isNotEmpty;

    return Column(
      children: [
        // 방 코드 배너
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          color: Colors.white10,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('초대 코드: ', style: TextStyle(color: Colors.white54)),
              Text(
                room.roomCode,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _copyCode(room.roomCode),
                child: const Icon(Icons.copy, color: Colors.white38, size: 18),
              ),
            ],
          ),
        ),

        // 참가자 현황
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Text(
                '참가자 ${room.totalPlayers}/${room.maxPlayers}',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),

        // 파티 목록
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              // 파티 미소속 플레이어
              _buildUnassignedPlayers(room, uid),

              const SizedBox(height: 8),

              // 각 파티
              ...room.parties.entries.map((e) => _buildPartyCard(
                    room,
                    e.key,
                    e.value,
                    uid,
                    myPartyId,
                  )),

              const SizedBox(height: 8),

              // 새 파티 만들기 버튼 (파티 미소속인 경우)
              if (myPartyId == null)
                OutlinedButton.icon(
                  icon: const Icon(Icons.group_add, color: Colors.white70),
                  label: const Text('새 파티 만들기',
                      style: TextStyle(color: Colors.white70)),
                  onPressed: _createParty,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white24),
                    minimumSize: const Size.fromHeight(44),
                  ),
                ),

              const SizedBox(height: 24),
            ],
          ),
        ),

        // 게임 시작 버튼 (호스트 전용)
        if (isHost)
          Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              onPressed: canStart ? () => _startGame(room.instanceId) : null,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: const Color(0xFF7B2FBE),
                disabledBackgroundColor: Colors.white12,
              ),
              child: const Text('게임 시작',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
      ],
    );
  }

  Widget _buildUnassignedPlayers(MultiInstance room, String myUid) {
    final unassigned = room.roomPlayers.values
        .where((p) => p.partyId == null)
        .toList();
    if (unassigned.isEmpty) return const SizedBox.shrink();
    return Card(
      color: Colors.white10,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('파티 미소속',
                style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: unassigned
                  .map((p) => Chip(
                        label: Text(
                          p.nickname.isNotEmpty ? p.nickname : p.uid.substring(0, 6),
                          style: const TextStyle(color: Colors.white),
                        ),
                        backgroundColor: Colors.white10,
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPartyCard(
    MultiInstance room,
    String partyId,
    Party party,
    String myUid,
    String? myPartyId,
  ) {
    final isMyParty = myPartyId == partyId;
    final isFull = party.members.length >= room.partySizeLimit;
    final canJoin = myPartyId == null && !isFull;

    return Card(
      color: isMyParty ? const Color(0xFF1E1040) : Colors.white10,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: isMyParty
            ? const BorderSide(color: Color(0xFF7B2FBE), width: 1.5)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '파티 ${partyId.substring(0, 4)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${party.members.length}/${room.partySizeLimit}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                const Spacer(),
                if (canJoin)
                  TextButton(
                    onPressed: () => _joinParty(partyId),
                    child: const Text('합류 신청',
                        style: TextStyle(color: Color(0xFF7B2FBE))),
                  ),
                if (isMyParty)
                  const Chip(
                    label: Text('내 파티', style: TextStyle(color: Colors.white, fontSize: 11)),
                    backgroundColor: Color(0xFF7B2FBE),
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: party.members.values
                  .map((m) => _buildMemberChip(room, m))
                  .toList(),
            ),
            if (isMyParty && room.characterSelection == 'player') ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.face, size: 16, color: Color(0xFF7B2FBE)),
                  label: Text(
                    _myCharacterLabel(party, myUid),
                    style: const TextStyle(color: Color(0xFF7B2FBE), fontSize: 12),
                  ),
                  onPressed: _showCharacterPicker,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMemberChip(MultiInstance room, PartyMember member) {
    final player = room.roomPlayers[member.uid];
    final name = player?.nickname.isNotEmpty == true
        ? player!.nickname
        : member.uid.substring(0, 6);
    final charId = member.characterId;
    Color color = Colors.white10;
    if (member.status == MemberStatus.active && charId != null) {
      color = const Color(0xFF1A3A1A);
    }
    return Chip(
      label: Text(
        charId != null ? '$name\n$charId' : name,
        style: const TextStyle(color: Colors.white, fontSize: 11),
        textAlign: TextAlign.center,
      ),
      backgroundColor: color,
    );
  }
}
