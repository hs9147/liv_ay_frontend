import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/game_scene.dart';
import '../widgets/rating_stars.dart';
import 'store_screen.dart';
import 'character_chat_screen.dart';

class GameplayScreen extends StatefulWidget {
  final String contentId;
  final String sessionId;

  const GameplayScreen({super.key, required this.contentId, required this.sessionId});

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends State<GameplayScreen> with WidgetsBindingObserver {
  final TextEditingController _inputController = TextEditingController();

  GameScene? _firestoreScene;
  GameScene? _optimisticScene;
  String _dbStatus = 'ready';
  bool _isProcessing = false;
  bool _isGeneratingMedia = false;
  bool _isEndingGame = false;

  List<String> _unlockedCharacters = const [];
  Map<String, String> _charIdToName = {};
  StreamSubscription<DocumentSnapshot>? _sessionSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initStream();
    _loadCharacterNames();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionSub?.cancel();
    _inputController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _sessionSub?.pause();
    } else if (state == AppLifecycleState.resumed) {
      _sessionSub?.resume();
    }
  }

  Future<void> _loadCharacterNames() async {
    try {
      final detail = await apiClient.getContentDetail(widget.contentId);
      final characters = (detail['characters'] as List?) ?? [];
      final map = <String, String>{};
      for (final char in characters) {
        final id = char['character_id'] as String? ?? '';
        final name = (char['external'] as Map?)?['name'] as String? ?? id;
        if (id.isNotEmpty) map[id] = name;
      }
      if (mounted) setState(() => _charIdToName = map);
    } catch (_) {}
  }

  void _initStream() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final docId = '${uid}_${widget.contentId}';

    _sessionSub = FirebaseFirestore.instance
        .collection('gameSessions')
        .doc(docId)
        .snapshots()
        .listen((snap) {
      if (!snap.exists || !mounted) return;

      final data = snap.data() as Map<String, dynamic>;
      final currentSceneData = data['current_scene'] ?? {};
      final layer2 = data['layer2_state'] as Map<String, dynamic>? ?? {};
      final unlocked =
          (layer2['unlocked_characters'] as List?)?.cast<String>() ?? const [];

      setState(() {
        _firestoreScene = GameScene.fromJson(currentSceneData);
        _dbStatus = currentSceneData['status'] ?? 'ready';
        _unlockedCharacters = unlocked;
        if (_optimisticScene?.sceneId == _firestoreScene?.sceneId) {
          _optimisticScene = null;
        }
      });
    });
  }

  Future<void> _sendAction({int? choiceId, String? customText}) async {
    setState(() => _isProcessing = true);

    try {
      final res = await apiClient.nextTurn(
          widget.sessionId,
          widget.contentId,
          choiceId: choiceId,
          customText: customText);

      _inputController.clear();

      if (mounted) {
        setState(() {
          _isProcessing = false;
          if (res['scene_id'] != null) {
            _optimisticScene = GameScene.fromJson(res);
          }
        });
        if (res['should_show_rating'] == true) _showRatingDialogSafe();
      }
    } on DioException catch (e) {
      if (e.error is ApiException) {
        final apiError = e.error as ApiException;
        if (apiError.statusCode == 402) {
          _showStorePopup('코인이 부족합니다. 상점으로 이동할까요?');
        } else if (apiError.statusCode == 429) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiError.message)));
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('네트워크 오류가 발생했습니다.')));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // ── 게임 종료 ──────────────────────────────────

  Future<void> _confirmEndGame() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('게임 종료', style: TextStyle(color: Colors.white)),
        content: const Text(
          '지금 종료하면 원작 일치율을 확인할 수 있습니다.\n정말 종료하시겠습니까?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('계속 플레이', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('종료'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isEndingGame = true);
    try {
      final result = await apiClient.endGame(widget.sessionId, widget.contentId);
      if (!mounted) return;
      _showMatchResultDialog(result);
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '오류가 발생했습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isEndingGame = false);
    }
  }

  void _showMatchResultDialog(Map<String, dynamic> result) {
    final rate = (result['match_rate'] as num?)?.toStringAsFixed(1) ?? '—';
    final msg = result['message'] as String? ?? '';
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text('원작 일치율', style: TextStyle(color: Colors.white)),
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

  // ── 선택지 카드 ──────────────────────────────────

  Widget _buildChoiceCard(Choice choice, bool isWaitingAI) {
    Color badgeColor;
    String badgeLabel;
    if (choice.isCustom) {
      badgeColor = Colors.grey;
      badgeLabel = '✏️ 직접입력';
    } else if (choice.choiceType == 'conservative') {
      badgeColor = Colors.blue;
      badgeLabel = '🔵 안정';
    } else {
      badgeColor = Colors.red;
      badgeLabel = '🔴 모험';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isWaitingAI ? null : () => _sendAction(choiceId: choice.id),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white10,
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badgeLabel,
                        style: const TextStyle(fontSize: 11, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        choice.text,
                        style: const TextStyle(color: Colors.white, fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!choice.isCustom)
            IconButton(
              tooltip: '힌트 (5코인)',
              icon: const Icon(Icons.lightbulb_outline, color: Colors.amber),
              onPressed: isWaitingAI ? null : () => _showHint(choice),
            ),
        ],
      ),
    );
  }

  Future<void> _showHint(Choice choice) async {
    try {
      final res = await apiClient.getChoiceHint(
          widget.sessionId, widget.contentId, choice.id);
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('💡 힌트', style: TextStyle(color: Colors.white)),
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
      final msg = code == 402 ? '코인이 부족합니다.' : '힌트를 가져올 수 없습니다.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  // ── 이미지/영상 생성 ──────────────────────────────────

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
      final res = await apiClient.generateSceneImage(
        contentId: widget.contentId,
        sceneId: _firestoreScene?.sceneId ?? 'scene',
        style: style,
      );
      if (!mounted) return;
      final url = res['image_url'] as String? ?? '';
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
      final res = await apiClient.generateSceneVideo(
        contentId: widget.contentId,
        sceneId: _firestoreScene?.sceneId ?? 'scene',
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

  // ── 헬퍼스 ─────────────────────────────────────────

  bool _isRatingPopupOpen = false;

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
            child: const Text('나중에', style: TextStyle(color: Colors.grey)),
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
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const StoreScreen()));
            },
            child: const Text('충전하기'),
          )
        ],
      ),
    );
  }

  void _openCharacterChatPicker() {
    if (_unlockedCharacters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('아직 해금된 캐릭터가 없습니다. 게임을 진행해 주세요.')),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('대화할 캐릭터를 선택하세요',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold)),
            ),
            const Divider(color: Colors.white12, height: 1),
            ..._unlockedCharacters.map((charId) {
              final name = _charIdToName[charId] ?? charId;
              return ListTile(
                leading: const Icon(Icons.chat_bubble_outline,
                    color: Colors.purpleAccent),
                title: Text(name,
                    style: const TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CharacterChatScreen(
                        contentId: widget.contentId,
                        characterId: charId,
                        characterName: name,
                      ),
                    ),
                  );
                },
              );
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeScene = _optimisticScene ?? _firestoreScene;

    if (activeScene == null) {
      return const Scaffold(
        body: Center(
            child: CircularProgressIndicator(
                color: Colors.purpleAccent)),
      );
    }

    final isWaitingAI = _dbStatus == 'processing' || _isProcessing;

    return Scaffold(
      body: Stack(
        children: [
          // 1층: 배경 이미지
          if (activeScene.backgroundImageUrl.isNotEmpty)
            Positioned.fill(
              child: Image.network(
                  activeScene.backgroundImageUrl,
                  fit: BoxFit.cover),
            ),

          // 2층: 캐릭터
          ...activeScene.charactersOnScene
              .map((char) => _buildCharacterStage(char)),

          // 3층: 텍스트/UI
          Align(
            alignment: Alignment.bottomCenter,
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

                // 대화 전체 렌더링 (복수 캐릭터 대사 모두 표시)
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: activeScene.dialogue
                          .map(
                            (line) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.characterId,
                                    style: const TextStyle(
                                        color: Colors.purpleAccent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    line.text,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        height: 1.5),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),

                Container(
                  color: Colors.black87,
                  padding: const EdgeInsets.all(16)
                      .copyWith(bottom: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (activeScene.choices.isNotEmpty && !isWaitingAI)
                        ...activeScene.choices.map(
                          (choice) => _buildChoiceCard(choice, isWaitingAI),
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
                                hintText: '직접 입력 (10코인 차감)',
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
                                  _sendAction(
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
                                      if (_inputController.text
                                          .trim()
                                          .isNotEmpty) {
                                        _sendAction(
                                            customText: _inputController
                                                .text
                                                .trim());
                                      }
                                    },
                            ),
                          )
                        ],
                      ),
                    ],
                  ),
                )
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
                    cost: '7💎',
                    onTap: (_isGeneratingMedia || isWaitingAI)
                        ? null
                        : _generateSceneVideo,
                  ),
                  if (_isGeneratingMedia) ...[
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

          // 6층: 게임 종료 버튼 (우상단)
          Positioned(
            top: 32,
            right: 16,
            child: SafeArea(
              child: Material(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: (_isEndingGame || isWaitingAI)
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
                          color: (_isEndingGame || isWaitingAI)
                              ? Colors.white24
                              : Colors.redAccent,
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '종료',
                          style: TextStyle(
                            color: (_isEndingGame || isWaitingAI)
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
    double opacityVal = 1.0;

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
              opacity: opacityVal,
              child: ColorFiltered(
                colorFilter: ColorFilter.matrix(colorMatrix),
                child: char.imageUrl.isEmpty
                    ? const Icon(Icons.person,
                        size: 200, color: Colors.white24)
                    : Image.network(
                        char.imageUrl,
                        height:
                            MediaQuery.of(context).size.height * 0.65,
                        fit: BoxFit.contain,
                        errorBuilder: (ctx, err, stack) => const Icon(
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
