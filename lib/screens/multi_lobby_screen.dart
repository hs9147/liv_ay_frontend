import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../core/app_colors.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../models/multi_instance.dart';
import '../providers/multi_game_provider.dart';
import '../services/deep_link_service.dart';
import '../widgets/notification_panel.dart';
import '../widgets/game_starting_overlay.dart';
import 'multi_gameplay_screen.dart';

const _gameLanguageFlags = {'ko': '🇰🇷', 'en': '🇺🇸', 'ja': '🇯🇵', 'zh': '🇨🇳'};
const _gameLanguageNames = {'ko': '한국어', 'en': 'English', 'ja': '日本語', 'zh': '中文'};

String _gameLanguageLabel(String code) =>
    '${_gameLanguageFlags[code] ?? ''} ${_gameLanguageNames[code] ?? code}'.trim();

class MultiLobbyScreen extends ConsumerStatefulWidget {
  final String contentId;
  final String? instanceId; // null이면 새 방 생성
  final String? roomCode; // 코드로 참여 시 사용 (contentId는 참여 후 확정됨)

  const MultiLobbyScreen({
    super.key,
    required this.contentId,
    this.instanceId,
    this.roomCode,
  });

  @override
  ConsumerState<MultiLobbyScreen> createState() => _MultiLobbyScreenState();
}

class _MultiLobbyScreenState extends ConsumerState<MultiLobbyScreen> {
  final _codeController = TextEditingController();
  final _roomNameCtrl = TextEditingController();
  String? _myUid;
  List<Map<String, dynamic>> _contentCharacters = [];
  // 콘텐츠 기본값(_loadCharacters)이 반영되기 전 첫 프레임에서도 "새 방 만들기"가
  // 눌리지 않도록 처음부터 로딩 상태로 시작한다 (초기값 false로 두면 initState의
  // addPostFrameCallback이 실행되기 전 프레임에 버튼이 잠깐 활성 상태로 그려진다).
  bool _loadingCharacters = true;
  bool _charLoadInProgress = false; // _loadCharacters 재진입 방지용 (버튼 표시와 별개)
  bool _charLoadFailed = false;
  bool _contentLoaded = false; // 콘텐츠 기본값 로딩 성공 여부
  List<Map<String, dynamic>> _publicRooms = [];
  bool _loadingPublicRooms = false;
  final Map<String, String> _partyNames = {};
  String? _contentTitle;
  String _contentThumbnailUrl = '';
  late String _contentId = widget.contentId;
  bool _joiningByCode = false;
  String? _joinError;
  bool _startingGame = false; // 게임 시작 중 (첫 장면 생성 대기)

  // 방 설정 기본값
  String _gameMode = 'sync';
  int _turnTimeLimit = 300;
  String _timeoutChange = 'none';
  int _maxPlayers = 10;
  int _partySizeLimit = 4;
  bool _allowLateJoin = false;
  bool _allowPartyChange = true;
  String _characterSelection = 'player';
  bool _characterSelectionPublic = true;
  bool _isPublic = true; // 방 공개 여부 (비공개 방은 목록 미노출, 초대 코드로만 입장)
  String _imageStyle = 'anime'; // 방 배경 이미지 스타일

  @override
  void initState() {
    super.initState();
    _myUid = FirebaseAuth.instance.currentUser?.uid;
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    if (widget.roomCode != null) {
      setState(() => _joiningByCode = true);
      final ok = await ref
          .read(multiGameProvider.notifier)
          .joinRoomByCode(widget.roomCode!);
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _joiningByCode = false;
          _joinError = ref.read(multiGameProvider).error?.localizedMessage(context) ??
              AppLocalizations.of(context).homeMultiSessionJoinFailed;
        });
        return;
      }
      final joinedContentId = ref.read(multiGameProvider).room?.contentId ?? '';
      setState(() {
        _contentId = joinedContentId;
        _joiningByCode = false;
      });
    } else if (widget.instanceId != null) {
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
      final rooms = await apiClient.getPublicRooms(_contentId);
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
    _roomNameCtrl.dispose();
    super.dispose();
  }

  // ── UI Helpers ────────────────────────────────────────────────

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).multiLobbyInviteCopied)),
    );
  }

  void _shareInvite(String roomCode) {
    final link = DeepLinkService.buildInviteLink(roomCode);
    final l10n = AppLocalizations.of(context);
    SharePlus.instance.share(ShareParams(text: '${l10n.multiLobbyInviteShareText}\n$link'));
  }

  void _showNotificationSheet(String instanceId) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.colors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.5,
        child: NotificationPanel(instanceId: instanceId),
      ),
    );
  }

  Future<void> _joinByCode() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length != 6) return;
    final ok =
        await ref.read(multiGameProvider.notifier).joinRoomByCode(code);
    if (!ok && mounted) {
      final err = ref.read(multiGameProvider).error?.localizedMessage(context) ??
          AppLocalizations.of(context).multiLobbyJoinError;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
    }
    // 이전에 콘텐츠 조회가 실패했다면(비공개 등) 참가자 권한으로 재시도
    if (ok && mounted) _loadCharacters();
  }

  Future<void> _createParty() async {
    final partyId =
        await ref.read(multiGameProvider.notifier).createParty();
    if (partyId == null && mounted) {
      final err = ref.read(multiGameProvider).error?.localizedMessage(context) ??
          AppLocalizations.of(context).multiLobbyCreateError;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _joinParty(String partyId) async {
    await ref.read(multiGameProvider.notifier).requestJoinParty(partyId);
  }

  Future<void> _startGame(String instanceId) async {
    final uid = _myUid;
    if (uid == null) return;
    final room = ref.read(multiGameProvider).room;
    if (room == null) return;
    final partyId = room.myPartyId(uid);
    if (partyId == null) return;

    setState(() => _startingGame = true);

    try {
      // 게임 시작 API 호출 (에러 발생 시 화면 전환하지 않음)
      await ref.read(multiGameProvider.notifier).startGame();

      // API 호출 성공 시에만 게임플레이 화면으로 전환
      if (!mounted) return;
      _goToGame(instanceId, partyId);
    } catch (e) {
      // 에러 발생 시 스낵바 표시
      if (!mounted) return;
      setState(() => _startingGame = false);
      final error = ref.read(multiGameProvider).error;
      final message = error?.localizedMessage(context) ??
          AppLocalizations.of(context).multiLobbyRoomCreateError;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _loadCharacters() async {
    if (_charLoadInProgress || _contentCharacters.isNotEmpty) return;
    _charLoadInProgress = true;
    setState(() {
      _loadingCharacters = true;
      _charLoadFailed = false;
      _contentLoaded = false; // 재시도 시 로딩 상태로 리셋
    });
    try {
      // 방에 이미 참가한 상태면 참가자 권한으로 조회 (비공개 콘텐츠 우회)
      final instanceId = ref.read(multiGameProvider).room?.instanceId;
      final detail = instanceId != null
          ? await apiClient.getRoomContent(instanceId)
          : await apiClient.getContentDetail(_contentId);
      final chars = (detail['characters'] as List?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [];
      final contentTitle = detail['title'] as String?;
      final thumbnailUrl = detail['thumbnail_url'] as String? ?? '';
      final contentMaxPlayers = (detail['max_players'] as int?) ?? _maxPlayers;
      final contentGameMode = detail['game_mode'] as String? ?? _gameMode;
      if (mounted) {
        setState(() {
          _contentCharacters = chars;
          _contentTitle = contentTitle;
          if (thumbnailUrl.isNotEmpty) _contentThumbnailUrl = thumbnailUrl;
          // 방 설정 기본값을 콘텐츠 설정으로 초기화
          _maxPlayers = contentMaxPlayers;
          _gameMode = contentGameMode;
          // turnTimeLimit은 초 단위로 관리하지만 콘텐츠 설정은 분 단위로 저장되어 있다.
          _turnTimeLimit = detail['turn_time_limit'] != null
              ? (detail['turn_time_limit'] as int) * 60
              : _turnTimeLimit;
          _timeoutChange = detail['timeout_change'] as String? ?? _timeoutChange;
          _allowLateJoin = (detail['allow_late_join'] as bool?) ?? _allowLateJoin;
          _allowPartyChange =
              (detail['allow_party_change'] as bool?) ?? _allowPartyChange;
          _characterSelection =
              detail['character_selection'] as String? ?? _characterSelection;
          _characterSelectionPublic =
              (detail['character_selection_public'] as bool?) ??
                  _characterSelectionPublic;
          final contentPartySize =
              (detail['party_size_limit'] as int?) ?? _partySizeLimit;
          final cap = contentMaxPlayers < 5 ? contentMaxPlayers : 5;
          _partySizeLimit = contentPartySize > cap ? cap : contentPartySize;
          _contentLoaded = true; // 콘텐츠 기본값 로딩 완료
        });
      }
    } catch (e) {
      if (!mounted) return;
      final statusCode = (e is DioException && e.error is ApiException)
          ? (e.error as ApiException).statusCode
          : null;
      if (statusCode == 403) {
        // 성인 콘텐츠 미인증 등 접근 불가: 경고 후 방에서 나가고 화면 종료
        await _blockAccess();
      } else {
        setState(() => _charLoadFailed = true);
      }
    } finally {
      _charLoadInProgress = false;
      if (mounted) setState(() => _loadingCharacters = false);
    }
  }

  Future<void> _blockAccess() async {
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        content: Text(
          l10n.multiLobbyAdultBlocked,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (ref.read(multiGameProvider).room != null) {
      ref.read(multiGameProvider.notifier).leaveRoom();
    }
    Navigator.of(context).pop();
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

  String _formatTimeLimit(int seconds) {
    // turnTimeLimit은 초 단위 (백엔드는 분 단위로 저장하지만 모델에서 변환됨)
    final l10n = AppLocalizations.of(context);
    if (seconds >= 3600) return l10n.durationHoursLabel((seconds ~/ 3600).toString());
    return l10n.durationMinutesLabel((seconds ~/ 60).toString());
  }

  void _goToGame(String instanceId, String partyId) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => MultiGameplayScreen(
          instanceId: instanceId,
          partyId: partyId,
          thumbnailUrl: _contentThumbnailUrl,
        ),
      ),
    );
  }

  Future<void> _showRoomSettings() async {
    // 콘텐츠 로딩이 완료될 때까지 대기
    if (_loadingCharacters) {
      await Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 100));
        return _loadingCharacters;
      });
    }
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.cardBg,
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
      'content_id': _contentId,
      'room_name': _roomNameCtrl.text.trim(),
      'is_public': _isPublic,
      'game_mode': _gameMode,
      'image_style': _imageStyle,
      'turn_time_limit': _turnTimeLimit ~/ 60, // 초 → 분 변환 (백엔드는 분 단위)
      'timeout_change': _timeoutChange,
      'max_players': _maxPlayers,
      'party_size_limit': _partySizeLimit,
      'allow_late_join': _allowLateJoin,
      'allow_party_change': _allowPartyChange,
      'character_selection': _characterSelection,
      'character_selection_public': _characterSelectionPublic,
    });
    if (result == null && mounted) {
      final err = ref.read(multiGameProvider).error?.localizedMessage(context) ??
          AppLocalizations.of(context).multiLobbyRoomCreateError;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
    }
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(multiGameProvider);
    final room = state.room;

    // 파티 이름 동기화 (SSE로 서버에서 설정한 이름 수신 시 반영)
    ref.listen<MultiGameState>(multiGameProvider, (prev, next) {
      final r = next.room;
      if (r == null) return;
      for (final entry in r.parties.entries) {
        final serverName = entry.value.name;
        if (serverName != null && serverName.isNotEmpty) {
          _partyNames[entry.key] = serverName;
        }
      }
    });

    return PopScope(
      canPop: room == null && !_startingGame,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && room != null && !_startingGame) {
          ref.read(multiGameProvider.notifier).leaveRoom();
        }
      },
      child: Scaffold(
        backgroundColor: context.colors.scaffoldBg,
        appBar: AppBar(
          backgroundColor: context.colors.appBarBg,
          leading: room != null
              ? IconButton(
                  icon: Icon(Icons.arrow_back, color: context.colors.iconPrimary),
                  onPressed: _startingGame ? null : () => ref.read(multiGameProvider.notifier).leaveRoom(),
                )
              : null,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                room != null
                    ? AppLocalizations.of(context).multiLobbyRoomAppbarTitle
                    : AppLocalizations.of(context).multiLobbyAppbarTitle,
                style: TextStyle(color: context.colors.textPrimary),
              ),
              if (_contentTitle != null && _contentTitle!.isNotEmpty)
                Text(
                  _contentTitle!,
                  style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
                ),
            ],
          ),
          iconTheme: IconThemeData(color: context.colors.iconPrimary),
          actions: [
            if (room != null) ...[
              IconButton(
                icon: Icon(Icons.notifications_outlined, color: context.colors.iconSecondary),
                onPressed: _startingGame ? null : () => _showNotificationSheet(room.instanceId),
              ),
              IconButton(
                icon: Icon(Icons.copy, color: context.colors.iconSecondary),
                tooltip: AppLocalizations.of(context).multiLobbyInviteTooltip,
                onPressed: _startingGame ? null : () => _copyCode(room.roomCode),
              ),
              IconButton(
                icon: Icon(Icons.share_outlined, color: context.colors.iconSecondary),
                tooltip: AppLocalizations.of(context).multiLobbyInviteShareTooltip,
                onPressed: _startingGame ? null : () => _shareInvite(room.roomCode),
              ),
            ],
          ],
        ),
        body: Stack(
          children: [
            _buildBody(state, room),
            if (_startingGame)
              GameStartingOverlay(
                coverImageUrl: _contentThumbnailUrl.isNotEmpty ? _contentThumbnailUrl : null,
              ),
          ],
        ),
      ),
    );
  }

  /// 전체화면 로딩은 화면 중앙 원이 아니라 상단 로딩바로 통일한다.
  Widget _buildBody(MultiGameState state, MultiInstance? room) {
    Widget content;
    bool showTopBar = false;

    if (_joiningByCode) {
      content = const SizedBox.shrink();
      showTopBar = true;
    } else if (_joinError != null) {
      content = _buildJoinCodeError();
    } else if (state.isLoading) {
      content = const SizedBox.shrink();
      showTopBar = true;
    } else if (room == null) {
      content = _buildJoinOrCreate();
      // 콘텐츠 로딩 중에는 상단 로딩바 표시
      showTopBar = _loadingCharacters;
    } else if (_contentCharacters.isEmpty) {
      if (_charLoadFailed) {
        content = _buildCharLoadError();
      } else {
        content = const SizedBox.shrink();
        showTopBar = true;
      }
    } else {
      content = _buildLobby(room);
    }

    return Stack(
      children: [
        content,
        if (showTopBar)
          Positioned(
            top: 0, left: 0, right: 0,
            child: IgnorePointer(
              child: LinearProgressIndicator(
                color: context.colors.accent,
                backgroundColor: Colors.transparent,
              ),
            ),
          ),
      ],
    );
  }

  /// 코드로 방 참여 실패 시 에러 + 뒤로가기 표시
  Widget _buildJoinCodeError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _joinError ?? '',
            style: TextStyle(color: context.colors.textSecondary),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: context.colors.border),
            ),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  /// 콘텐츠 정보 로딩 실패 시 무한로딩 대신 에러 + 재시도 표시
  Widget _buildCharLoadError() {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.multiLobbyContentLoadError,
            style: TextStyle(color: context.colors.textSecondary),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _loadCharacters,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: context.colors.border),
            ),
            child: Text(
              l10n.retry,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJoinOrCreate() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          TextField(
            controller: _roomNameCtrl,
            maxLength: 30,
            style: TextStyle(color: context.colors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: AppLocalizations.of(context).multiLobbyRoomNameHintOptional,
              hintStyle: TextStyle(color: context.colors.textDisabled, fontSize: 13),
              counterText: '',
              filled: true,
              fillColor: context.colors.inputBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            icon: const Icon(Icons.add),
            label: Text(AppLocalizations.of(context).multiLobbyNewRoom),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: context.colors.accentButton,
              foregroundColor: Colors.white,
            ),
            // 콘텐츠 기본값이 성공적으로 로딩되기 전에는 방을 만들 수 없다.
            // 로딩 실패 시에는 재시도 버튼을 통해 다시 로딩해야 한다.
            onPressed: _contentLoaded ? _createRoom : null,
          ),
          const SizedBox(height: 8),
          // 방 설정 버튼 + 공개/비공개 토글
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: Icon(Icons.settings, color: context.colors.iconSecondary, size: 18),
                  label: Text(
                    AppLocalizations.of(context).multiLobbyRoomSettings,
                    style: TextStyle(color: context.colors.textSecondary),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(40),
                    side: BorderSide(color: context.colors.border),
                  ),
                  onPressed: _contentLoaded ? _showRoomSettings : null,
                ),
              ),
              const SizedBox(width: 8),
              // 배경 이미지 스타일 토글 (애니 ↔ 리얼)
              OutlinedButton.icon(
                icon: Icon(Icons.palette_outlined,
                    color: context.colors.iconSecondary, size: 18),
                label: Text(
                  _imageStyle == 'realistic'
                      ? AppLocalizations.of(context).gameStyleRealistic
                      : AppLocalizations.of(context).gameStyleAnime,
                  style: TextStyle(color: context.colors.textSecondary),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  side: BorderSide(color: context.colors.border),
                ),
                onPressed: () => setState(() => _imageStyle =
                    _imageStyle == 'realistic' ? 'anime' : 'realistic'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: Icon(
                  _isPublic ? Icons.public : Icons.lock_outline,
                  color: context.colors.iconSecondary,
                  size: 18,
                ),
                label: Text(
                  _isPublic
                      ? AppLocalizations.of(context).public
                      : AppLocalizations.of(context).private,
                  style: TextStyle(color: context.colors.textSecondary),
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  side: BorderSide(color: context.colors.border),
                ),
                onPressed: () => setState(() => _isPublic = !_isPublic),
              ),
            ],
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
                    hintStyle: TextStyle(color: context.colors.textDisabled),
                    filled: true,
                    fillColor: context.colors.inputBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  style: TextStyle(
                      color: context.colors.textPrimary, letterSpacing: 2),
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _joinByCode,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2D6BE4),
                  foregroundColor: Colors.white,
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
              Text(AppLocalizations.of(context).multiLobbyAvailableRooms,
                  style: TextStyle(color: context.colors.textTertiary, fontSize: 13)),
              const Spacer(),
              if (_loadingPublicRooms)
                SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: context.colors.textDisabled))
              else
                IconButton(
                  icon: Icon(Icons.refresh, color: context.colors.textDisabled, size: 18),
                  onPressed: _loadPublicRooms,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          if (_publicRooms.isEmpty && !_loadingPublicRooms)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(AppLocalizations.of(context).multiLobbyNoWaitingRooms,
                  style: TextStyle(color: context.colors.textHint, fontSize: 12)),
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
    final roomName = room['room_name'] as String? ?? '';
    final players = (room['room_players'] as Map?)?.length ?? 0;
    final maxPlayers = room['max_players'] as int? ?? 0;
    final gameMode = room['game_mode'] as String? ?? 'sync';
    final l10n = AppLocalizations.of(context);
    final modeLabel = gameMode == 'sync' ? l10n.multiLobbySyncMode : l10n.multiLobbyAsyncMode;
    final modeColor = gameMode == 'sync' ? Colors.blueAccent : Colors.orangeAccent;
    final turnTimeLimit = room['turn_time_limit'] as int? ?? 0;
    final isFull = maxPlayers > 0 && players >= maxPlayers;

    return Card(
      color: context.colors.chipBg,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Row(
          children: [
            if (roomName.isNotEmpty) ...[
              Flexible(
                child: Text(
                  roomName,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              roomCode,
              style: TextStyle(
                color: roomName.isNotEmpty
                    ? context.colors.textTertiary
                    : context.colors.textPrimary,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                fontSize: roomName.isNotEmpty ? 11 : null,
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
            if (turnTimeLimit > 0 && gameMode == 'sync') ...[
              const SizedBox(width: 6),
              Icon(Icons.timer, color: context.colors.textDisabled, size: 11),
              const SizedBox(width: 2),
              Text(
                _formatTimeLimit(turnTimeLimit),
                style: TextStyle(color: context.colors.textDisabled, fontSize: 10),
              ),
            ],
          ],
        ),
        subtitle: Text(
          AppLocalizations.of(context).multiLobbyPlayersCount(
              players.toString(), maxPlayers.toString()),
          style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
        ),
        trailing: ElevatedButton(
          onPressed: isFull
              ? null
              : () async {
                  final ok = await ref
                      .read(multiGameProvider.notifier)
                      .joinRoomById(instanceId);
                  if (!ok && mounted) {
                    final err = ref.read(multiGameProvider).error?.localizedMessage(context) ??
                        AppLocalizations.of(context).multiLobbyJoinFailed;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(err)));
                  }
                  // 이전에 콘텐츠 조회가 실패했다면(비공개 등) 참가자 권한으로 재시도
                  if (ok && mounted) _loadCharacters();
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2D6BE4),
            foregroundColor: Colors.white,
            disabledBackgroundColor: context.colors.divider,
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
          child: Text(isFull
              ? AppLocalizations.of(context).multiLobbyFull
              : AppLocalizations.of(context).multiLobbyEnterButton),
        ),
      ),
    );
  }

  Widget _buildLobby(MultiInstance room) {
    final uid = _myUid ?? '';
    final myPartyId = room.myPartyId(uid);
    final isHost = room.isHost(uid);
    // 캐릭터 선택 요청 진행 중에는 시작/준비 버튼을 비활성화한다.
    // (선택은 백엔드 응답 후에만 확정되므로 응답 전에는 시작/준비 불가)
    final isSelecting = ref.watch(multiGameProvider).isSelectingCharacter;
    // character_selection == "player"인 경우, 모든 파티원이 캐릭터를
    // 선택해야 게임 시작 버튼이 활성화된다. ("random"이면 시작 시 자동 배정)
    final allCharactersSelected = room.characterSelection != 'player' ||
        room.parties.values.every((party) => party.members.values
            .where((m) => m.isActive)
            .every((m) => m.characterId != null));
    final allReady = room.parties.values.every((party) => party.members.values
        .where((m) => m.isActive && m.uid != room.hostUid)
        .every((m) => m.isReady));
    final canStart = isHost &&
        room.status == InstanceStatus.waiting &&
        room.roomPlayers.isNotEmpty &&
        allCharactersSelected &&
        allReady &&
        !isSelecting;

    return Column(
      children: [
        // 방 코드 배너
        Container(
          width: double.infinity,
          padding:
              const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          color: context.colors.chipBg,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  _gameLanguageLabel(room.gameLanguage),
                  style: TextStyle(color: context.colors.textTertiary, fontSize: 11),
                ),
              ),
              if (room.roomName.isNotEmpty || isHost)
                GestureDetector(
                  onTap: isHost ? () => _showRoomNameEditor(room) : null,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            room.roomName.isNotEmpty
                                ? room.roomName
                                : AppLocalizations.of(context).multiLobbySetRoomName,
                            style: TextStyle(
                              color: room.roomName.isNotEmpty
                                  ? context.colors.textPrimary
                                  : context.colors.textDisabled,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isHost) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.edit, color: context.colors.textDisabled, size: 14),
                        ],
                      ],
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${AppLocalizations.of(context).multiLobbyInviteCode}: ',
                    style: TextStyle(color: context.colors.textTertiary),
                  ),
                  Text(
                    room.roomCode,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _copyCode(room.roomCode),
                    child: Icon(Icons.copy,
                        color: context.colors.textDisabled, size: 18),
                  ),
                ],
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
                style: TextStyle(color: context.colors.textSecondary),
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
                  room.gameMode == 'sync'
                      ? AppLocalizations.of(context).multiLobbySyncMode
                      : AppLocalizations.of(context).multiLobbyAsyncMode,
                  style: TextStyle(
                    color: room.gameMode == 'sync'
                        ? Colors.blueAccent
                        : Colors.orangeAccent,
                    fontSize: 11,
                  ),
                ),
              ),
              if (room.turnTimeLimit > 0 && room.gameMode == 'sync') ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: context.colors.chipBg,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.timer, color: context.colors.textTertiary, size: 12),
                      const SizedBox(width: 4),
                      Text(
                        _formatTimeLimit(room.turnTimeLimit),
                        style: TextStyle(color: context.colors.textTertiary, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Icon(
                room.isPublic ? Icons.public : Icons.lock_outline,
                color: context.colors.textTertiary,
                size: 14,
              ),
              const SizedBox(width: 3),
              Text(
                room.isPublic
                    ? AppLocalizations.of(context).public
                    : AppLocalizations.of(context).private,
                style: TextStyle(color: context.colors.textTertiary, fontSize: 11),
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
              ...room.parties.entries.toList().asMap().entries.map((indexed) {
                final partyEntry = indexed.value;
                return _buildPartyCard(
                    room, partyEntry.key, partyEntry.value, uid, myPartyId,
                    indexed.key + 1);
              }),
              const SizedBox(height: 8),
              if (myPartyId == null)
                OutlinedButton.icon(
                  icon: Icon(Icons.group_add,
                      color: context.colors.iconSecondary),
                  label: Text(
                      AppLocalizations.of(context).multiLobbyNewParty,
                      style: TextStyle(color: context.colors.textSecondary)),
                  onPressed: _createParty,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: context.colors.border),
                    minimumSize: const Size.fromHeight(44),
                  ),
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),

        if (myPartyId != null && room.status == InstanceStatus.waiting)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (isHost && !allCharactersSelected)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      AppLocalizations.of(context)
                          .multiLobbyCharacterSelectionPending,
                      style: TextStyle(
                          color: context.colors.warning, fontSize: 12),
                    ),
                  ),
                if (isHost)
                  ElevatedButton(
                    onPressed:
                        canStart ? () => _startGame(room.instanceId) : null,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: context.colors.accentButton,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: context.colors.divider,
                    ),
                    child: Text(
                      AppLocalizations.of(context).multiLobbyStartGame,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  )
                else
                  _buildReadyButton(room, myPartyId),
              ],
            ),
          ),
        if (myPartyId != null && room.status != InstanceStatus.waiting)
          Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              onPressed: null,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                disabledBackgroundColor: context.colors.divider,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: context.colors.textTertiary),
                  ),
                  const SizedBox(width: 8),
                  Text(AppLocalizations.of(context).multiLobbyStartingGame, style: TextStyle(fontSize: 16, color: context.colors.textTertiary)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildReadyButton(MultiInstance room, String partyId) {
    final uid = _myUid ?? '';
    final party = room.parties[partyId];
    final member = party?.members[uid];
    final isReady = member?.isReady ?? false;
    final needsChar = room.characterSelection == 'player' &&
        member?.characterId == null;
    // 캐릭터 선택 응답을 받기 전까지는 준비 완료 불가
    final isSelecting = ref.watch(multiGameProvider).isSelectingCharacter;
    return ElevatedButton.icon(
      onPressed: (needsChar || isSelecting)
          ? null
          : () => ref.read(multiGameProvider.notifier).toggleReady(partyId),
      icon: Icon(isReady ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 20),
      label: Text(
        isReady
            ? AppLocalizations.of(context).multiLobbyReadyComplete
            : AppLocalizations.of(context).multiLobbyReady,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: isReady ? context.colors.successSurface : context.colors.divider,
        disabledBackgroundColor: context.colors.divider,
        foregroundColor: isReady ? context.colors.success : context.colors.textPrimary,
      ),
    );
  }

  Widget _buildIndividualActivityNotice(MultiInstance room) {
    final l10n = AppLocalizations.of(context);
    return Card(
      color: context.colors.infoSurface,
      margin: const EdgeInsets.only(bottom: 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.alt_route,
                    color: context.colors.info, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.multiLobbyIndividualNotice,
                    style: TextStyle(
                        color: context.colors.info, fontSize: 12),
                  ),
                ),
              ],
            ),
            if (room.tempSoloAllowed) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.person,
                      color: context.colors.warning, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.multiLobbyTempSoloNotice,
                      style: TextStyle(
                          color: context.colors.warning, fontSize: 12),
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
      color: context.colors.chipBg,
      margin: const EdgeInsets.only(bottom: 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.rule, color: context.colors.iconSecondary, size: 16),
                const SizedBox(width: 6),
                Text(
                  AppLocalizations.of(context).multiLobbyGameRules,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              room.gameRules,
              style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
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
      color: context.colors.chipBg,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppLocalizations.of(context).multiLobbyNoParty,
                style:
                    TextStyle(color: context.colors.textTertiary, fontSize: 12)),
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
                              TextStyle(color: context.colors.textPrimary),
                        ),
                        backgroundColor: context.colors.chipBg,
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
    int partyIndex,
  ) {
    final isMyParty = myPartyId == partyId;
    final activeMembers = party.members.values
        .where((m) =>
            m.status == MemberStatus.active || m.status == MemberStatus.solo)
        .toList()
      ..sort((a, b) => (a.joinedAt ?? DateTime(9999))
          .compareTo(b.joinedAt ?? DateTime(9999)));
    final isFull = activeMembers.length >= room.partySizeLimit;
    final isLobby = room.status == InstanceStatus.waiting;
    final canJoin = isLobby && !isMyParty && !isFull;
    final pendingVote = party.pendingVote;
    final isJoinVote = pendingVote?.type == VoteType.join;

    return Card(
      color: isMyParty ? context.colors.myPartyBg : context.colors.chipBg,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: isMyParty
            ? BorderSide(color: context.colors.myPartyBorder, width: 1.5)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: isMyParty && party.leaderUid == myUid
                      ? () => _showPartyNameEditor(partyId, partyIndex) : null,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _partyNames[partyId] ??
                            AppLocalizations.of(context)
                                .multiLobbyPartyN(partyIndex.toString()),
                        style: TextStyle(
                            color: context.colors.textPrimary, fontWeight: FontWeight.bold),
                      ),
                      if (isMyParty && party.leaderUid == myUid) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.edit, color: context.colors.textDisabled, size: 14),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${activeMembers.length}/${room.partySizeLimit}',
                  style: TextStyle(
                      color: context.colors.textTertiary, fontSize: 12),
                ),
                const Spacer(),
                if (canJoin)
                  TextButton(
                    onPressed: () => _joinParty(partyId),
                    child: Text(
                        AppLocalizations.of(context).multiLobbyJoinParty,
                        style: TextStyle(
                            color: context.colors.accentButton)),
                  ),
                if (isMyParty && isLobby)
                  TextButton(
                    onPressed: () =>
                        ref.read(multiGameProvider.notifier).leaveParty(),
                    child: Text(
                        AppLocalizations.of(context).multiLobbyLeaveParty,
                        style: TextStyle(color: context.colors.error)),
                  ),
                if (isMyParty)
                  Chip(
                    label: Text(
                        AppLocalizations.of(context).multiLobbyMyParty,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 11)),
                    backgroundColor: context.colors.accentButton,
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
                  color: context.colors.warningSurface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                      color: context.colors.warning.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.how_to_vote,
                        color: context.colors.warning, size: 14),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context)
                            .multiLobbyJoinVotePending,
                        style: TextStyle(
                            color: context.colors.warning, fontSize: 12),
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
            if (isMyParty &&
                room.characterSelection == 'player' &&
                room.status == InstanceStatus.waiting) ...[
              const SizedBox(height: 8),
              _buildCharacterList(room, partyId, party, myUid),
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
    // 별표는 호스트가 아닌 파티 리더(가장 먼저 합류한 멤버)에 표시한다.
    final isLeader = room.parties[partyId]?.leaderUid == member.uid;
    // 랜덤 배정 방에서는 캐릭터를 시작 시 자동 배정하므로 항상 선택완료로 본다.
    final isCharSelected =
        room.characterSelection == 'random' || charId != null;
    Color color = context.colors.chipBg;
    if (member.status == MemberStatus.active && isCharSelected) {
      color = context.colors.successSurface;
    }
    final canKick = !isMe &&
        room.status == InstanceStatus.waiting &&
        room.isHost(_myUid ?? '');

    final showReady = !isLeader && member.isReady && room.status == InstanceStatus.waiting;
    final charName = charId != null ? _charName(charId) : null;
    final showBoth = charName != null && (isMyParty || room.characterSelectionPublic);

    // 닉네임 공개일 때: 캐릭터 이름(닉네임)
    // 내 파티일 때: 닉네임(캐릭터 이름) (기존 동작 유지)
    // 닉네임 비공개(다른 파티)일 때: 캐릭터 이름만 표시
    final String primaryText;
    final String? secondaryText;

    if (room.characterSelection == 'random') {
      primaryText = '$name(${AppLocalizations.of(context).multiLobbyRandomCharLabel})';
      secondaryText = null;
    } else if (showBoth && room.characterSelectionPublic) {
      primaryText = charName!;
      secondaryText = name;
    } else if (showBoth) {
      primaryText = name;
      secondaryText = charName;
    } else if (charName != null) {
      primaryText = charName;
      secondaryText = null;
    } else {
      // 캐릭터 미선택
      primaryText = name;
      secondaryText = null;
    }

    return Chip(
        avatar: isLeader
            ? Icon(Icons.star, color: context.colors.warning, size: 16)
            : showReady
                ? Icon(Icons.check_circle, color: context.colors.success, size: 16)
                : null,
        label: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                primaryText,
                style: TextStyle(
                    color: context.colors.textPrimary, fontSize: 11)),
            if (secondaryText != null)
              Text(
                  secondaryText,
                  style: TextStyle(
                      color: context.colors.textTertiary, fontSize: 10)),
          ],
        ),
        backgroundColor: color,
        side: isMe
            ? BorderSide(color: context.colors.accentButton, width: 1)
            : BorderSide.none,
        deleteIcon: canKick
            ? Icon(Icons.close, size: 16, color: context.colors.error)
            : null,
        onDeleted: canKick ? () => _confirmKick(partyId, member.uid, name) : null,
    );
  }

  void _showRoomNameEditor(MultiInstance room) {
    final ctrl = TextEditingController(text: room.roomName);
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.scaffoldBg,
        title: Text(l10n.multiLobbyRoomNameTitle,
            style: TextStyle(color: context.colors.textPrimary)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 30,
          style: TextStyle(color: context.colors.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.multiLobbyRoomNameInputHint,
            hintStyle: TextStyle(color: context.colors.textDisabled),
            counterText: '',
            filled: true,
            fillColor: context.colors.divider,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel,
                style: TextStyle(color: context.colors.textTertiary)),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(multiGameProvider.notifier).renameRoom(ctrl.text.trim());
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: context.colors.accent,
                foregroundColor: Colors.white),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  void _showPartyNameEditor(String partyId, int partyIndex) {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController(
      text: _partyNames[partyId] ??
          l10n.multiLobbyPartyN(partyIndex.toString()),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.scaffoldBg,
        title: Text(l10n.multiLobbyPartyNameHint,
            style: TextStyle(color: context.colors.textPrimary)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: TextStyle(color: context.colors.textPrimary),
          decoration: InputDecoration(
            hintText: l10n.multiLobbyPartyNameHint,
            hintStyle: TextStyle(color: context.colors.textDisabled),
            filled: true,
            fillColor: context.colors.divider,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel,
                style: TextStyle(color: context.colors.textTertiary)),
          ),
          ElevatedButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isNotEmpty) {
                setState(() => _partyNames[partyId] = name);
                ref.read(multiGameProvider.notifier).renameParty(partyId, name);
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: context.colors.accent,
                foregroundColor: Colors.white),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterList(
      MultiInstance room, String partyId, Party party, String myUid) {
    // 플레이어가 선택 가능한(is_playable) 캐릭터만 노출한다.
    final playableCharacters = _contentCharacters.where((c) {
      final stat = c['static'] as Map<String, dynamic>? ?? {};
      return stat['is_playable'] as bool? ?? true;
    }).toList();
    if (playableCharacters.isEmpty) {
      return const SizedBox.shrink();
    }
    final multiState = ref.watch(multiGameProvider);
    final isSelecting = multiState.isSelectingCharacter;
    final myMember = party.members[myUid];
    final myCharId = myMember?.characterId;

    // 같은 파티의 다른 멤버가 이미 선택한 캐릭터 → 중복 선택 불가
    final takenByOthers = <String, String>{}; // characterId -> uid
    for (final m in party.members.values) {
      if (!m.isActive || m.uid == myUid) continue;
      final cid = m.characterId;
      if (cid != null) takenByOthers[cid] = m.uid;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              AppLocalizations.of(context).multiLobbySelectCharacter,
              style: TextStyle(
                  color: context.colors.textTertiary, fontSize: 12),
            ),
            if (isSelecting) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  color: context.colors.textTertiary,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: playableCharacters.map((c) {
            final cId = c['character_id'] as String? ?? '';
            final stat = c['static'] as Map<String, dynamic>? ?? {};
            final name = stat['name'] as String? ?? cId;
            final selected = cId == myCharId;
            final takenByUid = takenByOthers[cId];
            final taken = takenByUid != null;
            final takenByName = taken
                ? (room.roomPlayers[takenByUid]?.nickname.isNotEmpty == true
                    ? room.roomPlayers[takenByUid]!.nickname
                    : takenByUid.substring(0, 6))
                : null;

            final Color bgColor;
            final Color borderColor;
            final Color textColor;
            if (selected) {
              bgColor = context.colors.accent.withOpacity(0.2);
              borderColor = context.colors.accent;
              textColor = context.colors.accent;
            } else if (taken) {
              bgColor = context.colors.divider.withOpacity(0.4);
              borderColor = context.colors.divider;
              textColor = context.colors.textDisabled;
            } else {
              bgColor = context.colors.divider;
              borderColor = context.colors.divider;
              textColor = context.colors.textTertiary;
            }

            return GestureDetector(
              onTap: (taken || isSelecting)
                  ? null
                  : () => ref
                      .read(multiGameProvider.notifier)
                      .selectCharacter(cId),
              child: Opacity(
                opacity: (isSelecting && !selected) ? 0.5 : 1.0,
                child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (taken) ...[
                      Icon(Icons.lock,
                          size: 11, color: context.colors.textDisabled),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      name,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    if (takenByName != null) ...[
                      const SizedBox(width: 4),
                      Text(
                        '($takenByName)',
                        style: TextStyle(
                          color: context.colors.textDisabled,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              ),
            );
          }).toList(),
        ),
        if (myCharId != null) _buildSelectedCharacterPreview(myCharId),
      ],
    );
  }

  /// 선택한 캐릭터의 이미지 + 소개(static.intro) 미리보기
  Widget _buildSelectedCharacterPreview(String charId) {
    final c = _contentCharacters.firstWhere(
      (c) => c['character_id'] == charId,
      orElse: () => {},
    );
    if (c.isEmpty) return const SizedBox.shrink();
    final stat = c['static'] as Map<String, dynamic>? ?? {};
    final imageUrl = stat['base_image_url'] as String? ?? '';
    final intro = stat['intro'] as String? ?? '';
    final name = stat['name'] as String? ?? charId;
    if (imageUrl.isEmpty && intro.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.colors.chipBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.colors.accent.withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (imageUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                width: 72,
                height: 96,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) =>
                    const SizedBox(width: 72, height: 96),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    color: context.colors.accent,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                if (intro.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    intro,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _confirmKick(String partyId, String targetUid, String targetName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.scaffoldBg,
        title: Text(AppLocalizations.of(context).multiLobbyKickConfirmTitle,
            style: TextStyle(color: context.colors.textPrimary)),
        content: Text(
          AppLocalizations.of(context).multiLobbyKickConfirmContent(targetName),
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context).cancel,
                style: TextStyle(color: context.colors.textTertiary)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(multiGameProvider.notifier).kickMember(partyId, targetUid);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: context.colors.error, foregroundColor: Colors.white),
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
  static const _syncTimeTicks = [300, 600, 1200, 1800, 3600, 7200, 10800, 21600, 43200, 86400];

  int _timeToIndex(int secs) {
    for (var i = _syncTimeTicks.length - 1; i >= 0; i--) {
      if (secs >= _syncTimeTicks[i]) return i;
    }
    return 0;
  }

  late String _gameMode;
  late int _turnTimeLimit;
  late String _timeoutChange;
  late int _partySizeLimit;
  late bool _allowLateJoin;
  late bool _allowPartyChange;
  late String _characterSelection;
  late bool _characterSelectionPublic;

  int get _maxPartySize => widget.maxPlayers < 5 ? widget.maxPlayers : 5;

  @override
  void initState() {
    super.initState();
    _gameMode = widget.gameMode;
    _turnTimeLimit = widget.turnTimeLimit;
    if (_gameMode == 'async') {
      _turnTimeLimit = _turnTimeLimit.clamp(60, 1800);
    } else {
      _turnTimeLimit = _syncTimeTicks[_timeToIndex(_turnTimeLimit)];
    }
    _timeoutChange = widget.timeoutChange;
    _partySizeLimit = widget.partySizeLimit.clamp(1, _maxPartySize);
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
                  color: context.colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.multiLobbyRoomSettings,
                style: TextStyle(
                    color: context.colors.textPrimary,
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
              min: 1, max: _maxPartySize.toDouble(),
              divisions: (_maxPartySize - 1).clamp(1, 9),
              activeColor: context.colors.accent,
              onChanged: (v) => setState(() => _partySizeLimit = v.round()),
            ),

            if (_gameMode == 'sync') ...[
              // 턴 제한 시간
              _sectionLabel(
                  '${l10n.multiLobbyTurnTimeLimit}: ${_turnTimeLimit < 3600 ? l10n.durationMinutesLabel((_turnTimeLimit ~/ 60).toString()) : l10n.durationHoursLabel((_turnTimeLimit ~/ 3600).toString())}'),
              Slider(
                value: _timeToIndex(_turnTimeLimit).toDouble(),
                min: 0,
                max: (_syncTimeTicks.length - 1).toDouble(),
                divisions: _syncTimeTicks.length - 1,
                activeColor: context.colors.accent,
                onChanged: (v) => setState(() => _turnTimeLimit = _syncTimeTicks[v.round()]),
              ),

              // 타임아웃 변화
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
            const SizedBox(height: 6),
            _switchRow(l10n.multiLobbyCharPublic, _characterSelectionPublic,
                (v) => setState(() => _characterSelectionPublic = v)),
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
                    backgroundColor: context.colors.accent,
                    foregroundColor: Colors.white,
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
            style: TextStyle(color: context.colors.textSecondary, fontSize: 13)),
      );

  Widget _modeChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _gameMode == value,
        onSelected: (_) => setState(() {
          _gameMode = value;
          final minTime = _gameMode == 'async' ? 60 : 300;
          final maxTime = _gameMode == 'async' ? 1800 : 86400;
          if (_turnTimeLimit < minTime) _turnTimeLimit = minTime;
          if (_turnTimeLimit > maxTime) _turnTimeLimit = maxTime;
        }),
        selectedColor: context.colors.accent,
        labelStyle: TextStyle(
            color: _gameMode == value ? Colors.white : context.colors.textTertiary),
        backgroundColor: context.colors.divider,
      );

  Widget _timeoutChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _timeoutChange == value,
        onSelected: (_) => setState(() => _timeoutChange = value),
        selectedColor: context.colors.accent,
        labelStyle: TextStyle(
            color:
                _timeoutChange == value ? Colors.white : context.colors.textTertiary),
        backgroundColor: context.colors.divider,
      );

  Widget _charSelChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _characterSelection == value,
        onSelected: (_) => setState(() => _characterSelection = value),
        selectedColor: context.colors.accent,
        labelStyle: TextStyle(
            color:
                _characterSelection == value ? Colors.white : context.colors.textTertiary),
        backgroundColor: context.colors.divider,
      );

  Widget _switchRow(String label, bool value, ValueChanged<bool> onChanged) =>
      Row(
        children: [
          Expanded(
            child: Text(label,
                style:
                    TextStyle(color: context.colors.textSecondary, fontSize: 13)),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: context.colors.accent,
          ),
        ],
      );
}
