import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/event_enums.dart';
import '../models/game_scene.dart';
import '../providers/game_state_provider.dart';
import '../services/audio_manager.dart';
import '../widgets/rating_stars.dart';
import 'store_screen.dart';

class GameplayScreen extends ConsumerStatefulWidget {
  final String contentId;
  final String sessionId;
  final Map<String, dynamic>? initialScene;
  final List<String> initialUnlockedCharacters;

  const GameplayScreen({
    super.key,
    required this.contentId,
    required this.sessionId,
    this.initialScene,
    this.initialUnlockedCharacters = const [],
  });

  @override
  ConsumerState<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends ConsumerState<GameplayScreen>
    with WidgetsBindingObserver {
  final TextEditingController _inputController = TextEditingController();

  // Local UI-only state (not in notifier)
  bool _isGeneratingMedia = false;
  bool _isRatingPopupOpen = false;
  // 현재 배경 URL — 세션 시작 시 서버 값, 이미지 생성 시 교체
  String _currentBgUrl = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentBgUrl =
        widget.initialScene?['background_image_url'] as String? ?? '';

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
      if (widget.initialScene == null) {
        await notifier.applyAction();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inputController.dispose();
    super.dispose();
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
                  backgroundColor: Colors.white10,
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
                            color: Colors.white38, fontSize: 11)),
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
                  Icon(Icons.lightbulb_outline,
                      color: isWaitingAI ? Colors.grey : Colors.amber,
                      size: 20),
                  Text('🪙 1',
                      style: TextStyle(
                          color: isWaitingAI ? Colors.grey : Colors.white54,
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

  // ── 이미지/영상 생성 ────────────────────────────────────────

  Future<String?> _showStylePickerDialog() {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('이미지 스타일 선택',
            style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in [
              ('anime', '애니메이션'),
              ('watercolor', '수체화'),
              ('sketch', '스케치'),
              ('realistic', '실사'),
            ])
              ListTile(
                dense: true,
                title: Text(entry.$2,
                    style: const TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(ctx, entry.$1),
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

  void _showGeneratedMediaDialog(
      {required String url, required bool isVideo}) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        contentPadding: const EdgeInsets.all(12),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isVideo && url.isNotEmpty)
              Image.network(
                url,
                height: 280,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image,
                    size: 64,
                    color: Colors.white24),
              )
            else
              Container(
                height: 180,
                color: const Color(0xFF2A2A3E),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                          isVideo ? Icons.videocam : Icons.image,
                          color: Colors.cyanAccent,
                          size: 56),
                      const SizedBox(height: 8),
                      Text(
                        isVideo
                            ? '영상이 생성되었습니다.'
                            : '이미지가 생성되었습니다.',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('URL 복사'),
                  style: TextButton.styleFrom(
                      foregroundColor: Colors.cyanAccent),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: url));
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('URL이 복사되었습니다.')),
                      );
                    }
                  },
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('닫기',
                      style: TextStyle(color: Colors.white54)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generateSceneImage() async {
    final style = await _showStylePickerDialog();
    if (style == null || !mounted) return;

    setState(() => _isGeneratingMedia = true);
    try {
      final sceneId =
          ref.read(gameStateProvider).currentScene?.sceneId ?? 'scene';
      final res = await apiClient.generateSceneImage(
        sessionId: widget.sessionId,
        sceneId: sceneId,
        style: style,
      );
      if (!mounted) return;
      final url = res['image_url'] as String? ?? '';
      if (url.isNotEmpty) setState(() => _currentBgUrl = url);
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
    final style = await _showStylePickerDialog();
    if (style == null || !mounted) return;

    setState(() => _isGeneratingMedia = true);
    try {
      final sceneId =
          ref.read(gameStateProvider).currentScene?.sceneId ?? 'scene';
      final res = await apiClient.generateSceneVideo(
        sessionId: widget.sessionId,
        sceneId: sceneId,
        style: style,
      );
      if (!mounted) return;
      final url = res['video_url'] as String? ?? '';
      _showGeneratedMediaDialog(url: url, isVideo: true);
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.error is ApiException &&
          (e.error as ApiException).statusCode == 402) {
        _showStorePopup('보석이 부족합니다. 상점으로 이동할까요?');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('영상 생성에 실패했습니다.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGeneratingMedia = false);
    }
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
    final isWaitingAI = gameState.isProcessing;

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
              const SnackBar(content: Text('요청 한도 초과입니다. 잠시 후 다시 시도해 주세요.')),
            );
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
          // 1층: 배경 이미지 (세션 시작 시 서버 URL, 생성 시 교체)
          if (_currentBgUrl.isNotEmpty)
            Positioned.fill(
              child: CachedNetworkImage(
                imageUrl: _currentBgUrl,
                cacheKey: _currentBgUrl.hashCode.toString(),
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),

          // 2층: 캐릭터
          ...activeScene.charactersOnScene
              .map((char) => _buildCharacterStage(char)),

          // 3층: 텍스트/UI
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.72,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 스크롤 가능한 텍스트 영역
                  if (activeScene.situation.isNotEmpty ||
                      (activeScene.outcomeDescription?.isNotEmpty ?? false) ||
                      activeScene.dialogue.isNotEmpty)
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (activeScene.situation.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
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
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 4),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color:
                                          Colors.amber.withValues(alpha: 0.3)),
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
                                margin: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.purpleAccent
                                          .withValues(alpha: 0.5)),
                                ),
                                child: Stack(
                                  children: [
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(right: 32),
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
                          ],
                        ),
                      ),
                    ),

                  // 고정 영역: 선택지 + 입력란
                  Container(
                  color: Colors.black87,
                  padding:
                      const EdgeInsets.all(16).copyWith(bottom: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if ((activeScene.choices?.isNotEmpty ?? false) &&
                          !isWaitingAI)
                        ...activeScene.choices!.map(
                          (choice) =>
                              _buildChoiceCard(choice, isWaitingAI),
                        ),

                      const SizedBox(height: 8),

                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputController,
                              enabled: !isWaitingAI,
                              style:
                                  const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: '직접 입력 (🪙 10)',
                                hintStyle: const TextStyle(
                                    color: Colors.white38),
                                filled: true,
                                fillColor: Colors.white10,
                                contentPadding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius:
                                      BorderRadius.circular(8),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              onSubmitted: (text) {
                                if (text.trim().isNotEmpty &&
                                    !isWaitingAI) {
                                  _inputController.clear();
                                  ref
                                      .read(gameStateProvider.notifier)
                                      .applyAction(
                                          customText: text.trim());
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
                                            .read(gameStateProvider
                                                .notifier)
                                            .applyAction(
                                                customText: text);
                                      }
                                    },
                            ),
                          )
                        ],
                      ),
                    ],
                  ),
                ),
              ],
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

          // 5층: 이미지/영상 생성 버튼 (좌상단)
          Positioned(
            top: 32,
            left: 16,
            child: SafeArea(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildMediaGenButton(
                    icon: Icons.image_outlined,
                    cost: '2💎',
                    onTap: (_isGeneratingMedia || isWaitingAI)
                        ? null
                        : _generateSceneImage,
                  ),
                  const SizedBox(width: 8),
                  _buildMediaGenButton(
                    icon: Icons.videocam_outlined,
                    cost: '10💎',
                    onTap: (_isGeneratingMedia || isWaitingAI)
                        ? null
                        : _generateSceneVideo,
                  ),
                  if (_isGeneratingMedia) ...
                    [
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 16,
                        height: 16,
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
            top: 32,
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
        ],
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
