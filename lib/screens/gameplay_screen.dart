import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../l10n/app_localizations.dart';
import '../models/game_scene.dart';
import '../providers/game_state_provider.dart';
import '../providers/image_styles_provider.dart';
import '../providers/user_provider.dart';
import '../services/ad_manager.dart';
import '../services/audio_manager.dart';
import '../widgets/fullscreen_media_overlay.dart';
import '../widgets/game_debug_sheet.dart';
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
  // 이미 표시한 경고 메시지 추적 (중복 표시 방지)
  final Set<String> _shownWarnings = {};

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
    final audio = ref.read(audioManagerProvider);
    audio.stopBgm();
    audio.stopVoice();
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
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(AppLocalizations.of(context).gameEndButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final audio = ref.read(audioManagerProvider);
    audio.stopBgm();
    audio.stopVoice();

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
    final rateNum = (result['match_rate'] as num?)?.toDouble();
    final rate = rateNum?.toStringAsFixed(1) ?? '—';
    final l10n = AppLocalizations.of(context);
    final msg = rateNum == null
        ? ''
        : rateNum >= 90
            ? l10n.gameMatchRateExcellent
            : rateNum >= 70
                ? l10n.gameMatchRateGreat
                : rateNum >= 50
                    ? l10n.gameMatchRateHalf
                    : l10n.gameMatchRateDifferent;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.dialogBg,
        title: Text(
          l10n.gameMatchRateTitle,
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
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  // ── 선택지 카드 ────────────────────────────────────────────

  /// [isWaitingAI]는 "제출 완료" 체크 표시까지 바꾸므로 로딩 상태에만 쓴다.
  /// [blocked]는 누를 수만 없게 한다 — 일일 한도 소진처럼 제출한 적이 없는데
  /// 비활성인 경우에 체크 표시가 뜨면 안 된다.
  Widget _buildChoiceCard(Choice choice, bool isWaitingAI, {bool blocked = false}) {
    final isLoadingHint = _loadingHintChoiceId == choice.id;
    final disabled = isWaitingAI || blocked || _loadingHintChoiceId != null;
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
                    : () => _submitAction(choiceId: choice.id, choiceText: choice.text),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colors.scaffoldBg.withValues(
                    alpha: 0.50,
                  ),
                  disabledBackgroundColor: context.colors.scaffoldBg.withValues(
                    alpha: 0.30,
                  ),
                  disabledForegroundColor: context.colors.textDisabled,
                  side: BorderSide(
                    color: disabled
                        ? context.colors.divider
                        : context.colors.border,
                  ),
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
                        color: badgeColor.withValues(alpha: disabled ? 0.3 : 0.8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: disabled
                              ? context.colors.textDisabled
                              : context.colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        choice.text,
                        style: TextStyle(
                          color: disabled
                              ? context.colors.textDisabled
                              : context.colors.textPrimary,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    if (isWaitingAI)
                      Icon(
                        Icons.check,
                        size: 16,
                        color: context.colors.success,
                      )
                    else
                      Text(
                        ref.read(gameStateProvider).isFreePlay
                            ? '🪙5'
                            : AppLocalizations.of(context).gameChoiceCost,
                        style: TextStyle(
                          color: disabled
                              ? context.colors.textDisabled
                              : context.colors.textPrimary,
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
                      ? const SizedBox(
                          width: 20,
                          height: 20,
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
    // 행동 제출과 동일하게 로컬 잔액으로 먼저 판단한다(서버 값과 어긋나면 402).
    final hintCost = ref.read(gameStateProvider).currentScene?.hintCoinCost ?? 0;
    if (hintCost > 0 && ref.read(userProvider).coins < hintCost) {
      _showStorePopup(AppLocalizations.of(context).gameInsufficientCoin);
      return;
    }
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
  void _submitAction({int? choiceId, String? customText, String? choiceText}) {
    if (choiceText != null) {
      _inputController.text = choiceText;
    }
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
                  '10💎',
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
                    : '10💎',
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
      GameDebugSheet.show(context);
    } catch (e, st) {
      debugPrint('[Debug] _showDebugSheet error: $e\n$st');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context).gameplayDebugSheetError('$e'))));
    }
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
    final audio = ref.read(audioManagerProvider);
    if (audio.sfxVolume == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).gameplayVolumeZero),
        ),
      );
      return;
    }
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
      for (final cfg in ttsConfigs) {
        if (!mounted) return; // 화면 이탈/게임 종료 시 다음 대사 재생 중단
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
        if (!mounted) return;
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

  // ── build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameStateProvider);
    final activeScene = gameState.currentScene;
    // 멀티 대기 중이면 선택지 비활성
    final isMultiWaiting = widget.isMulti && gameState.isWaiting;
    final isWaitingAI = gameState.isProcessing || isMultiWaiting;
    // 일일 한도를 다 쓰면 다음 행동을 아예 못 고르게 한다. isWaitingAI와 묶지
    // 않는 이유는 로딩 표시(스피너·전송 아이콘)까지 함께 바뀌기 때문이다.
    final dailyExhausted = (activeScene?.dailyRemaining ?? 1) <= 0;
    final actionsBlocked = isWaitingAI || dailyExhausted;
    // 라이트 모드는 배경 아트가 더 잘 보이도록 글박스 투명도를 높인다(다크 모드는 기존 유지)
    final textBoxAlpha =
        Theme.of(context).brightness == Brightness.light ? 0.55 : 0.85;

    // 에러/레이팅 리스너 — build에서 호출해야 ref.listen이 정상 작동함
    ref.listen<GameState>(gameStateProvider, (prev, next) {
      if (prev?.currentScene?.sceneId != next.currentScene?.sceneId) {
        _inputController.clear();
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
          case GameErrorType.dailyLimitReached:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context).gameDailyLimitReached),
                duration: const Duration(seconds: 4),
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
      if (warning != null && !_shownWarnings.contains(warning)) {
        _shownWarnings.add(warning);
        _showWarningBanner(warning);
        ref.read(gameStateProvider.notifier).clearWarning();
      }
      if (next.isGameClear && !(prev?.isGameClear ?? false)) {
        _showGameClearDialog(next.endingStory ?? '');
      }
    });

    if (activeScene == null) {
      // 전체화면 로딩은 화면 중앙 원이 아니라 상단 로딩바로 통일한다.
      return Scaffold(
        body: Stack(
          children: [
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
                              // Situation
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: context.colors.scaffoldBg.withValues(alpha: textBoxAlpha),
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

                              // Outcome (null이면 숨김)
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
                                      alpha: textBoxAlpha,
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
                                      alpha: textBoxAlpha,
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

                              // Choices (나타나기 애니메이션)
                              if (activeScene.choices?.isNotEmpty ?? false)
                                ...activeScene.choices!.asMap().entries.map(
                                  (entry) {
                                    final index = entry.key;
                                    final choice = entry.value;

                                    // 로딩 중: 기존 선택지 페이드 아웃
                                    // 스트리밍 중: 새 선택지 순차 페이드 인
                                    final isLoading = gameState.isProcessing &&
                                        (gameState.streamingChoices == null ||
                                         gameState.streamingChoices!.isEmpty);
                                    final hasNewChoices = gameState.streamingChoices != null &&
                                        gameState.streamingChoices!.isNotEmpty;

                                    return AnimatedOpacity(
                                      duration: const Duration(milliseconds: 200),
                                      opacity: isLoading ? 0.0 : 1.0,
                                      child: AnimatedSlide(
                                        duration: Duration(milliseconds: 200 + (index * 80)),
                                        curve: Curves.easeOut,
                                        offset: (hasNewChoices && !isLoading)
                                            ? Offset.zero
                                            : const Offset(0, 0.3),
                                        child: _buildChoiceCard(choice,
                                            isWaitingAI, blocked: dailyExhausted),
                                      ),
                                    );
                                  },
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

                      // 일일 한도 소진 — 선택지가 왜 비활성인지 알려준다.
                      // 로딩 중에는 로딩 메시지가 우선이라 겹치지 않게 뺀다.
                      if (dailyExhausted && !isWaitingAI)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 12),
                          decoration: BoxDecoration(
                            color: context.colors.scaffoldBg
                                .withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: context.colors.warning),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.hourglass_disabled,
                                  size: 14, color: context.colors.warning),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  AppLocalizations.of(context)
                                      .gameDailyLimitReached,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: context.colors.warning,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // 로딩 메시지 (입력창 위)
                      if (isWaitingAI)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                          decoration: BoxDecoration(
                            color: context.colors.scaffoldBg.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: context.colors.divider,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: context.colors.textTertiary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                AppLocalizations.of(context).gameMultiActionSubmitted,
                                style: TextStyle(color: context.colors.textTertiary),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),

                      // 직접 입력 (스크롤에서 제외, 하단 고정)
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputController,
                              enabled: !actionsBlocked,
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
                                  alpha: textBoxAlpha,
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
                                // 체크 표시는 제출을 마친 상태에만. 한도 소진은
                                // 제출한 적이 없으므로 전송 아이콘을 흐리게 둔다.
                                isWaitingAI ? Icons.check : Icons.send,
                                color: isWaitingAI
                                    ? context.colors.success
                                    : dailyExhausted
                                        ? context.colors.textDisabled
                                        : context.colors.accent,
                              ),
                              onPressed: actionsBlocked
                                  ? null
                                  : () {
                                      final text = _inputController.text.trim();
                                      if (text.isNotEmpty) {
                                        // 제출 후에도 텍스트 유지 (clear 제거)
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
                      isLoading: _isGeneratingMedia,
                      onTap:
                          (_isGeneratingMedia ||
                              _isGeneratingVideo ||
                              isWaitingAI)
                          ? null
                          : () async {
                              if (await _confirmMediaGen(
                                '2💎',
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
                                      : context.colors.error,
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
