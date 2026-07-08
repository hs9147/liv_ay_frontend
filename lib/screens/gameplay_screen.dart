import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../models/event_enums.dart';
import '../models/game_scene.dart';
import '../providers/game_state_provider.dart';
import '../providers/image_styles_provider.dart';
import '../providers/user_provider.dart';
import '../services/ad_manager.dart';
import '../services/audio_manager.dart';
import '../widgets/fullscreen_media_overlay.dart';
import '../widgets/multi_player_status_bar.dart';
import '../widgets/rating_stars.dart';
import 'store_screen.dart';
import '../core/app_colors.dart';

class GameplayScreen extends ConsumerStatefulWidget {
  final String contentId;
  final String sessionId;
  final Map<String, dynamic>? initialScene;
  // ── 멀티플레이어 전용 ─────────────────────────────────────────
  final bool isMulti;
  final List<String> multiPlayers;
  final String? hostUid;
  final String? myUid;
  final String? conflictResolution; // 'host' | 'majority' | 'first'
  final bool isMyContent;

  const GameplayScreen({
    super.key,
    required this.contentId,
    required this.sessionId,
    this.initialScene,
    this.isMulti = false,
    this.multiPlayers = const [],
    this.hostUid,
    this.myUid,
    this.conflictResolution,
    this.isMyContent = false,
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
  bool _isTtsLoading = false;
  final Map<String, List<int>> _ttsCache = {};
  // 힌트 생성 중인 선택지 id (로딩 표시 및 선택 비활성화에 사용)
  int? _loadingHintChoiceId;
  // 현재 배경 URL — 세션 시작 시 서버 값, 이미지/비디오 생성 시 교체
  String _currentBgUrl = '';
  // 화풍 선택
  String _selectedStyle = 'anime';
  // 멀티플레이어 Firestore 구독
  StreamSubscription<DocumentSnapshot>? _firestoreSub;
  // 다음 턴 요청 횟수 — N턴마다 전면 광고 표시에 사용 (세션 진입 시마다 0부터 재계산)
  int _turnCount = 0;
  static const int _interstitialAdTurnInterval = 5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _loadSavedStyle();
    if (!ref.read(userProvider).isAdDisabled) adManager.loadInterstitialAd();
    if (widget.isMulti) _subscribeFirestore();
    Future.microtask(() async {
      final notifier = ref.read(gameStateProvider.notifier);
      notifier.initFromWidgetProps(
        widget.sessionId,
        widget.contentId,
        widget.initialScene,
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
          final queue = List<String>.from(data['action_queue'] as List? ?? []);
          ref.read(gameStateProvider.notifier).updateActionQueue(queue);

          // 대기 중일 때 current_scene이 ready가 되면 장면 적용
          final isWaiting = ref.read(gameStateProvider).isWaiting;
          if (!isWaiting) return;

          final sceneData = data['current_scene'] as Map<String, dynamic>?;
          final sceneStatus = sceneData?['status'] as String?;

          if (sceneStatus == 'ready' && sceneData != null) {
            ref
                .read(gameStateProvider.notifier)
                .applySceneFromFirestore(sceneData);
            final bgUrl = sceneData['background_image_url'] as String? ?? '';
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
        backgroundColor: context.colors.dialogBg,
        title: Text(
          AppLocalizations.of(context).gameEndConfirmTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).gameEndConfirmContent,
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).gameContinuePlaying,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context).gameEndButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final result = await ref.read(gameStateProvider.notifier).endGame();
      if (!mounted) return;
      if (result != null) {
        await _showMatchResultDialog(result);
        if (mounted && result['should_show_rating'] == true) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => AlertDialog(
              backgroundColor: context.colors.dialogBg,
              title: Text(
                AppLocalizations.of(context).gameRatingDialogTitle,
                style: TextStyle(color: context.colors.textPrimary),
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
                  child: Text(
                    AppLocalizations.of(context).gameRatingLater,
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              ],
            ),
          );
        }
        if (mounted) Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).localizedMessage(context)
          : AppLocalizations.of(context).gameGenericError;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _showMatchResultDialog(Map<String, dynamic> result) async {
    final rate = (result['match_rate'] as num?)?.toStringAsFixed(1) ?? '—';
    final msg = result['message'] as String? ?? '';
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(
          AppLocalizations.of(context).gameMatchRateTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$rate%',
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: context.colors.accent,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              msg,
              style: TextStyle(color: context.colors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppLocalizations.of(context).confirm),
          ),
        ],
      ),
    );
  }

  // ── 선택지 카드 ────────────────────────────────────────────

  Widget _buildChoiceCard(Choice choice, bool isWaitingAI) {
    final isLoadingHint = _loadingHintChoiceId == choice.id;
    final disabled = isWaitingAI || _loadingHintChoiceId != null;
    Color badgeColor;
    String badgeLabel;
    final l10n = AppLocalizations.of(context);
    if (choice.choiceType == 'conservative') {
      badgeColor = Colors.green;
      badgeLabel = l10n.gameChoiceConservative;
    } else if (choice.choiceType == 'progressive') {
      badgeColor = Colors.red;
      badgeLabel = l10n.gameChoiceProgressive;
    } else {
      badgeColor = Colors.blue;
      badgeLabel = l10n.gameChoiceMovement;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: disabled
                    ? null
                    : () => _submitAction(choiceId: choice.id),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colors.scaffoldBg.withValues(
                    alpha: 0.50,
                  ),
                  side: BorderSide(color: context.colors.border),
                  padding: const EdgeInsets.symmetric(
                    vertical: 14,
                    horizontal: 16,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        choice.text,
                        style: TextStyle(
                          color: context.colors.textPrimary,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Text(
                      ref.read(gameStateProvider).isFreePlay
                          ? '🪙5'
                          : AppLocalizations.of(context).gameChoiceCost,
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          GestureDetector(
            onTap: disabled ? null : () => _showHint(choice),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  isLoadingHint
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.colors.warning,
                          ),
                        )
                      : Icon(
                          Icons.lightbulb,
                          color: disabled
                              ? Colors.grey
                              : context.colors.warning,
                          size: 20,
                        ),
                  Text(
                    AppLocalizations.of(context).gameHintCost,
                    style: TextStyle(
                      color: disabled
                          ? Colors.grey
                          : context.colors.textPrimary,
                      fontSize: 10,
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

  void _showWarningBanner(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.orange.shade800,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showGameClearDialog(String endingStory) {
    final loc = AppLocalizations.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(loc.gameClearTitle, textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Text(
            endingStory.isNotEmpty ? endingStory : loc.gameClearTitle,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(gameStateProvider.notifier).dismissGameClear();
            },
            child: Text(loc.gameClearContinue),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _confirmEndGame();
            },
            child: Text(loc.gameEndButton),
          ),
        ],
      ),
    );
  }

  Future<void> _showHint(Choice choice) async {
    if (_loadingHintChoiceId != null) return;
    setState(() => _loadingHintChoiceId = choice.id);
    try {
      final res = await apiClient.getChoiceHint(widget.sessionId, choice.id);
      if (!mounted) return;
      final hintWarning = res['warning_message'] as String?;
      if (hintWarning != null) _showWarningBanner(hintWarning);
      final coinBalance = (res['coin_balance'] as num?)?.toInt();
      if (coinBalance != null) {
        ref.read(userProvider.notifier).syncBalance(coinBalance);
      }
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: context.colors.dialogBg,
          title: Text(
            AppLocalizations.of(context).gameHintTitle,
            style: TextStyle(color: context.colors.textPrimary),
          ),
          content: Text(
            res['hint'] as String? ?? '',
            style: TextStyle(color: context.colors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppLocalizations.of(context).confirm),
            ),
          ],
        ),
      );
    } on DioException catch (e) {
      if (!mounted) return;
      final code = e.response?.statusCode;
      final msg = code == 402
          ? AppLocalizations.of(context).gameHintInsufficientCoin
          : AppLocalizations.of(context).gameHintFailed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _loadingHintChoiceId = null);
    }
  }

  // ── 화풍 로드/저장 ─────────────────────────────────────────

  static const _stylePrefKey = 'game_scene_style';
  // 백엔드 스타일 목록을 못 받았을 때의 폴백. id만 필요하며 라벨은 styleLabel()로 해석한다.
  List<Map<String, dynamic>> _fallbackStyles() => const [
    {'id': 'anime'},
    {'id': 'webtoon'},
    {'id': 'comics'},
    {'id': 'semi_realistic'},
    {'id': 'realistic'},
    {'id': 'diorama'},
    {'id': 'game_cg'},
    {'id': 'pixel_art'},
  ];

  Future<void> _loadSavedStyle() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_stylePrefKey) ?? 'anime';
    if (mounted) setState(() => _selectedStyle = saved);
  }

  Future<void> _saveStyle(String style) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stylePrefKey, style);
  }

  /// 선택지/직접 입력 제출 공통 처리. PRO 미구독자는 N턴마다 전면 광고를 표시한다.
  void _submitAction({int? choiceId, String? customText}) {
    _turnCount++;
    if (_turnCount % _interstitialAdTurnInterval == 0 &&
        !ref.read(userProvider).isAdDisabled) {
      adManager.showInterstitialAd();
    }
    ref
        .read(gameStateProvider.notifier)
        .applyAction(choiceId: choiceId, customText: customText);
  }

  // ── 이미지/영상 생성 ────────────────────────────────────────

  Future<String?> _showStylePickerDialog() {
    final loaded = ref.read(imageStylesProvider).value ?? [];
    final styles = loaded.isNotEmpty
        ? loaded
        : List<Map<String, dynamic>>.from(_fallbackStyles());
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(
          AppLocalizations.of(context).gameStylePickerTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in styles)
                ListTile(
                  dense: true,
                  title: Text(
                    styleLabel(
                      AppLocalizations.of(context),
                      s['id'] as String?,
                    ),
                    style: TextStyle(color: context.colors.textPrimary),
                  ),
                  trailing: _selectedStyle == (s['id'] as String? ?? '')
                      ? Icon(
                          Icons.check,
                          color: context.colors.accent,
                          size: 18,
                        )
                      : null,
                  onTap: () => Navigator.pop(ctx, s['id'] as String?),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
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
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).gameVideoGenErrorContent),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Future<bool> _confirmMediaGen(String cost, {required String title}) async {
    final l10n = AppLocalizations.of(context);
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: context.colors.dialogBg,
            title: Text(
              title,
              style: TextStyle(color: context.colors.textPrimary),
            ),
            content: Text(
              l10n.gameMediaGenConfirmContent(cost),
              style: TextStyle(color: context.colors.textSecondary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  l10n.cancel,
                  style: TextStyle(color: context.colors.textTertiary),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.confirm),
              ),
            ],
          ),
        ) ??
        false;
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
        _showStorePopup(AppLocalizations.of(context).gameInsufficientGem);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).gameImageGenFailed),
          ),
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
        url: videoUrl,
        thumbnailUrl: thumbnailUrl,
        isVideo: true,
      );
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.error is ApiException &&
          (e.error as ApiException).statusCode == 402) {
        _showStorePopup(AppLocalizations.of(context).gameInsufficientGem);
      } else {
        _showVideoErrorDialog();
      }
    } finally {
      if (mounted) setState(() => _isGeneratingVideo = false);
    }
  }

  Widget _buildStyleChip() {
    final currentLabel = styleLabel(
      AppLocalizations.of(context),
      _selectedStyle,
    );
    return Material(
      color: context.colors.scaffoldBg.withValues(alpha: 0.55),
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
              Icon(
                Icons.palette_outlined,
                color: context.colors.accent,
                size: 14,
              ),
              const SizedBox(width: 4),
              Text(
                currentLabel,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.arrow_drop_down,
                color: context.colors.textDisabled,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoGenButton(bool isWaitingAI) {
    final disabled = _isGeneratingMedia || _isGeneratingVideo || isWaitingAI;
    return Material(
      color: context.colors.scaffoldBg.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: disabled
            ? null
            : () async {
                if (await _confirmMediaGen(
                  '12💎',
                  title: AppLocalizations.of(context).gameVideoGenTitle,
                )) {
                  _generateSceneVideo();
                }
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isGeneratingVideo)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    color: context.colors.info,
                    strokeWidth: 2,
                  ),
                )
              else
                Icon(
                  Icons.videocam_outlined,
                  color: disabled
                      ? context.colors.textHint
                      : context.colors.info,
                  size: 18,
                ),
              const SizedBox(width: 4),
              Text(
                _isGeneratingVideo
                    ? AppLocalizations.of(context).gameVideoMaxTime
                    : '12💎',
                style: TextStyle(
                  color: disabled
                      ? context.colors.textHint
                      : context.colors.textSecondary,
                  fontSize: 11,
                ),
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
    bool isLoading = false,
  }) {
    final disabled = onTap == null;
    return Material(
      color: context.colors.scaffoldBg.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLoading)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    color: context.colors.info,
                    strokeWidth: 2,
                  ),
                )
              else
                Icon(
                  icon,
                  color: disabled
                      ? context.colors.textHint
                      : context.colors.info,
                  size: 18,
                ),
              const SizedBox(width: 4),
              Text(
                cost,
                style: TextStyle(
                  color: disabled
                      ? context.colors.textHint
                      : context.colors.textSecondary,
                  fontSize: 11,
                ),
              ),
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
        backgroundColor: context.colors.dialogBg,
        title: Text(
          AppLocalizations.of(context).gameRatingDialogTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: RatingStarsWidget(
          contentId: widget.contentId,
          onRated: () {
            Future.delayed(const Duration(milliseconds: 500), () {
              if (dialogContext.mounted && Navigator.canPop(dialogContext)) {
                Navigator.pop(dialogContext);
              }
            });
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (dialogContext.mounted && Navigator.canPop(dialogContext)) {
                Navigator.pop(dialogContext);
              }
            },
            child: Text(
              AppLocalizations.of(context).gameRatingLater,
              style: const TextStyle(color: Colors.grey),
            ),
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
        backgroundColor: context.colors.dialogBg,
        title: Text(AppLocalizations.of(context).gameStorePopupTitle),
        content: Text(
          message,
          style: TextStyle(color: context.colors.textSecondary),
        ),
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

  void _showDebugSheet() {
    try {
      _showDebugSheetInner();
    } catch (e, st) {
      debugPrint('[Debug] _showDebugSheet error: $e\n$st');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('디버그 시트 오류: $e')));
    }
  }

  void _showDebugSheetInner() {
    final gameState = ref.read(gameStateProvider);
    final debugState = gameState.debugState;
    final charIdToName = gameState.charIdToName;
    final eventIdToName = gameState.eventIdToName;
    final protagonistCharId = gameState.protagonistCharId;
    final playerNickname = ref.read(userProvider).nickname;
    final worldState = debugState['world_state'] as Map? ?? {};
    final charStates = debugState['char_states'] as Map? ?? {};

    // character_id → 표시 이름
    // 주인공/플레이어: 닉네임, 임시 캐릭터: role_hint (임시)
    String resolveChar(String id, [Map? cs]) {
      if (protagonistCharId != null &&
          id == protagonistCharId &&
          playerNickname.isNotEmpty) {
        return playerNickname;
      }
      if (charIdToName.containsKey(id)) return charIdToName[id]!;
      final hint = cs?['role_hint']?.toString() ?? '';
      return hint.isNotEmpty ? '$hint (임시)' : id;
    }

    // event_id → 표시 이름 (없으면 id 그대로)
    String resolveEvent(String id) => eventIdToName[id] ?? id;

    final _replaceIdMap = <String, String>{};
    if (protagonistCharId != null && playerNickname.isNotEmpty) {
      _replaceIdMap[protagonistCharId] = playerNickname;
    }
    _replaceIdMap.addAll(charIdToName);
    _replaceIdMap.addAll(eventIdToName);

    final _validIdKeys = _replaceIdMap.keys.where((k) => k.isNotEmpty).toList();
    _validIdKeys.sort((a, b) => b.length.compareTo(a.length));

    RegExp? _idRegex;
    if (_validIdKeys.isNotEmpty) {
      _idRegex = RegExp(
        r'\b(' + _validIdKeys.map(RegExp.escape).join('|') + r')\b',
      );
    }

    // 텍스트 내 캐릭터/사건 id를 이름으로 치환
    String replaceIdsWithNames(String text) {
      if (text.isEmpty || _idRegex == null) return text;
      return text.replaceAllMapped(_idRegex!, (match) {
        return _replaceIdMap[match.group(0)!] ?? match.group(0)!;
      });
    }

    final ct = worldState['current_time'];
    String timeStr;
    if (ct is Map) {
      timeStr = [
        ct['year'],
        ct['date'],
        ct['day_of_week'],
        ct['time_period'],
      ].where((v) => v != null && v.toString().isNotEmpty).join(' ');
    } else {
      timeStr = ct?.toString() ?? '';
    }
    final site = worldState['current_site'] as Map?;
    final region = site?['region']?.toString() ?? '';
    final place = site?['place']?.toString() ?? '';

    final stageNames = EventStage.values.map((s) => s.label).toList();

    final eventsState = (worldState['events'] as Map?) ?? {};
    final activeIds = List<String>.from(worldState['active_event_ids'] ?? []);

    final referencedSceneId = debugState['referenced_scene_id']?.toString();
    final referencedScenePosition =
        (debugState['referenced_scene_position'] as num?)?.toDouble();

    // state_changes / stage_advances
    final stateChanges = debugState['state_changes'] as Map? ?? {};
    final stageAdvances = debugState['stage_advances'] as List? ?? [];

    String signed(dynamic v) {
      final n = num.tryParse(v?.toString() ?? '0') ?? 0;
      return n >= 0 ? '+$n' : '$n';
    }

    // state_changes 섹션 라인 구성
    final scLines = <String>[];
    final scOutcome = stateChanges['outcome_description']?.toString() ?? '';
    final rawScChar = stateChanges['char_states'];
    final scCharStates = rawScChar is List
        ? {
            for (final c in rawScChar)
              if (c is Map && c['character_id'] != null)
                c['character_id'] as String: c,
          }
        : rawScChar is Map
        ? Map<String, dynamic>.from(rawScChar)
        : <String, dynamic>{};
    final scEventUpdates = stateChanges['event_updates'] as Map? ?? {};
    final scTime = stateChanges['current_time'] as Map?;
    final scSite = stateChanges['current_site'] as Map?;

    if (scOutcome.isNotEmpty) scLines.add('결과: $scOutcome');
    if (scTime != null) {
      final tv = [
        scTime['year'],
        scTime['date'],
        scTime['day_of_week'],
        scTime['time_period'],
      ].where((v) => v != null && v.toString().isNotEmpty).join(' ');
      if (tv.isNotEmpty) scLines.add('시간→ $tv');
    }
    if (scSite != null) {
      final sv = [
        scSite['region'],
        scSite['place'],
      ].where((v) => v != null && v.toString().isNotEmpty).join(' > ');
      if (sv.isNotEmpty) scLines.add('장소→ $sv');
    }
    for (final entry in scCharStates.entries) {
      final cs = entry.value as Map? ?? {};
      final parts = <String>[];
      final emoDelta = cs['emotion_delta'] as Map? ?? {};
      final enDelta = cs['energy_delta'] as Map? ?? {};
      final impDelta = cs['impairment_delta'] as Map? ?? {};
      final rawRelDelta = cs['relationship_delta'];
      final relDelta = rawRelDelta is List
          ? {
              for (final r in rawRelDelta)
                if (r is Map && r['character_id'] != null)
                  r['character_id'] as String: r,
            }
          : rawRelDelta is Map
          ? Map<String, dynamic>.from(rawRelDelta)
          : <String, dynamic>{};
      final loc = cs['location'] as Map?;
      final app = cs['appearance'] as Map?;
      final secret = cs['reveal_secret']?.toString() ?? '';

      final nonZeroEmo = emoDelta.entries.where(
        (e) => (num.tryParse(e.value.toString()) ?? 0) != 0,
      );
      if (nonZeroEmo.isNotEmpty)
        parts.add(
          '감정(${nonZeroEmo.map((e) => '${e.key}:${signed(e.value)}').join('/')})',
        );
      final nonZeroEn = enDelta.entries.where(
        (e) => (num.tryParse(e.value.toString()) ?? 0) != 0,
      );
      if (nonZeroEn.isNotEmpty)
        parts.add(
          '에너지(${nonZeroEn.map((e) => '${e.key}:${signed(e.value)}').join('/')})',
        );
      final nonZeroImp = impDelta.entries.where(
        (e) => (num.tryParse(e.value.toString()) ?? 0) != 0,
      );
      if (nonZeroImp.isNotEmpty)
        parts.add(
          '장애(${nonZeroImp.map((e) => '${e.key}:${signed(e.value)}').join('/')})',
        );
      for (final rel in relDelta.entries) {
        final relMap = rel.value is Map
            ? Map<String, dynamic>.from(rel.value as Map)
            : <String, dynamic>{};
        final nonZero = relMap.entries.where(
          (e) =>
              e.key != 'character_id' &&
              (num.tryParse(e.value.toString()) ?? 0) != 0,
        );
        if (nonZero.isNotEmpty) {
          parts.add(
            '→${resolveChar(rel.key)}(${nonZero.map((e) => '${e.key}:${signed(e.value)}').join('/')})',
          );
        }
      }
      if (loc != null) {
        final locStr = [
          loc['region'],
          loc['place'],
        ].where((v) => v != null && v.toString().isNotEmpty).join(' > ');
        if (locStr.isNotEmpty) parts.add('위치→$locStr');
      }
      if (app != null) {
        final appParts = <String>[];
        if (app['outfit'] != null && app['outfit'].toString().isNotEmpty)
          appParts.add('복장:${app['outfit']}');
        if (app['hair'] != null && app['hair'].toString().isNotEmpty)
          appParts.add('헤어:${app['hair']}');
        if (appParts.isNotEmpty) parts.add('외형(${appParts.join('/')})');
      }
      if (secret.isNotEmpty) parts.add('비밀:$secret');
      scLines.add(
        '${resolveChar(entry.key, cs)}: ${parts.isEmpty ? '변화없음' : parts.join(' / ')}',
      );
    }
    final activated = scEventUpdates.entries
        .where((e) => (e.value as Map?)?['activate'] == true)
        .map((e) => e.key)
        .toList();
    if (activated.isNotEmpty) {
      scLines.add(
        '사건활성화: ${activated.map((id) => resolveEvent(id.toString())).join(", ")}',
      );
    }
    if (scLines.isEmpty) scLines.add('변화 없음');

    // stage_advances 섹션 라인 구성
    final saLines = stageAdvances.isEmpty
        ? ['단계 변경 없음']
        : stageAdvances.map((item) {
            final m = item as Map? ?? {};
            final evId = m['event_id']?.toString() ?? '?';
            final prev = m['prev_stage'];
            final curr = m['curr_stage'];
            return '${resolveEvent(evId)}: ${prev}단계 → ${curr}단계';
          }).toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.cardBg,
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
            Center(
              child: Text(
                AppLocalizations.of(context).gameDebugTitle,
                style: TextStyle(
                  color: context.colors.info,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _debugSection(AppLocalizations.of(context).gameDebugTimePlaceSection, [
              '시간: ${timeStr.isEmpty ? AppLocalizations.of(context).gameDebugUnset : timeStr}',
              '장소: ${[region, place].where((s) => s.isNotEmpty).join(' > ').isEmpty ? AppLocalizations.of(context).gameDebugUnset : [region, place].where((s) => s.isNotEmpty).join(' > ')}',
            ]),
            const SizedBox(height: 10),
            _debugSection('참조 씬', [
              '씬 ID: ${referencedSceneId ?? '없음'}',
              if (referencedScenePosition != null)
                '위치: ${(referencedScenePosition * 100).toStringAsFixed(1)}%',
            ]),
            const SizedBox(height: 10),
            _debugSection('프롬프트 캐릭터', () {
              final canonical = List<String>.from(
                debugState['canonical_characters'] ?? [],
              );
              final charsToShow = List<String>.from(
                debugState['chars_to_show'] ?? [],
              );
              return [
                'canonical: ${canonical.isEmpty ? '없음' : canonical.map((n) => replaceIdsWithNames(n)).join(', ')}',
                'chars_to_show: ${charsToShow.isEmpty ? '없음' : charsToShow.map((id) => resolveChar(id)).join(', ')}',
              ];
            }()),
            const SizedBox(height: 10),
            _debugSection(
              AppLocalizations.of(context).gameDebugEventsSection,
              () {
                final activeEntries = eventsState.entries
                    .where((e) => activeIds.contains(e.key))
                    .toList();
                if (activeEntries.isEmpty) return ['활성화된 사건 없음'];
                return [
                  for (final entry in activeEntries)
                    () {
                      final ev = entry.value as Map? ?? {};
                      final evStageRaw =
                          (ev['stage'] as num?)?.toDouble() ?? 0.0;
                      final evStageIdx = evStageRaw.floor().clamp(
                        0,
                        stageNames.length - 1,
                      );
                      final evStageName = stageNames[evStageIdx];
                      final stageSummary = replaceIdsWithNames(
                        ev['stage_summary']?.toString() ?? '',
                      );
                      final similarity = (ev['similarity'] as num?)?.toDouble();
                      final simStr = similarity != null
                          ? ' 유사도:${similarity.toStringAsFixed(2)}'
                          : '';
                      final summaryStr = stageSummary.isNotEmpty
                          ? ' "$stageSummary"'
                          : '';
                      return '🟡 ${resolveEvent(entry.key)} $evStageName(${evStageRaw.toStringAsFixed(1)})$simStr$summaryStr';
                    }(),
                ];
              }(),
            ),
            const SizedBox(height: 10),
            _debugSection(AppLocalizations.of(context).gameDebugCharSection, () {
              final changedEntries = charStates.entries
                  .where((e) => scCharStates.containsKey(e.key))
                  .toList();
              if (changedEntries.isEmpty) return ['상태 변화 없음'];
              return [
                for (final entry in changedEntries)
                  () {
                    final cs = entry.value as Map? ?? {};
                    final emotion = cs['emotion'] as Map? ?? {};
                    final energy = cs['energy'] as Map? ?? {};
                    final impairment = cs['impairment'] as Map? ?? {};
                    final location = cs['location'] as Map?;
                    final emoStr = emotion.entries
                        .map((e) => '${e.key}:${e.value}')
                        .join('/');
                    final enStr = energy.entries
                        .map((e) => '${e.key}:${e.value}')
                        .join('/');
                    final impStr = impairment.entries
                        .map((e) => '${e.key}:${e.value}')
                        .join('/');
                    final locStr = location != null
                        ? [location['region'], location['place']]
                              .where(
                                (v) => v != null && v.toString().isNotEmpty,
                              )
                              .join(' > ')
                        : '';
                    final parts = [
                      if (emoStr.isNotEmpty) '감정($emoStr)',
                      if (enStr.isNotEmpty) '에너지($enStr)',
                      if (impStr.isNotEmpty) '장애($impStr)',
                      if (locStr.isNotEmpty) '위치($locStr)',
                    ];
                    return '${resolveChar(entry.key, cs)}: ${parts.join(' / ')}';
                  }(),
              ];
            }()),
            const SizedBox(height: 10),
            _debugSection('캐릭터 관계', () {
              final lines = <String>[];
              for (final charEntry in charStates.entries) {
                final cs = charEntry.value as Map? ?? {};
                final rels = cs['relationships'] as Map? ?? {};
                final charName = resolveChar(charEntry.key, cs);
                final csChange = scCharStates[charEntry.key] is Map
                    ? Map<String, dynamic>.from(
                        scCharStates[charEntry.key] as Map,
                      )
                    : <String, dynamic>{};
                final rawRelD = csChange['relationship_delta'];
                final relDeltaMap = rawRelD is List
                    ? {
                        for (final r in rawRelD)
                          if (r is Map && r['character_id'] != null)
                            r['character_id'] as String: r,
                      }
                    : rawRelD is Map
                    ? Map<String, dynamic>.from(rawRelD)
                    : <String, dynamic>{};
                for (final relEntry in rels.entries) {
                  final delta = relDeltaMap[relEntry.key] is Map
                      ? Map<String, dynamic>.from(
                          relDeltaMap[relEntry.key] as Map,
                        )
                      : <String, dynamic>{};
                  final hasChange = delta.entries.any(
                    (e) => (num.tryParse(e.value.toString()) ?? 0) != 0,
                  );
                  if (!hasChange) continue;
                  final rv = relEntry.value as Map? ?? {};
                  final parts = <String>[];
                  final affection = rv['호의'] ?? rv['affection'];
                  final hostility = rv['악의'] ?? rv['hostility'];
                  final trust = rv['신뢰'] ?? rv['trust'];
                  final fear = rv['두려움'] ?? rv['fear'];
                  if (affection != null) parts.add('호의$affection');
                  if (hostility != null) parts.add('악의$hostility');
                  if (trust != null) parts.add('신뢰$trust');
                  if (fear != null) parts.add('두려움$fear');
                  if (parts.isNotEmpty) {
                    final targetName = resolveChar(relEntry.key);
                    lines.add('$charName→$targetName: ${parts.join(' ')}');
                  }
                }
              }
              return lines.isEmpty ? ['관계 변화 없음'] : lines;
            }()),
            const SizedBox(height: 10),
            _debugSection(AppLocalizations.of(context).gameDebugAudioSection, [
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
                return tts
                    .map((t) {
                      final charId = t['character_id'] ?? '';
                      final vp = t['voice_profile'] as Map?;
                      if (vp == null) return '🗣 TTS: $charId (기본)';
                      return '🗣 TTS: $charId tone=${vp['tone']} pitch=${vp['pitch']} speed=${vp['speed']}';
                    })
                    .join('\n');
              }(),
            ]),
            const SizedBox(height: 10),
            _debugSection('상태 변화 (raw)', scLines),
            const SizedBox(height: 10),
            _debugSection('스테이지 변화', saLines),
          ],
        ),
      ),
    );
  }

  static String _ttsKey(Map<String, dynamic> cfg) {
    final t = cfg['text'] ?? '';
    final tone = cfg['tone'] ?? '차분';
    final p = cfg['pitch'] ?? 0.0;
    final s = cfg['speed'] ?? 1.0;
    final l = cfg['language'] ?? 'ko';
    final g = cfg['gender'] ?? 'female';
    final a = cfg['age_group'] ?? '성인';
    return '$t|$tone|$p|$s|$l|$g|$a';
  }

  int _ttsCoinCost(List<Map<String, dynamic>> ttsConfigs) {
    int total = 0;
    for (final cfg in ttsConfigs) {
      if (_ttsCache.containsKey(_ttsKey(cfg))) continue;
      final text = cfg['text']?.toString() ?? '';
      if (text.isEmpty) continue;
      total += ((text.length / 10).ceil()) * 2;
    }
    return total;
  }

  // 대사 음성(TTS) 합성 및 순차 재생
  Future<void> _playDialogueTts(List<Map<String, dynamic>> ttsConfigs) async {
    if (_isTtsLoading) return;
    if (ttsConfigs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).gameTtsNotSupported),
        ),
      );
      return;
    }
    setState(() => _isTtsLoading = true);
    try {
      final audio = ref.read(audioManagerProvider);
      for (final cfg in ttsConfigs) {
        final text = cfg['text']?.toString() ?? '';
        if (text.isEmpty) continue;
        final key = _ttsKey(cfg);
        final cached = _ttsCache[key];
        if (cached != null) {
          await audio.playTtsBytes(cached);
          continue;
        }
        final (bytes, _) = await apiClient.synthesizeTts(
          text: text,
          tone: cfg['tone']?.toString() ?? '차분',
          pitch: (cfg['pitch'] as num?)?.toDouble() ?? 0.0,
          speed: (cfg['speed'] as num?)?.toDouble() ?? 1.0,
          language: cfg['language']?.toString() ?? 'ko',
          gender: cfg['gender']?.toString() ?? 'female',
          ageGroup: cfg['age_group']?.toString() ?? '성인',
        );
        _ttsCache[key] = bytes;
        await audio.playTtsBytes(bytes);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.error is ApiException &&
          (e.error as ApiException).statusCode == 402) {
        _showStorePopup(AppLocalizations.of(context).gameInsufficientCoin);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).gameGenericError),
          ),
        );
      }
    } catch (e, st) {
      debugPrint('[TTS] playback error: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).gameGenericError),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isTtsLoading = false);
    }
  }

  Widget _debugSection(String title, List<String> lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: context.colors.textSecondary,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.colors.textPrimary.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.colors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: lines
                .map(
                  (l) => Text(
                    l,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                )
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
      if (prev?.currentScene?.sceneId != next.currentScene?.sceneId) {
        _ttsCache.clear();
        final balance = next.currentScene?.coinBalance;
        if (balance != null && balance > 0) {
          ref.read(userProvider.notifier).syncBalance(balance);
        }
      }
      final error = next.fatalError;
      if (error != null && error != prev?.fatalError) {
        switch (error) {
          case GameErrorType.insufficientCoin:
            _showStorePopup(AppLocalizations.of(context).gameInsufficientCoin);
          case GameErrorType.insufficientGem:
            _showStorePopup(AppLocalizations.of(context).gameInsufficientGem);
          case GameErrorType.rateLimit:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).gameRateLimitError),
              ),
            );
          case GameErrorType.firstPolicyRejected:
            if (widget.isMulti && widget.conflictResolution == 'first') {
              // 선착순 정책: 다른 플레이어가 먼저 제출 → 대기 상태로 전환
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context).gameFirstPolicyRejected,
                  ),
                ),
              );
              ref.read(gameStateProvider.notifier).setWaiting();
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context).gamePermissionDenied,
                  ),
                ),
              );
            }
          case GameErrorType.network:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).gameNetworkError),
              ),
            );
        }
      }
      if (next.shouldShowRating && !(prev?.shouldShowRating ?? false)) {
        _showRatingDialogSafe();
      }
      final warning = next.warningMessage;
      if (warning != null && warning != prev?.warningMessage) {
        _showWarningBanner(warning);
        ref.read(gameStateProvider.notifier).clearWarning();
      }
      if (next.isGameClear && !(prev?.isGameClear ?? false)) {
        _showGameClearDialog(next.endingStory ?? '');
      }
    });

    if (activeScene == null) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: context.colors.accent),
        ),
      );
    }

    return Scaffold(
      // 직접 입력 중 빈 화면을 터치하면 키패드 닫기
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: Stack(
          children: [
            // 1층: 배경 이미지 (없으면 검정)
            Positioned.fill(
              child: _currentBgUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: _currentBgUrl,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) =>
                          ColoredBox(color: context.colors.scaffoldBg),
                    )
                  : ColoredBox(color: context.colors.scaffoldBg),
            ),

            // 2층: 텍스트/UI (전체 스크롤)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  // SafeArea + 버튼 높이(~44) 아래까지 확장
                  maxHeight:
                      MediaQuery.of(context).size.height -
                      MediaQuery.of(context).padding.top -
                      44,
                ),
                child: Container(
                  color: Colors.transparent,
                  padding: const EdgeInsets.all(16).copyWith(
                    bottom: 16 + MediaQuery.of(context).padding.bottom,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 직접 입력을 제외한 본문만 스크롤
                      Flexible(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (activeScene.situation.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: context.colors.scaffoldBg.withValues(
                                      alpha: 0.85,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    activeScene.situation,
                                    style: TextStyle(
                                      color: context.colors.textSecondary,
                                      fontStyle: FontStyle.italic,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),

                              if (activeScene.outcomeDescription != null &&
                                  activeScene.outcomeDescription!.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.colors.scaffoldBg.withValues(
                                      alpha: 0.85,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: context.colors.warning.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    activeScene.outcomeDescription!,
                                    style: TextStyle(
                                      color: context.colors.warning,
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),

                              if (activeScene.dialogue.isNotEmpty)
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: context.colors.scaffoldBg.withValues(
                                      alpha: 0.85,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: context.colors.accent.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                  ),
                                  child: Stack(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 32,
                                        ),
                                        child: Text(
                                          activeScene.dialogue,
                                          style: TextStyle(
                                            color: context.colors.textSecondary,
                                            fontStyle: FontStyle.italic,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      Positioned(
                                        right: 0,
                                        top: 0,
                                        child: GestureDetector(
                                          onTap: () => _playDialogueTts(
                                            activeScene.ttsConfigs,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              _isTtsLoading
                                                  ? SizedBox(
                                                      width: 18,
                                                      height: 18,
                                                      child:
                                                          CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color: context
                                                                .colors
                                                                .textDisabled,
                                                          ),
                                                    )
                                                  : Icon(
                                                      Icons.volume_up_outlined,
                                                      color: context
                                                          .colors
                                                          .textDisabled,
                                                      size: 18,
                                                    ),
                                              if (_ttsCoinCost(
                                                    activeScene.ttsConfigs,
                                                  ) >
                                                  0)
                                                Text(
                                                  '🪙 ${_ttsCoinCost(activeScene.ttsConfigs)}',
                                                  style: TextStyle(
                                                    color: context
                                                        .colors
                                                        .textDisabled,
                                                    fontSize: 10,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              if ((activeScene.choices?.isNotEmpty ?? false) &&
                                  !isWaitingAI)
                                ...activeScene.choices!.map(
                                  (choice) =>
                                      _buildChoiceCard(choice, isWaitingAI),
                                ),

                              // 멀티: 충돌 해결 정책 힌트
                              if (widget.isMulti &&
                                  widget.conflictResolution != null &&
                                  !isMultiWaiting)
                                _buildConflictHint(widget.conflictResolution!),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // 직접 입력 (스크롤에서 제외, 하단 고정)
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputController,
                              enabled: !isWaitingAI,
                              style: TextStyle(
                                color: context.colors.textPrimary,
                              ),
                              // 입력 내용만큼 입력창이 늘어나도록(최대 5줄) 멀티라인 처리
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              minLines: 1,
                              maxLines: 5,
                              decoration: InputDecoration(
                                hintText: AppLocalizations.of(
                                  context,
                                ).gameCustomInputHint,
                                hintStyle: TextStyle(
                                  color: context.colors.textPrimary,
                                ),
                                filled: true,
                                fillColor: context.colors.scaffoldBg.withValues(
                                  alpha: 0.85,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: isWaitingAI
                                  ? Colors.grey.shade900
                                  : context.colors.accent.withValues(
                                      alpha: 0.2,
                                    ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: IconButton(
                              icon: Icon(
                                Icons.send,
                                color: isWaitingAI
                                    ? context.colors.textDisabled
                                    : context.colors.accent,
                              ),
                              onPressed: isWaitingAI
                                  ? null
                                  : () {
                                      final text = _inputController.text.trim();
                                      if (text.isNotEmpty) {
                                        _inputController.clear();
                                        _submitAction(customText: text);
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

            // 4층: AI 로딩 오버레이
            if (isWaitingAI)
              Positioned.fill(
                child: Container(
                  color: context.colors.scaffoldBg.withValues(alpha: 0.6),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: context.colors.accent),
                        SizedBox(height: 20),
                        Text(
                          AppLocalizations.of(context).gameLoadingText,
                          style: TextStyle(
                            color: context.colors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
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
                      cost: '3💎',
                      isLoading: _isGeneratingMedia,
                      onTap:
                          (_isGeneratingMedia ||
                              _isGeneratingVideo ||
                              isWaitingAI)
                          ? null
                          : () async {
                              if (await _confirmMediaGen(
                                '3💎',
                                title: AppLocalizations.of(
                                  context,
                                ).gameImageGenTitle,
                              ))
                                _generateSceneImage();
                            },
                    ),
                    const SizedBox(width: 6),
                    _buildVideoGenButton(isWaitingAI),
                    if (gameState.isFreePlay) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: context.colors.warning.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          AppLocalizations.of(context).gameFreePlayBadge,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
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
                    if (widget.isMyContent) ...[
                      Material(
                        color: context.colors.scaffoldBg.withValues(
                          alpha: 0.55,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: _showDebugSheet,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.bug_report_outlined,
                                  color: context.colors.info,
                                  size: 18,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  AppLocalizations.of(context).gameDebugButton,
                                  style: TextStyle(
                                    color: context.colors.info,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Material(
                      color: context.colors.scaffoldBg.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: (gameState.isEndingGame || isWaitingAI)
                            ? null
                            : _confirmEndGame,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.flag_outlined,
                                color: (gameState.isEndingGame || isWaitingAI)
                                    ? context.colors.border
                                    : context.colors.error,
                                size: 18,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                AppLocalizations.of(context).gameEndButton,
                                style: TextStyle(
                                  color: (gameState.isEndingGame || isWaitingAI)
                                      ? context.colors.border
                                      : context.colors.textSecondary,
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
                  color: context.colors.scaffoldBg.withValues(alpha: 0.65),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: context.colors.accent),
                        const SizedBox(height: 20),
                        Text(
                          AppLocalizations.of(context).gameMultiWaiting,
                          style: TextStyle(
                            color: context.colors.textPrimary,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppLocalizations.of(context).gameMultiWaitingCount(
                            gameState.actionQueue.length.toString(),
                            widget.multiPlayers.length.toString(),
                          ),
                          style: TextStyle(
                            color: context.colors.textTertiary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // 9층: 게임 종료 처리 중 — 로딩 표시 (상단바)
            if (gameState.isEndingGame)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: LinearProgressIndicator(
                    color: context.colors.accent,
                    backgroundColor: Colors.transparent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── 멀티: 충돌 해결 정책 힌트 ─────────────────────────────────

  Widget _buildConflictHint(String resolution) {
    final l10n = AppLocalizations.of(context);
    String icon;
    String text;
    switch (resolution) {
      case 'host':
        icon = '👑';
        text = l10n.gameConflictHostText;
      case 'majority':
        icon = '🗳';
        text = l10n.gameConflictMajorityText;
      case 'first':
        icon = '⚡';
        text = l10n.gameConflictFirstText;
      default:
        return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.colors.textPrimary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$icon $text',
        style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
        textAlign: TextAlign.center,
      ),
    );
  }
}
