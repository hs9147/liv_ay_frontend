import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../models/event_enums.dart';
import '../models/game_scene.dart';
import '../providers/game_state_provider.dart';
import '../providers/user_provider.dart';
import '../services/audio_manager.dart';
import '../widgets/fullscreen_media_overlay.dart';
import '../widgets/multi_player_status_bar.dart';
import '../widgets/rating_stars.dart';
import 'store_screen.dart';

class GameplayScreen extends ConsumerStatefulWidget {
  final String contentId;
  final String sessionId;
  final Map<String, dynamic>? initialScene;
  final List<String> initialUnlockedCharacters;
  // ── 멀티플레이어 전용 ─────────────────────────────────────────
  final bool isMulti;
  final List<String> multiPlayers;
  final String? hostUid;
  final String? myUid;
  final String? conflictResolution; // 'host' | 'majority' | 'first'

  const GameplayScreen({
    super.key,
    required this.contentId,
    required this.sessionId,
    this.initialScene,
    this.initialUnlockedCharacters = const [],
    this.isMulti = false,
    this.multiPlayers = const [],
    this.hostUid,
    this.myUid,
    this.conflictResolution,
  });

  @override
  ConsumerState<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends ConsumerState<GameplayScreen>
    with WidgetsBindingObserver {
  final TextEditingController _inputController = TextEditingController();

  // Local UI-only state (not in notifier)
  bool _isGeneratingMedia = false;
  bool _isGeneratingVideo = false;
  bool _isRatingPopupOpen = false;
  // 현재 배경 URL — 세션 시작 시 서버 값, 이미지/비디오 생성 시 교체
  String _currentBgUrl = '';
  // 화풍 선택
  List<Map<String, dynamic>> _imageStyles = const [];
  String _selectedStyle = 'anime';
  // 멀티플레이어 Firestore 구독
  StreamSubscription<DocumentSnapshot>? _firestoreSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _loadImageStyles();
    _loadSavedStyle();
    if (widget.isMulti) _subscribeFirestore();
    Future.microtask(() async {
      final notifier = ref.read(gameStateProvider.notifier);
      notifier.initFromWidgetProps(
        widget.sessionId,
        widget.contentId,
        widget.initialScene,
        widget.initialUnlockedCharacters,
      );
      notifier.loadCharacterNames(widget.contentId);
      // 이어하기: initialScene 없으면 /next 호출로 현재 씬 로드
      // 멀티: initialScene 없을 때는 Firestore Stream이 씬을 전달하므로 /next 호출 불필요
      if (widget.initialScene == null && !widget.isMulti) {
        await notifier.applyAction();
      }
      // 새 세션/이어하기 공통: currentScene의 배경 URL로 세팅
      if (mounted) {
        final bgUrl =
            ref.read(gameStateProvider).currentScene?.backgroundImageUrl ?? '';
        if (bgUrl.isNotEmpty) setState(() => _currentBgUrl = bgUrl);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inputController.dispose();
    _firestoreSub?.cancel();
    super.dispose();
  }

  // ── 멀티플레이어 Firestore 구독 ───────────────────────────────

  void _subscribeFirestore() {
    _firestoreSub = FirebaseFirestore.instance
        .collection('gameSessions')
        .doc(widget.sessionId)
        .snapshots()
        .listen((snapshot) {
      if (!mounted || !snapshot.exists) return;
      final data = snapshot.data()!;

      // action_queue 업데이트
      final queue =
          List<String>.from(data['action_queue'] as List? ?? []);
      ref.read(gameStateProvider.notifier).updateActionQueue(queue);

      // 대기 중일 때 current_scene이 ready가 되면 장면 적용
      final isWaiting = ref.read(gameStateProvider).isWaiting;
      if (!isWaiting) return;

      final sceneData =
          data['current_scene'] as Map<String, dynamic>?;
      final sceneStatus = sceneData?['status'] as String?;

      if (sceneStatus == 'ready' && sceneData != null) {
        ref
            .read(gameStateProvider.notifier)
            .applySceneFromFirestore(sceneData);
        final bgUrl =
            sceneData['background_image_url'] as String? ?? '';
        if (bgUrl.isNotEmpty && mounted) {
          setState(() => _currentBgUrl = bgUrl);
        }
      }
    });
  }

  // ── 게임 종료 ────────────────────────────────────────────

  Future<void> _confirmEndGame() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('게임 종료',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          '지금 종료하면 원작 일치율을 확인할 수 있습니다.\n정말 종료하시겠습니까?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('계속 플레이',
                style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('종료'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final result = await ref.read(gameStateProvider.notifier).endGame();
      if (!mounted) return;
      if (result != null) _showMatchResultDialog(result);
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '오류가 발생했습니다.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  void _showMatchResultDialog(Map<String, dynamic> result) {
    final rate =
        (result['match_rate'] as num?)?.toStringAsFixed(1) ?? '—';
    final msg = result['message'] as String? ?? '';
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('원작 일치율',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$rate%',
              style: const TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: Colors.purpleAccent,
              ),
            ),
            const SizedBox(height: 8),
            Text(msg,
                style: const TextStyle(color: Colors.white70),
                textAlign: TextAlign.center),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  // ── 선택지 카드 ────────────────────────────────────────────

  Widget _buildChoiceCard(Choice choice, bool isWaitingAI) {
    Color badgeColor;
    String badgeLabel;
    if (choice.choiceType == 'conservative') {
      badgeColor = Colors.green;
      badgeLabel = '🟢 안정';
    } else if (choice.choiceType == 'progressive') {
      badgeColor = Colors.red;
      badgeLabel = '🔴 모험';
    } else {
      badgeColor = Colors.blue;
      badgeLabel = '➡️ 이동';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isWaitingAI
                    ? null
                    : () => ref
                        .read(gameStateProvider.notifier)
                        .applyAction(choiceId: choice.id),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.50),
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(
                      vertical: 14, horizontal: 16),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeLabel,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        choice.text,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 15),
                      ),
                    ),
                    const Text('🪙 2',
                        style: TextStyle(
                            color: Colors.white, fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: isWaitingAI ? null : () => _showHint(choice),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lightbulb,
                      color: isWaitingAI ? Colors.grey : Colors.amber,
                      size: 20),
                  Text('🪙 1',
                      style: TextStyle(
                          color: isWaitingAI ? Colors.grey : Colors.white,
                          fontSize: 10)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showHint(Choice choice) async {
    try {
      final res = await apiClient.getChoiceHint(widget.sessionId, choice.id);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title:
              const Text('💡 힌트', style: TextStyle(color: Colors.white)),
          content: Text(
            res['hint'] as String? ?? '',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('확인'),
            ),
          ],
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final code = e.response?.statusCode;
      final msg =
          code == 402 ? '코인이 부족합니다.' : '힌트를 가져올 수 없습니다.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  // ── 화풍 로드/저장 ─────────────────────────────────────────

  static const _stylePrefKey = 'game_scene_style';
  static const _fallbackStyles = [
    {'id': 'anime', 'label': '애니'},
    {'id': 'webtoon', 'label': '웹툰'},
    {'id': 'semi_realistic', 'label': '세미리얼'},
    {'id': 'realistic', 'label': '리얼'},
  ];

  Future<void> _loadImageStyles() async {
    try {
      final res = await apiClient.getImageStyles();
      final list = (res['styles'] as List?) ?? [];
      if (mounted && list.isNotEmpty) {
        setState(() =>
            _imageStyles = list.cast<Map<String, dynamic>>());
      }
    } catch (_) {
      if (mounted && _imageStyles.isEmpty) {
        setState(() => _imageStyles =
            List<Map<String, dynamic>>.from(_fallbackStyles));
      }
    }
  }

  Future<void> _loadSavedStyle() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_stylePrefKey) ?? 'anime';
    if (mounted) setState(() => _selectedStyle = saved);
  }

  Future<void> _saveStyle(String style) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stylePrefKey, style);
  }

  // ── 이미지/영상 생성 ────────────────────────────────────────

  Future<String?> _showStylePickerDialog() {
    final styles = _imageStyles.isNotEmpty
        ? _imageStyles
        : List<Map<String, dynamic>>.from(_fallbackStyles);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('화풍 선택',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in styles)
              ListTile(
                dense: true,
                title: Text(
                  s['label'] as String? ?? s['id'] as String? ?? '',
                  style: const TextStyle(color: Colors.white),
                ),
                trailing: _selectedStyle == (s['id'] as String? ?? '')
                    ? const Icon(Icons.check,
                        color: Colors.purpleAccent, size: 18)
                    : null,
                onTap: () => Navigator.pop(ctx, s['id'] as String?),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소',
                style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }

  void _showGeneratedMediaDialog({
    required String url,
    String thumbnailUrl = '',
    required bool isVideo,
  }) {
    FullscreenMediaOverlay.show(
      context: context,
      url: url,
      thumbnailUrl: thumbnailUrl,
      isVideo: isVideo,
    );
  }

  void _showVideoErrorDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('생성 실패',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          '영상 생성에 실패했습니다.\n보석이 자동으로 환불되었습니다.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기',
                style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _generateSceneVideo();
            },
            child: const Text('재시도'),
          ),
        ],
      ),
    );
  }

  Future<void> _generateSceneImage() async {
    setState(() => _isGeneratingMedia = true);
    try {
      final sceneId =
          ref.read(gameStateProvider).currentScene?.sceneId ?? 'scene';
      final res = await apiClient.generateSceneImage(
        sessionId: widget.sessionId,
        sceneId: sceneId,
        style: _selectedStyle,
      );
      if (!mounted) return;
      final url = res['image_url'] as String? ?? '';
      if (url.isNotEmpty) setState(() => _currentBgUrl = url);
      final gemBalance = res['gem_balance'] as int?;
      if (gemBalance != null) {
        ref.read(userProvider.notifier).updateBalance(gem: gemBalance);
      }
      _showGeneratedMediaDialog(url: url, isVideo: false);
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.error is ApiException &&
          (e.error as ApiException).statusCode == 402) {
        _showStorePopup('보석이 부족합니다. 상점으로 이동할까요?');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('이미지 생성에 실패했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingMedia = false);
    }
  }

  Future<void> _generateSceneVideo() async {
    setState(() => _isGeneratingVideo = true);
    try {
      final sceneId =
          ref.read(gameStateProvider).currentScene?.sceneId ?? 'scene';
      final res = await apiClient.generateSceneVideo(
        sessionId: widget.sessionId,
        sceneId: sceneId,
        style: _selectedStyle,
      );
      if (!mounted) return;
      final videoUrl = res['video_url'] as String? ?? '';
      final thumbnailUrl = res['thumbnail_url'] as String? ?? '';
      // 키프레임 이미지를 배경으로 즉시 반영
      if (thumbnailUrl.isNotEmpty) setState(() => _currentBgUrl = thumbnailUrl);
      final gemBalance = res['gem_balance'] as int?;
      if (gemBalance != null) {
        ref.read(userProvider.notifier).updateBalance(gem: gemBalance);
      }
      _showGeneratedMediaDialog(
          url: videoUrl, thumbnailUrl: thumbnailUrl, isVideo: true);
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.error is ApiException &&
          (e.error as ApiException).statusCode == 402) {
        _showStorePopup('보석이 부족합니다. 상점으로 이동할까요?');
      } else {
        _showVideoErrorDialog();
      }
    } finally {
      if (mounted) setState(() => _isGeneratingVideo = false);
    }
  }

  Widget _buildStyleChip() {
    final styles = _imageStyles.isNotEmpty
        ? _imageStyles
        : List<Map<String, dynamic>>.from(_fallbackStyles);
    final currentLabel = styles
        .firstWhere(
          (s) => (s['id'] as String?) == _selectedStyle,
          orElse: () => {'id': _selectedStyle, 'label': _selectedStyle},
        )['label'] as String? ??
        _selectedStyle;
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          final style = await _showStylePickerDialog();
          if (style != null && mounted) {
            setState(() => _selectedStyle = style);
            _saveStyle(style);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.palette_outlined,
                  color: Colors.purpleAccent, size: 14),
              const SizedBox(width: 4),
              Text(currentLabel,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 11)),
              const SizedBox(width: 2),
              const Icon(Icons.arrow_drop_down,
                  color: Colors.white38, size: 14),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoGenButton(bool isWaitingAI) {
    final disabled =
        _isGeneratingMedia || _isGeneratingVideo || isWaitingAI;
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: disabled ? null : _generateSceneVideo,
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isGeneratingVideo)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      color: Colors.cyanAccent, strokeWidth: 2),
                )
              else
                Icon(Icons.videocam_outlined,
                    color: disabled ? Colors.white24 : Colors.cyanAccent,
                    size: 18),
              const SizedBox(width: 4),
              Text(
                _isGeneratingVideo ? '최대 5분...' : '10💎',
                style: TextStyle(
                    color: disabled ? Colors.white24 : Colors.white70,
                    fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaGenButton({
    required IconData icon,
    required String cost,
    required VoidCallback? onTap,
  }) {
    final disabled = onTap == null;
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  color: disabled ? Colors.white24 : Colors.cyanAccent,
                  size: 18),
              const SizedBox(width: 4),
              Text(cost,
                  style: TextStyle(
                      color: disabled ? Colors.white24 : Colors.white70,
                      fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }

  // ── 헬퍼 다이얼로그들 ────────────────────────────────────────

  void _showRatingDialogSafe() {
    if (_isRatingPopupOpen) return;
    setState(() => _isRatingPopupOpen = true);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text(
          '이 이야기, 마음에 드시나요?',
          style: TextStyle(color: Colors.white),
        ),
        content: RatingStarsWidget(
          contentId: widget.contentId,
          onRated: () {
            Future.delayed(const Duration(milliseconds: 500), () {
              if (dialogContext.mounted &&
                  Navigator.canPop(dialogContext)) {
                Navigator.pop(dialogContext);
              }
            });
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (dialogContext.mounted &&
                  Navigator.canPop(dialogContext)) {
                Navigator.pop(dialogContext);
              }
            },
            child:
                const Text('나중에', style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
    ).then((_) {
      if (mounted) setState(() => _isRatingPopupOpen = false);
    });
  }

  void _showStorePopup(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('알림'),
        content:
            Text(message, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('취소')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const StoreScreen()));
            },
            child: const Text('충전하기'),
          )
        ],
      ),
    );
  }

  void _showDebugSheet() {
    final debugState = ref.read(gameStateProvider).debugState;
    final worldState = debugState['world_state'] as Map? ?? {};
    final charStates = debugState['char_states'] as Map? ?? {};

    final ct = worldState['current_time'];
    String timeStr;
    if (ct is Map) {
      timeStr = [ct['year'], ct['date'], ct['day_of_week'], ct['time_period']]
          .where((v) => v != null && v.toString().isNotEmpty)
          .join(' ');
    } else {
      timeStr = ct?.toString() ?? '';
    }
    final site = worldState['current_site'] as Map?;
    final region = site?['region']?.toString() ?? '';
    final place = site?['place']?.toString() ?? '';

    final eventsState = (worldState['events'] as Map?) ?? {};
    final activeIds = List<String>.from(worldState['active_event_ids'] ?? []);
    final finishedIds = List<String>.from(worldState['finished_event_ids'] ?? []);
    final possibleIds = List<String>.from(worldState['possible_event_ids'] ?? []);

    final stageNames = EventStage.values.map((s) => s.label).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        maxChildSize: 0.92,
        minChildSize: 0.35,
        expand: false,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(16),
          children: [
            const Center(
              child: Text('🛠 디버그 정보',
                  style: TextStyle(color: Colors.cyanAccent,
                      fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            const SizedBox(height: 12),
            _debugSection('시간/장소', [
              '시간: ${timeStr.isEmpty ? "미설정" : timeStr}',
              '장소: ${[region, place].where((s) => s.isNotEmpty).join(' > ').isEmpty ? "미설정" : [region, place].where((s) => s.isNotEmpty).join(' > ')}',
            ]),
            const SizedBox(height: 10),
            _debugSection('사건 현황', [
              for (final entry in eventsState.entries)
                () {
                  final ev = entry.value as Map? ?? {};
                  final stageRaw = (ev['stage'] as num?)?.toDouble() ?? 0.0;
                  final stageIdx = stageRaw.floor().clamp(0, stageNames.length - 1);
                  final stageName = stageNames[stageIdx];
                  final summariesCount =
                      (ev['stage_summaries'] as List?)?.length ?? 0;
                  final flag = activeIds.contains(entry.key)
                      ? '🟡 활성'
                      : finishedIds.contains(entry.key)
                          ? '✅ 완료'
                          : possibleIds.contains(entry.key)
                              ? '🔵 가능'
                              : '⚪ 미시작';
                  return '$flag [${entry.key}] $stageName(${stageRaw.toStringAsFixed(1)}) 요약${summariesCount}개';
                }(),
              if (possibleIds.isNotEmpty)
                '발생가능: ${possibleIds.join(", ")}',
            ]),
            const SizedBox(height: 10),
            _debugSection('캐릭터 상태', [
              for (final entry in charStates.entries)
                () {
                  final cs = entry.value as Map? ?? {};
                  final emotion = cs['emotion'] as Map? ?? {};
                  final mental = cs['mental'] as Map? ?? {};
                  final physical = cs['physical'] as Map? ?? {};
                  final location = cs['location'] as Map?;
                  final emoStr = emotion.entries.map((e) => '${e.key}:${e.value}').join('/');
                  final menStr = mental.entries.map((e) => '${e.key}:${e.value}').join('/');
                  final phyStr = physical.entries.map((e) => '${e.key}:${e.value}').join('/');
                  final locStr = location != null
                      ? [location['region'], location['place']]
                          .where((v) => v != null && v.toString().isNotEmpty)
                          .join(' > ')
                      : '';
                  final parts = [
                    if (emoStr.isNotEmpty) '감정($emoStr)',
                    if (menStr.isNotEmpty) '정신($menStr)',
                    if (phyStr.isNotEmpty) '신체($phyStr)',
                    if (locStr.isNotEmpty) '위치($locStr)',
                  ];
                  return '${entry.key}: ${parts.join(' / ')}';
                }(),
            ]),
            const SizedBox(height: 10),
            _debugSection('오디오', [
              () {
                final bgm = debugState['bgm_hint'] as Map?;
                if (bgm == null) return '🎵 BGM: 없음';
                final trackType = bgm['track_type'] ?? 'unknown';
                final url = bgm['url'] as String? ?? '';
                final shortUrl = url.length > 30
                    ? '...${url.substring(url.length - 30)}'
                    : url;
                final action = bgm['action'] ?? 'play';
                return '🎵 BGM: [$trackType] $shortUrl ($action)';
              }(),
              () {
                final sfx = (debugState['sfx_hints'] as List? ?? []);
                return '🔊 SFX: ${sfx.isEmpty ? "없음" : sfx.join(", ")}';
              }(),
              () {
                final tts = (debugState['tts_configs'] as List? ?? []);
                if (tts.isEmpty) return '🗣 TTS: 없음';
                return tts.map((t) {
                  final charId = t['character_id'] ?? '';
                  final vp = t['voice_profile'] as Map?;
                  if (vp == null) return '🗣 TTS: $charId (기본)';
                  return '🗣 TTS: $charId tone=${vp['tone']} pitch=${vp['pitch']} speed=${vp['speed']}';
                }).join('\n');
              }(),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _debugSection(String title, List<String> lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
                fontSize: 13)),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: lines
                .map((l) => Text(l,
                    style: const TextStyle(
                        color: Colors.white60, fontSize: 12, height: 1.6)))
                .toList(),
          ),
        ),
      ],
    );
  }

  // ── build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameStateProvider);
    final activeScene = gameState.currentScene;
    // 멀티 대기 중이면 선택지 비활성
    final isMultiWaiting = widget.isMulti && gameState.isWaiting;
    final isWaitingAI = gameState.isProcessing || isMultiWaiting;

    // 에러/레이팅 리스너 — build에서 호출해야 ref.listen이 정상 작동함
    ref.listen<GameState>(gameStateProvider, (prev, next) {
      final error = next.fatalError;
      if (error != null && error != prev?.fatalError) {
        switch (error) {
          case GameErrorType.insufficientCoin:
            _showStorePopup('코인이 부족합니다. 상점으로 이동할까요?');
          case GameErrorType.insufficientGem:
            _showStorePopup('보석이 부족합니다. 상점으로 이동할까요?');
          case GameErrorType.rateLimit:
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                  content: Text('요청 한도 초과입니다. 잠시 후 다시 시도해 주세요.')),
            );
          case GameErrorType.firstPolicyRejected:
            if (widget.isMulti &&
                widget.conflictResolution == 'first') {
              // 선착순 정책: 다른 플레이어가 먼저 제출 → 대기 상태로 전환
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content:
                        Text('다른 플레이어가 먼저 선택했습니다.')),
              );
              ref.read(gameStateProvider.notifier).setWaiting();
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('권한이 없습니다.')),
              );
            }
          case GameErrorType.network:
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('네트워크 오류가 발생했습니다.')),
            );
        }
      }
      if (next.shouldShowRating && !(prev?.shouldShowRating ?? false)) {
        _showRatingDialogSafe();
      }
    });

    if (activeScene == null) {
      return const Scaffold(
        body: Center(
            child: CircularProgressIndicator(
                color: Colors.purpleAccent)),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          // 1층: 배경 이미지 (없으면 검정)
          Positioned.fill(
            child: _currentBgUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: _currentBgUrl,
                    cacheKey: _currentBgUrl.hashCode.toString(),
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) =>
                        const ColoredBox(color: Colors.black),
                  )
                : const ColoredBox(color: Colors.black),
          ),

          // 2층: 캐릭터
          ...activeScene.charactersOnScene
              .where((char) => char.imageUrl.isNotEmpty)
              .map((char) => _buildCharacterStage(char)),

          // 3층: 텍스트/UI (전체 스크롤)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                // SafeArea + 버튼 높이(~44) 아래까지 확장
                maxHeight: MediaQuery.of(context).size.height
                    - MediaQuery.of(context).padding.top
                    - 44,
              ),
              child: SingleChildScrollView(
                child: Container(
                  color: Colors.transparent,
                  padding: const EdgeInsets.all(16).copyWith(bottom: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (activeScene.situation.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            activeScene.situation,
                            style: const TextStyle(
                                color: Colors.white70,
                                fontStyle: FontStyle.italic),
                            textAlign: TextAlign.center,
                          ),
                        ),

                      if (activeScene.outcomeDescription != null &&
                          activeScene.outcomeDescription!.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: Colors.amber.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            activeScene.outcomeDescription!,
                            style: const TextStyle(
                                color: Colors.amber,
                                fontSize: 13,
                                fontStyle: FontStyle.italic),
                            textAlign: TextAlign.center,
                          ),
                        ),

                      if (activeScene.dialogue.isNotEmpty)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Colors.purpleAccent
                                    .withValues(alpha: 0.5)),
                          ),
                          child: Stack(
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 32),
                                child: Text(
                                  activeScene.dialogue,
                                  style: const TextStyle(
                                      color: Colors.white70,
                                      fontStyle: FontStyle.italic),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              Positioned(
                                right: 0,
                                top: 0,
                                child: GestureDetector(
                                  onTap: () =>
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(const SnackBar(
                                              content: Text(
                                                  '음성 지원 준비 중입니다.'))),
                                  child: const Icon(
                                      Icons.volume_up_outlined,
                                      color: Colors.white38,
                                      size: 18),
                                ),
                              ),
                            ],
                          ),
                        ),

                      if ((activeScene.choices?.isNotEmpty ?? false) &&
                          !isWaitingAI)
                        ...activeScene.choices!.map(
                          (choice) => _buildChoiceCard(choice, isWaitingAI),
                        ),

                      // 멀티: 충돌 해결 정책 힌트
                      if (widget.isMulti &&
                          widget.conflictResolution != null &&
                          !isMultiWaiting)
                        _buildConflictHint(widget.conflictResolution!),

                      const SizedBox(height: 8),

                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputController,
                              enabled: !isWaitingAI,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: '직접 입력 (🪙 10)',
                                hintStyle: const TextStyle(
                                    color: Colors.white),
                                filled: true,
                                fillColor: Colors.black.withValues(alpha: 0.85),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              onSubmitted: (text) {
                                if (text.trim().isNotEmpty && !isWaitingAI) {
                                  _inputController.clear();
                                  ref
                                      .read(gameStateProvider.notifier)
                                      .applyAction(customText: text.trim());
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: isWaitingAI
                                  ? Colors.grey.shade900
                                  : Colors.purpleAccent
                                      .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: IconButton(
                              icon: Icon(
                                Icons.send,
                                color: isWaitingAI
                                    ? Colors.white38
                                    : Colors.purpleAccent,
                              ),
                              onPressed: isWaitingAI
                                  ? null
                                  : () {
                                      final text =
                                          _inputController.text.trim();
                                      if (text.isNotEmpty) {
                                        _inputController.clear();
                                        ref
                                            .read(gameStateProvider.notifier)
                                            .applyAction(customText: text);
                                      }
                                    },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 4층: AI 로딩 오버레이
          if (isWaitingAI)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.6),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                          color: Colors.purpleAccent),
                      SizedBox(height: 20),
                      Text(
                        'AI가 이야기를 이어가고 있습니다...',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 5층: 화풍 선택 + 이미지/영상 생성 버튼 (좌상단)
          Positioned(
            top: 0,
            left: 16,
            child: SafeArea(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 화풍 선택 칩
                  _buildStyleChip(),
                  const SizedBox(width: 6),
                  _buildMediaGenButton(
                    icon: Icons.image_outlined,
                    cost: '2💎',
                    onTap: (_isGeneratingMedia ||
                            _isGeneratingVideo ||
                            isWaitingAI)
                        ? null
                        : _generateSceneImage,
                  ),
                  const SizedBox(width: 6),
                  _buildVideoGenButton(isWaitingAI),
                  if (_isGeneratingMedia) ...[
                    const SizedBox(width: 6),
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          color: Colors.cyanAccent, strokeWidth: 2),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 6층: 게임 종료 + 디버그 버튼 (우상단)
          Positioned(
            top: 0,
            right: 16,
            child: SafeArea(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Material(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _showDebugSheet,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bug_report_outlined,
                                color: Colors.cyanAccent, size: 18),
                            SizedBox(width: 4),
                            Text('디버그',
                                style: TextStyle(
                                    color: Colors.cyanAccent,
                                    fontSize: 11)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: (gameState.isEndingGame || isWaitingAI)
                          ? null
                          : _confirmEndGame,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.flag_outlined,
                              color: (gameState.isEndingGame ||
                                      isWaitingAI)
                                  ? Colors.white24
                                  : Colors.redAccent,
                              size: 18,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '종료',
                              style: TextStyle(
                                color: (gameState.isEndingGame ||
                                        isWaitingAI)
                                    ? Colors.white24
                                    : Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 7층: 멀티 플레이어 상태바 (최상단)
          if (widget.isMulti)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: MultiPlayerStatusBar(
                  players: widget.multiPlayers,
                  actionQueue: gameState.actionQueue,
                  myUid: widget.myUid ?? '',
                ),
              ),
            ),

          // 8층: 멀티 대기 오버레이 (플레이어 제출 대기 중)
          if (isMultiWaiting)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.65),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(
                          color: Colors.purpleAccent),
                      const SizedBox(height: 20),
                      const Text(
                        '다른 플레이어의 제출을 기다리는 중...',
                        style: TextStyle(
                            color: Colors.white, fontSize: 15),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${gameState.actionQueue.length}/${widget.multiPlayers.length}명 제출 완료',
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── 멀티: 충돌 해결 정책 힌트 ─────────────────────────────────

  Widget _buildConflictHint(String resolution) {
    String icon;
    String text;
    switch (resolution) {
      case 'host':
        icon = '👑';
        text = '호스트의 선택이 결과를 결정합니다.';
      case 'majority':
        icon = '🗳';
        text = '전원 제출 후 가장 많은 선택이 확정됩니다.';
      case 'first':
        icon = '⚡';
        text = '가장 먼저 제출한 플레이어의 선택이 확정됩니다.';
      default:
        return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$icon $text',
        style: const TextStyle(color: Colors.white38, fontSize: 12),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildCharacterStage(CharacterOnScene char) {
    Alignment targetAlignment;
    double baseScale = 1.0;

    switch (char.position) {
      case 'far_left':
        targetAlignment = const Alignment(-1.0, 1.0);
        baseScale = 0.85;
        break;
      case 'left':
        targetAlignment = const Alignment(-0.5, 1.0);
        break;
      case 'right':
        targetAlignment = const Alignment(0.5, 1.0);
        break;
      case 'far_right':
        targetAlignment = const Alignment(1.0, 1.0);
        baseScale = 0.85;
        break;
      case 'center':
      default:
        targetAlignment = const Alignment(0.0, 1.0);
    }

    double shakeY = 0.0;
    double scaleMod = 1.0;
    double rotationTurns = 0.0;

    List<double> colorMatrix = [
      1, 0, 0, 0, 0,
      0, 1, 0, 0, 0,
      0, 0, 1, 0, 0,
      0, 0, 0, 1, 0,
    ];

    switch (char.mood) {
      case 'angry':
        shakeY = -20.0;
        colorMatrix = [
          1.2, 0.0, 0.0, 0.0, 30.0,
          0.0, 0.8, 0.0, 0.0, 0.0,
          0.0, 0.0, 0.8, 0.0, 0.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
        break;
      case 'sad':
      case 'gloomy':
        shakeY = 15.0;
        colorMatrix = [
          0.6, 0.0, 0.0, 0.0, 0.0,
          0.0, 0.6, 0.0, 0.0, 0.0,
          0.0, 0.0, 0.6, 0.0, 0.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
        break;
      case 'surprised':
        scaleMod = 1.15;
        shakeY = -15.0;
        break;
      case 'suspicious':
        rotationTurns = 0.02;
        colorMatrix = [
          0.85, 0.0, 0.0, 0.0, 0.0,
          0.0, 0.85, 0.0, 0.0, 0.0,
          0.0, 0.0, 0.85, 0.0, 0.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
        break;
      case 'shy':
        rotationTurns = -0.01;
        colorMatrix = [
          1.1, 0.0, 0.0, 0.0, 15.0,
          0.0, 0.9, 0.0, 0.0, 0.0,
          0.0, 0.0, 0.9, 0.0, 0.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
        break;
    }

    final double finalScale = baseScale * scaleMod;

    return AnimatedAlign(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOutCubic,
      alignment: targetAlignment,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        transform: Matrix4.translationValues(0, shakeY, 0),
        child: AnimatedScale(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutBack,
          scale: finalScale,
          child: AnimatedRotation(
            duration: const Duration(milliseconds: 300),
            turns: rotationTurns,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: 1.0,
              child: ColorFiltered(
                colorFilter: ColorFilter.matrix(colorMatrix),
                child: char.imageUrl.isEmpty
                    ? const Icon(Icons.person,
                        size: 200, color: Colors.white24)
                    : CachedNetworkImage(
                        imageUrl: char.imageUrl,
                        cacheKey: char.characterId,
                        height:
                            MediaQuery.of(context).size.height * 0.65,
                        fit: BoxFit.contain,
                        errorWidget: (_, __, ___) => const Icon(
                          Icons.person_off,
                          size: 200,
                          color: Colors.white24,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
