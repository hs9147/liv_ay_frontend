import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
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
  List<Map<String, dynamic>> _publicRooms = [];
  bool _loadingPublicRooms = false;

  // 방 설정 기본값
  String _gameMode = 'sync';
  int _turnTimeLimit = 0;
  String _timeoutChange = 'none';
  int _maxPlayers = 10;
  int _partySizeLimit = 4;
  bool _allowLateJoin = false;
  bool _allowPartyChange = true;
  String _characterSelection = 'player';
  bool _characterSelectionPublic = true;

  // 사용 가능 캐릭터 목록
  final List<Map<String, dynamic>> _characters = [];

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
    _loadPublicRooms();
    _loadCharacters();
  }

  Future<void> _loadPublicRooms() async {
    if (_loadingPublicRooms) return;
    setState(() => _loadingPublicRooms = true);
    try {
      final rooms = await apiClient.getPublicRooms(widget.contentId);
      if (mounted) {
        setState(() => _publicRooms = rooms.cast<Map<String, dynamic>>());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingPublicRooms = false);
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).multiLobbyInviteCopied)),
    );
  }

  Future<void> _joinByCode() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length != 6) return;
    final ok =
        await ref.read(multiGameProvider.notifier).joinRoomByCode(code);
    if (!ok && mounted) {
      final err = ref.read(multiGameProvider).error?.message ??
          AppLocalizations.of(context).multiLobbyJoinError;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _createParty() async {
    final partyId =
        await ref.read(multiGameProvider.notifier).createParty();
    if (partyId == null && mounted) {
      final err = ref.read(multiGameProvider).error?.message ??
          AppLocalizations.of(context).multiLobbyCreateError;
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
      // 멀티플레이 룸의 최대 인원은 콘텐츠에 설정된 max_players를 그대로 사용
      final contentMaxPlayers = (detail['max_players'] as int?) ?? _maxPlayers;
      if (mounted) {
        setState(() {
          _contentCharacters = chars;
          _maxPlayers = contentMaxPlayers;
        });
      }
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
    return _charName(charId);
  }

  /// 캐릭터 ID → 이름 (없으면 ID 그대로)
  String _charName(String charId) {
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

  void _showRoomSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _RoomSettingsSheet(
        gameMode: _gameMode,
        turnTimeLimit: _turnTimeLimit,
        timeoutChange: _timeoutChange,
        maxPlayers: _maxPlayers,
        partySizeLimit: _partySizeLimit,
        allowLateJoin: _allowLateJoin,
        allowPartyChange: _allowPartyChange,
        characterSelection: _characterSelection,
        characterSelectionPublic: _characterSelectionPublic,
        onApply: (cfg) {
          setState(() {
            _gameMode = cfg['game_mode'] as String;
            _turnTimeLimit = cfg['turn_time_limit'] as int;
            _timeoutChange = cfg['timeout_change'] as String;
            _partySizeLimit = cfg['party_size_limit'] as int;
            _allowLateJoin = cfg['allow_late_join'] as bool;
            _allowPartyChange = cfg['allow_party_change'] as bool;
            _characterSelection = cfg['character_selection'] as String;
            _characterSelectionPublic =
                cfg['character_selection_public'] as bool;
          });
        },
      ),
    );
  }

  Future<void> _createRoom() async {
    final result = await ref.read(multiGameProvider.notifier).createRoom({
      'content_id': widget.contentId,
      'game_mode': _gameMode,
      'turn_time_limit': _turnTimeLimit,
      'timeout_change': _timeoutChange,
      'max_players': _maxPlayers,
      'party_size_limit': _partySizeLimit,
      'allow_late_join': _allowLateJoin,
      'allow_party_change': _allowPartyChange,
      'character_selection': _characterSelection,
      'character_selection_public': _characterSelectionPublic,
    });
    if (result == null && mounted) {
      final err = ref.read(multiGameProvider).error?.message ??
          AppLocalizations.of(context).multiLobbyRoomCreateError;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _selectCharacter(
      MultiInstance room, String partyId) async {
    final chars = _characters;
    if (chars.isEmpty) {
      // 직접 입력 폼
      _showCharacterInputDialog(room, partyId);
      return;
    }
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _CharacterPickerSheet(
        characters: chars,
        currentCharacterId:
            room.parties[partyId]?.members[_myUid ?? '']?.characterId,
        onSelect: (charId) async {
          await ref
              .read(multiGameProvider.notifier)
              .selectCharacter(charId);
        },
      ),
    );
  }

  void _showCharacterInputDialog(MultiInstance room, String partyId) {
    final ctrl = TextEditingController(
      text:
          room.parties[partyId]?.members[_myUid ?? '']?.characterId ?? '',
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: Text(
          AppLocalizations.of(context).multiLobbySelectCharacter,
          style: const TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).multiLobbyCharacterIdHint,
            hintStyle: const TextStyle(color: Colors.white38),
            filled: true,
            fillColor: Colors.white10,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context).cancel,
                style: const TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              final charId = ctrl.text.trim();
              if (charId.isNotEmpty) {
                await ref
                    .read(multiGameProvider.notifier)
                    .selectCharacter(charId);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7B2FBE)),
            child: Text(AppLocalizations.of(context).confirm),
          ),
        ],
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
        title: Text(AppLocalizations.of(context).multiLobbyAppbarTitle,
            style: const TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (room != null)
            IconButton(
              icon: const Icon(Icons.copy, color: Colors.white70),
              tooltip: AppLocalizations.of(context).multiLobbyInviteTooltip,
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          ElevatedButton.icon(
            icon: const Icon(Icons.add),
            label: Text(AppLocalizations.of(context).multiLobbyNewRoom),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: const Color(0xFF7B2FBE),
            ),
            onPressed: _createRoom,
          ),
          const SizedBox(height: 8),
          // 방 설정 버튼
          OutlinedButton.icon(
            icon: const Icon(Icons.settings, color: Colors.white70, size: 18),
            label: Text(
              AppLocalizations.of(context).multiLobbyRoomSettings,
              style: const TextStyle(color: Colors.white70),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(40),
              side: const BorderSide(color: Colors.white24),
            ),
            onPressed: _showRoomSettings,
          ),
          const SizedBox(height: 24),
          // 코드 입장
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeController,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).multiLobbyJoinCodeHint,
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: Colors.white10,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: const TextStyle(
                      color: Colors.white, letterSpacing: 2),
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _joinByCode,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2D6BE4),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                ),
                child: Text(
                    AppLocalizations.of(context).multiLobbyEnterButton),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 공개 방 목록
          Row(
            children: [
              const Text('입장 가능한 방',
                  style: TextStyle(color: Colors.white54, fontSize: 13)),
              const Spacer(),
              if (_loadingPublicRooms)
                const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white38))
              else
                IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.white38, size: 18),
                  onPressed: _loadPublicRooms,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          if (_publicRooms.isEmpty && !_loadingPublicRooms)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('대기 중인 방이 없습니다.',
                  style: TextStyle(color: Colors.white24, fontSize: 12)),
            )
          else
            ..._publicRooms.map(_buildPublicRoomCard),
        ],
      ),
    );
  }

  Widget _buildPublicRoomCard(Map<String, dynamic> room) {
    final instanceId = room['instance_id'] as String? ?? '';
    final roomCode = room['room_code'] as String? ?? '';
    final players = (room['room_players'] as Map?)?.length ?? 0;
    final maxPlayers = room['max_players'] as int? ?? 0;
    final gameMode = room['game_mode'] as String? ?? 'sync';
    final modeLabel = gameMode == 'sync' ? '동기' : '비동기';
    final modeColor = gameMode == 'sync' ? Colors.blueAccent : Colors.orangeAccent;
    final isFull = maxPlayers > 0 && players >= maxPlayers;

    return Card(
      color: Colors.white10,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Row(
          children: [
            Text(
              roomCode,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: modeColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                modeLabel,
                style: TextStyle(color: modeColor, fontSize: 10),
              ),
            ),
          ],
        ),
        subtitle: Text(
          '$players / $maxPlayers 명',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
        trailing: ElevatedButton(
          onPressed: isFull
              ? null
              : () async {
                  final ok = await ref
                      .read(multiGameProvider.notifier)
                      .joinRoomById(instanceId);
                  if (!ok && mounted) {
                    final err =
                        ref.read(multiGameProvider).error?.message ?? '입장 실패';
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(err)));
                  }
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2D6BE4),
            disabledBackgroundColor: Colors.white12,
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
          child: Text(isFull ? '만원' : '입장'),
        ),
      ),
    );
  }

  Widget _buildLobby(MultiInstance room) {
    final uid = _myUid ?? '';
    final myPartyId = room.myPartyId(uid);
    final isHost = room.isHost(uid);
    // character_selection == "player"인 경우, 모든 파티원이 캐릭터를
    // 선택해야 게임 시작 버튼이 활성화된다. ("random"이면 시작 시 자동 배정)
    final allCharactersSelected = room.characterSelection != 'player' ||
        room.parties.values.every((party) => party.members.values
            .where((m) => m.isActive)
            .every((m) => m.characterId != null));
    final canStart = isHost &&
        room.status == InstanceStatus.waiting &&
        room.roomPlayers.isNotEmpty &&
        allCharactersSelected;

    return Column(
      children: [
        // 방 코드 배너
        Container(
          width: double.infinity,
          padding:
              const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          color: Colors.white10,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${AppLocalizations.of(context).multiLobbyInviteCode}: ',
                style: const TextStyle(color: Colors.white54),
              ),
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
                child: const Icon(Icons.copy,
                    color: Colors.white38, size: 18),
              ),
            ],
          ),
        ),

        // 참가자 현황 + 게임 모드 배지
        Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Text(
                AppLocalizations.of(context).multiLobbyParticipants(
                    room.totalPlayers.toString(),
                    room.maxPlayers.toString()),
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: room.gameMode == 'sync'
                      ? Colors.blueAccent.withOpacity(0.15)
                      : Colors.orangeAccent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  room.gameMode == 'sync' ? '동기 모드' : '비동기 모드',
                  style: TextStyle(
                    color: room.gameMode == 'sync'
                        ? Colors.blueAccent
                        : Colors.orangeAccent,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),

        // 파티 목록
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              if (room.individualActivityAllowed) _buildIndividualActivityNotice(room),
              if (room.individualActivityAllowed) const SizedBox(height: 8),
              if (room.gameRules.isNotEmpty) _buildGameRulesCard(room),
              if (room.gameRules.isNotEmpty) const SizedBox(height: 8),
              _buildUnassignedPlayers(room, uid),
              const SizedBox(height: 8),
              ...room.parties.entries.map((e) => _buildPartyCard(
                    room, e.key, e.value, uid, myPartyId)),
              const SizedBox(height: 8),
              if (myPartyId == null)
                OutlinedButton.icon(
                  icon: const Icon(Icons.group_add,
                      color: Colors.white70),
                  label: Text(
                      AppLocalizations.of(context).multiLobbyNewParty,
                      style: const TextStyle(color: Colors.white70)),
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
            child: Column(
              children: [
                if (!allCharactersSelected &&
                    room.status == InstanceStatus.waiting)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      AppLocalizations.of(context)
                          .multiLobbyCharacterSelectionPending,
                      style: const TextStyle(
                          color: Colors.orangeAccent, fontSize: 12),
                    ),
                  ),
                ElevatedButton(
                  onPressed:
                      canStart ? () => _startGame(room.instanceId) : null,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: const Color(0xFF7B2FBE),
                    disabledBackgroundColor: Colors.white12,
                  ),
                  child: Text(
                    AppLocalizations.of(context).multiLobbyStartGame,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildIndividualActivityNotice(MultiInstance room) {
    final l10n = AppLocalizations.of(context);
    return Card(
      color: Colors.blueAccent.withOpacity(0.08),
      margin: const EdgeInsets.only(bottom: 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.alt_route,
                    color: Colors.blueAccent, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.multiLobbyIndividualNotice,
                    style: const TextStyle(
                        color: Colors.blueAccent, fontSize: 12),
                  ),
                ),
              ],
            ),
            if (room.tempSoloAllowed) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.person,
                      color: Colors.orangeAccent, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.multiLobbyTempSoloNotice,
                      style: const TextStyle(
                          color: Colors.orangeAccent, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGameRulesCard(MultiInstance room) {
    return Card(
      color: Colors.white10,
      margin: const EdgeInsets.only(bottom: 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.rule, color: Colors.white54, size: 16),
                const SizedBox(width: 6),
                Text(
                  AppLocalizations.of(context).multiLobbyGameRules,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              room.gameRules,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnassignedPlayers(MultiInstance room, String myUid) {
    final unassigned =
        room.roomPlayers.values.where((p) => p.partyId == null).toList();
    if (unassigned.isEmpty) return const SizedBox.shrink();
    return Card(
      color: Colors.white10,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).multiLobbyNoParty,
                style:
                    const TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: unassigned
                  .map((p) => Chip(
                        label: Text(
                          p.nickname.isNotEmpty
                              ? p.nickname
                              : p.uid.substring(0, 6),
                          style:
                              const TextStyle(color: Colors.white),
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
    final activeMembers = party.members.values
        .where((m) =>
            m.status == MemberStatus.active || m.status == MemberStatus.solo)
        .toList();
    final isFull = activeMembers.length >= room.partySizeLimit;
    final isLobby = room.status == InstanceStatus.waiting;
    final canJoin = isLobby && !isMyParty && !isFull;
    final pendingVote = party.pendingVote;
    final isJoinVote = pendingVote?.type == VoteType.join;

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
                  AppLocalizations.of(context)
                      .multiLobbyPartyN(partyId.substring(0, 4)),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Text(
                  '${activeMembers.length}/${room.partySizeLimit}',
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 12),
                ),
                const Spacer(),
                if (canJoin)
                  TextButton(
                    onPressed: () => _joinParty(partyId),
                    child: Text(
                        AppLocalizations.of(context).multiLobbyJoinParty,
                        style: const TextStyle(
                            color: Color(0xFF7B2FBE))),
                  ),
                if (isMyParty && isLobby)
                  TextButton(
                    onPressed: () =>
                        ref.read(multiGameProvider.notifier).leaveParty(),
                    child: Text(
                        AppLocalizations.of(context).multiLobbyLeaveParty,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                if (isMyParty)
                  Chip(
                    label: Text(
                        AppLocalizations.of(context).multiLobbyMyParty,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 11)),
                    backgroundColor: const Color(0xFF7B2FBE),
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),

            // 합류 투표 대기 알림
            if (isMyParty && isJoinVote)
              Container(
                margin: const EdgeInsets.only(top: 6, bottom: 4),
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.orangeAccent.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                      color: Colors.orangeAccent.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.how_to_vote,
                        color: Colors.orangeAccent, size: 14),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)
                            .multiLobbyJoinVotePending,
                        style: const TextStyle(
                            color: Colors.orangeAccent, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: activeMembers
                  .map((m) => _buildMemberChip(room, m, isMyParty, partyId))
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

  Widget _buildMemberChip(
      MultiInstance room, PartyMember member, bool isMyParty, String partyId) {
    final player = room.roomPlayers[member.uid];
    final name = player?.nickname.isNotEmpty == true
        ? player!.nickname
        : member.uid.substring(0, 6);
    final charId = member.characterId;
    final isMe = member.uid == (_myUid ?? '');
    Color color = Colors.white10;
    if (member.status == MemberStatus.active && charId != null) {
      color = const Color(0xFF1A3A1A);
    }
    final canKick = !isMe &&
        room.status == InstanceStatus.waiting &&
        room.isHost(_myUid ?? '');

    return GestureDetector(
      onTap: isMe &&
              isMyParty &&
              room.characterSelection == 'player' &&
              room.status == InstanceStatus.waiting
          ? () => _selectCharacter(room, partyId)
          : null,
      child: Chip(
        label: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(name,
                style: const TextStyle(
                    color: Colors.white, fontSize: 11)),
            if (charId != null)
              Text(_charName(charId),
                  style: const TextStyle(
                      color: Colors.greenAccent, fontSize: 10))
            else if (isMe &&
                isMyParty &&
                room.characterSelection == 'player' &&
                room.status == InstanceStatus.waiting)
              Text(
                AppLocalizations.of(context).multiLobbySelectCharacter,
                style: const TextStyle(
                    color: Colors.orangeAccent, fontSize: 10),
              ),
          ],
        ),
        backgroundColor: color,
        side: isMe
            ? const BorderSide(color: Color(0xFF7B2FBE), width: 1)
            : BorderSide.none,
        deleteIcon: canKick
            ? const Icon(Icons.close, size: 16, color: Colors.redAccent)
            : null,
        onDeleted: canKick ? () => _confirmKick(partyId, member.uid, name) : null,
      ),
    );
  }

  void _confirmKick(String partyId, String targetUid, String targetName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: Text(AppLocalizations.of(context).multiLobbyKickConfirmTitle,
            style: const TextStyle(color: Colors.white)),
        content: Text(
          AppLocalizations.of(context).multiLobbyKickConfirmContent(targetName),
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
              ref.read(multiGameProvider.notifier).kickMember(partyId, targetUid);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: Text(AppLocalizations.of(context).multiLobbyKickConfirmButton),
          ),
        ],
      ),
    );
  }
}

// ── Room Settings Bottom Sheet ────────────────────────────────────────────────

class _RoomSettingsSheet extends StatefulWidget {
  final String gameMode;
  final int turnTimeLimit;
  final String timeoutChange;
  final int maxPlayers;
  final int partySizeLimit;
  final bool allowLateJoin;
  final bool allowPartyChange;
  final String characterSelection;
  final bool characterSelectionPublic;
  final void Function(Map<String, dynamic>) onApply;

  const _RoomSettingsSheet({
    required this.gameMode,
    required this.turnTimeLimit,
    required this.timeoutChange,
    required this.maxPlayers,
    required this.partySizeLimit,
    required this.allowLateJoin,
    required this.allowPartyChange,
    required this.characterSelection,
    required this.characterSelectionPublic,
    required this.onApply,
  });

  @override
  State<_RoomSettingsSheet> createState() => _RoomSettingsSheetState();
}

class _RoomSettingsSheetState extends State<_RoomSettingsSheet> {
  late String _gameMode;
  late int _turnTimeLimit;
  late String _timeoutChange;
  late int _partySizeLimit;
  late bool _allowLateJoin;
  late bool _allowPartyChange;
  late String _characterSelection;
  late bool _characterSelectionPublic;

  @override
  void initState() {
    super.initState();
    _gameMode = widget.gameMode;
    _turnTimeLimit = widget.turnTimeLimit;
    _timeoutChange = widget.timeoutChange;
    _partySizeLimit = widget.partySizeLimit;
    _allowLateJoin = widget.allowLateJoin;
    _allowPartyChange = widget.allowPartyChange;
    _characterSelection = widget.characterSelection;
    _characterSelectionPublic = widget.characterSelectionPublic;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom,
        left: 20, right: 20, top: 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36, height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.multiLobbyRoomSettings,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            // 게임 모드
            _sectionLabel(l10n.multiLobbyGameMode),
            Row(
              children: [
                _modeChip('sync', l10n.multiLobbySyncMode),
                const SizedBox(width: 8),
                _modeChip('async', l10n.multiLobbyAsyncMode),
              ],
            ),
            const SizedBox(height: 14),

            // 최대 인원 (콘텐츠 설정값, 변경 불가)
            _sectionLabel(
                '${l10n.multiLobbyMaxPlayers}: ${widget.maxPlayers} (${l10n.multiLobbyMaxPlayersFixed})'),
            const SizedBox(height: 14),

            // 파티 크기
            _sectionLabel('${l10n.multiLobbyPartySize}: $_partySizeLimit'),
            Slider(
              value: _partySizeLimit.toDouble(),
              min: 1, max: 5,
              divisions: 4,
              activeColor: const Color(0xFF7B2FBE),
              onChanged: (v) => setState(() => _partySizeLimit = v.round()),
            ),

            // 턴 제한 시간
            _sectionLabel(
                '${l10n.multiLobbyTurnTimeLimit}: ${_turnTimeLimit == 0 ? l10n.multiLobbyNoTimeLimit : "${_turnTimeLimit}s"}'),
            Slider(
              value: _turnTimeLimit.toDouble(),
              min: 0, max: 300,
              divisions: 30,
              activeColor: const Color(0xFF7B2FBE),
              onChanged: (v) => setState(() => _turnTimeLimit = v.round()),
            ),

            // 타임아웃 변화
            if (_turnTimeLimit > 0) ...[
              _sectionLabel(l10n.multiLobbyTimeoutChange),
              Wrap(
                spacing: 8,
                children: [
                  _timeoutChip('none', l10n.multiLobbyTimeoutNone),
                  _timeoutChip('minor', l10n.multiLobbyTimeoutMinor),
                  _timeoutChip('moderate', l10n.multiLobbyTimeoutModerate),
                  _timeoutChip('drastic', l10n.multiLobbyTimeoutDrastic),
                ],
              ),
              const SizedBox(height: 14),
            ],

            // 캐릭터 선택
            _sectionLabel(l10n.multiLobbyCharacterSelection),
            Row(
              children: [
                _charSelChip('player', l10n.multiLobbyCharSelPlayer),
                const SizedBox(width: 8),
                _charSelChip('random', l10n.multiLobbyCharSelRandom),
              ],
            ),
            if (_characterSelection == 'player') ...[
              const SizedBox(height: 6),
              _switchRow(l10n.multiLobbyCharPublic, _characterSelectionPublic,
                  (v) => setState(() => _characterSelectionPublic = v)),
            ],
            const SizedBox(height: 4),

            // 토글들
            _switchRow(l10n.multiLobbyAllowLateJoin, _allowLateJoin,
                (v) => setState(() => _allowLateJoin = v)),
            _switchRow(l10n.multiLobbyAllowPartyChange, _allowPartyChange,
                (v) => setState(() => _allowPartyChange = v)),

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  widget.onApply({
                    'game_mode': _gameMode,
                    'turn_time_limit': _turnTimeLimit,
                    'timeout_change': _timeoutChange,
                    'party_size_limit': _partySizeLimit,
                    'allow_late_join': _allowLateJoin,
                    'allow_party_change': _allowPartyChange,
                    'character_selection': _characterSelection,
                    'character_selection_public': _characterSelectionPublic,
                  });
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7B2FBE),
                    padding: const EdgeInsets.symmetric(vertical: 14)),
                child: Text(AppLocalizations.of(context).confirm),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text,
            style: const TextStyle(color: Colors.white70, fontSize: 13)),
      );

  Widget _modeChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _gameMode == value,
        onSelected: (_) => setState(() => _gameMode = value),
        selectedColor: const Color(0xFF7B2FBE),
        labelStyle: TextStyle(
            color: _gameMode == value ? Colors.white : Colors.white54),
        backgroundColor: Colors.white10,
      );

  Widget _timeoutChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _timeoutChange == value,
        onSelected: (_) => setState(() => _timeoutChange = value),
        selectedColor: const Color(0xFF7B2FBE),
        labelStyle: TextStyle(
            color:
                _timeoutChange == value ? Colors.white : Colors.white54),
        backgroundColor: Colors.white10,
      );

  Widget _charSelChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _characterSelection == value,
        onSelected: (_) => setState(() => _characterSelection = value),
        selectedColor: const Color(0xFF7B2FBE),
        labelStyle: TextStyle(
            color:
                _characterSelection == value ? Colors.white : Colors.white54),
        backgroundColor: Colors.white10,
      );

  Widget _switchRow(String label, bool value, ValueChanged<bool> onChanged) =>
      Row(
        children: [
          Expanded(
            child: Text(label,
                style:
                    const TextStyle(color: Colors.white70, fontSize: 13)),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFF7B2FBE),
          ),
        ],
      );
}

// ── Character Picker Bottom Sheet ─────────────────────────────────────────────

class _CharacterPickerSheet extends StatelessWidget {
  final List<Map<String, dynamic>> characters;
  final String? currentCharacterId;
  final Future<void> Function(String) onSelect;

  const _CharacterPickerSheet({
    required this.characters,
    this.currentCharacterId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.of(context).multiLobbySelectCharacter,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...characters.map((char) {
            final charId = char['character_id'] as String? ?? '';
            final charName = char['name'] as String? ?? charId;
            final isSelected = charId == currentCharacterId;
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: isSelected
                    ? const Color(0xFF7B2FBE)
                    : Colors.white12,
                child: Text(
                  charName.isNotEmpty ? charName[0].toUpperCase() : '?',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              title: Text(charName,
                  style: const TextStyle(color: Colors.white)),
              subtitle: Text(charId,
                  style: const TextStyle(
                      color: Colors.white38, fontSize: 11)),
              trailing: isSelected
                  ? const Icon(Icons.check_circle,
                      color: Color(0xFF7B2FBE))
                  : null,
              onTap: () async {
                await onSelect(charId);
                if (context.mounted) Navigator.pop(context);
              },
            );
          }),
        ],
      ),
    );
  }
}
