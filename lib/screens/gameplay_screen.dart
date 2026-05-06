import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/game_scene.dart'; // ⭐️ 모델 임포트 필수
import '../widgets/rating_stars.dart'; // 별점 위젯
import 'store_screen.dart'; // 상점 팝업 대용
import 'character_chat_screen.dart'; // 해금 캐릭터 1:1 대화

class GameplayScreen extends StatefulWidget {
  final String contentId; // ✅ 신규: 어떤 콘텐츠를 플레이 중인지 식별
  final String sessionId; // /game/start 에서 받아온 세션 ID

  const GameplayScreen({super.key, required this.contentId, required this.sessionId});

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();}

// ✅ 생명주기(AppLifecycle) 관리를 위해 WidgetsBindingObserver 추가
class _GameplayScreenState extends State<GameplayScreen> with WidgetsBindingObserver {
  final TextEditingController _inputController = TextEditingController();
  // 1. 상태 변수 완벽 정리 (Map 삭제, 모델 객체로만 관리)
  GameScene? _firestoreScene;   // DB에서 수신한 진짜 화면
  GameScene? _optimisticScene;  // API 응답으로 0.1초만에 그릴 임시 화면

  String _dbStatus = 'ready';   // 서버의 AI 처리 상태 (ready, processing, error)
  bool _isProcessing = false;   // 프론트 API 전송 중 상태

  // 해금된 캐릭터 ID 목록 (Layer2State.unlocked_characters)
  List<String> _unlockedCharacters = const [];

  // ✅ 최적화 1: Stream 객체 수동 관리 (비용 방어)
  StreamSubscription<DocumentSnapshot>? _sessionSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initStream(); // ⭐️ StreamBuilder 대신 수동 구독 시작
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionSub?.cancel(); // 화면 이탈 시 구독 완벽 해제
    _inputController.dispose();
    super.dispose();
  }

  // ⭐️ 핵심: 앱이 백그라운드로 가면 스트림을 일시정지하여 Firestore Read 과금 원천 차단
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _sessionSub?.pause();
    } else if (state == AppLifecycleState.resumed) {
      _sessionSub?.resume();
    }
  }

  // 2. 수동 스트림 초기화 및 모델 변환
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
        // Map 데이터를 안전한 GameScene 객체로 변환
        _firestoreScene = GameScene.fromJson(currentSceneData);
        _dbStatus = currentSceneData['status'] ?? 'ready';
        _unlockedCharacters = unlocked;

        // 서버 DB가 내가 임시로 그린 화면(optimisticScene)을 따라잡았다면 임시 화면 삭제
        if (_optimisticScene?.sceneId == _firestoreScene?.sceneId) {
           _optimisticScene = null;
        }
      });
    });
  }

  // ⭐️ 유저 입력 처리 (API 전송만 수행. 상태 계산 절대 안함)
  // 3. API 호출 및 Optimistic UI 업데이트
  Future<void> _sendAction({int? choiceId, String? customText}) async {
    setState(() => _isProcessing = true);

    try {
      final res = await apiClient.nextTurn(
        widget.sessionId,
        widget.contentId,
        choiceId: choiceId,
        customText: customText
      );

      // ✅ 성공(200) 시에만 입력창 초기화! (유저 텍스트 보존)
      _inputController.clear();

      if (mounted) {
        setState(() {
          _isProcessing = false;
          // ✅ 백엔드 next_scene 응답은 평탄형: {scene_id, situation, characters_on_scene,
          //    dialogue, choices, ai_understood, coin_spent, coin_balance,
          //    should_show_rating, turn_count}
          //    → res 자체를 GameScene.fromJson에 전달 (메타 필드는 무시됨)
          if (res['scene_id'] != null) {
            _optimisticScene = GameScene.fromJson(res);
          }
        });
        // 팝업 제어 + 쿨타임 방어
        if (res['should_show_rating'] == true) _showRatingDialogSafe();
      }

    } on DioException catch (e) {
      if (e.error is ApiException) {
        final apiError = e.error as ApiException;
        // 🚨 서버에서 코인 부족(402) 판정 시 상점 유도 팝업
        if (apiError.statusCode == 402) {
          _showStorePopup("코인이 부족합니다. 상점으로 이동할까요?");
        }
        // 🚨 한도 초과(429) 처리
        else if (apiError.statusCode == 429) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiError.message)));
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("네트워크 오류가 발생했습니다.")));
      }
      // 🚨 에러가 났으므로 _inputController.clear()는 실행되지 않음!
      // 유저가 입력하던 텍스트가 그대로 남아있어 충전 후 재시도 가능.

    } finally {
      // ✅ 로딩 스피너는 성공/실패 여부와 관계없이 무조건 해제
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  // ✅ 최적화 3: 서버에서 flag가 중복으로 내려와도 팝업이 여러 개 뜨지 않도록 방어
  bool _isRatingPopupOpen = false;

  void _showRatingDialogSafe() {
    // 1. 이미 팝업이 떠있다면 추가 실행을 막음 (서버 응답 지연/중복 호출 방어)
    if (_isRatingPopupOpen) return;

    setState(() {
      _isRatingPopupOpen = true;
    });

    showDialog(
      context: context,
      // 2. 바깥 영역 터치로 닫기 금지 (유저의 명시적 액션 요구)
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text(
          "이 이야기, 마음에 드시나요?",
          style: TextStyle(color: Colors.white)
        ),
        content: RatingStarsWidget(
          contentId: widget.contentId,
          onRated: () {
            // 3. 평가 완료 시: 별이 채워진 화면을 0.5초 보여준 후 자동으로 팝업 닫기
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
              // 4. '나중에' 선택 시: 즉시 팝업 닫기
              if (dialogContext.mounted && Navigator.canPop(dialogContext)) {
                Navigator.pop(dialogContext);
              }
            },
            child: const Text("나중에", style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
    ).then((_) {
      // 5. ⭐️ 핵심: 다이얼로그가 완전히 닫힌 후(성공, 취소, 오류 등 어떤 이유든)
      // 플래그를 원상복구하여 나중에 팝업이 다시 뜰 수 있게 초기화
      if (mounted) {
        setState(() {
          _isRatingPopupOpen = false;
        });
      }
    });
  }

  void _showStorePopup(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text("알림"),
        content: Text(message, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("취소")),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()));
            },
            child: const Text("충전하기"),
          )
        ],
      )
    );
  }

  // 해금된 캐릭터 목록을 보여주고 1:1 대화 화면 진입
  void _openCharacterChatPicker() {
    if (_unlockedCharacters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('아직 해금된 캐릭터가 없습니다. 게임을 진행해 주세요.')),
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
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            const Divider(color: Colors.white12, height: 1),
            ..._unlockedCharacters.map((charId) => ListTile(
                  leading: const Icon(Icons.chat_bubble_outline,
                      color: Colors.purpleAccent),
                  title: Text(charId,
                      style: const TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CharacterChatScreen(
                          contentId: widget.contentId,
                          characterId: charId,
                        ),
                      ),
                    );
                  },
                )),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // 4. 화면 렌더링
  @override
  Widget build(BuildContext context) {
    // ⭐️ 렌더링 기준: 낙관적 임시 뷰가 있으면 그걸 쓰고, 없으면 DB 진짜 뷰를 쓴다.
    final activeScene = _optimisticScene ?? _firestoreScene;

    // 아직 DB를 못 읽어와서 그릴 게 없다면 로딩
    if (activeScene == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Colors.purpleAccent)),
      );
    }

    // AI가 로딩 중인지 판단 (DB 상태가 processing이거나, 내가 API 쏜 직후 거나)
        final isWaitingAI = _dbStatus == 'processing' || _isProcessing;

    return Scaffold(
      // ✅ 정리 4: UI 그릴 때는 activeScene의 프로퍼티만 안전하게 호출
      body: Stack(
        children: [
          // 1층: 배경 이미지
          if (activeScene.backgroundImageUrl.isNotEmpty)
            Positioned.fill(
              child: Image.network(activeScene.backgroundImageUrl, fit: BoxFit.cover)
            ),

          // 2층: 캐릭터 연출 엔진 (AI 지시어 반영)
          // 캐릭터 렌더링 (CharacterOnScene 객체 활용)
          ...activeScene.charactersOnScene.map((CharacterOnScene char) {
                return _buildCharacterStage(char);
          }),

          // 3층: 텍스트 박스
          // ---------------------------------------------------------
          // 텍스트/UI 영역 (배경 및 캐릭터 위젯들 아래에 위치)
          // ---------------------------------------------------------
          Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. 상황 설명 (Situation)
                if (activeScene.situation.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      activeScene.situation,
                      style: const TextStyle(color: Colors.white70, fontStyle: FontStyle.italic),
                      textAlign: TextAlign.center,
                    ),
                  ),

                // 2. 캐릭터 대사 (Dialogue)
                if (activeScene.dialogue.isNotEmpty)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.purpleAccent.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeScene.dialogue.first.characterId, // 모델 객체 접근
                          style: const TextStyle(color: Colors.purpleAccent, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          activeScene.dialogue.first.text, // 모델 객체 접근
                          style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5),
                        ),
                      ],
                    ),
                  ),

                // 3. 유저 입력 (선택지 및 직접 입력창)
                Container(
                  color: Colors.black87,
                  padding: const EdgeInsets.all(16).copyWith(bottom: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 선택지 버튼 리스트 (AI 대기 중이 아닐 때만 렌더링)
                      if (activeScene.choices != null && !isWaitingAI)
                        ...activeScene.choices!.map((choice) => Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () => _sendAction(choiceId: choice.id), // API 트리거
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white10,
                                side: const BorderSide(color: Colors.white24),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                              child: Text(choice.text, style: const TextStyle(color: Colors.white, fontSize: 15)),
                            ),
                          ),
                        )),

                      const SizedBox(height: 8),

                      // 직접 입력창 (10코인)
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputController,
                              enabled: !isWaitingAI, // AI 대기 중 비활성화
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                hintText: "직접 입력 (10코인 차감)",
                                hintStyle: const TextStyle(color: Colors.white38),
                                filled: true,
                                fillColor: Colors.white10,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              // 엔터키 입력 시 전송
                              onSubmitted: (text) {
                                if (text.trim().isNotEmpty && !isWaitingAI) {
                                  _sendAction(customText: text.trim());
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),

                          // 전송 버튼
                          Container(
                            decoration: BoxDecoration(
                              color: isWaitingAI ? Colors.grey.shade900 : Colors.purpleAccent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8)
                            ),
                            child: IconButton(
                              icon: Icon(
                                Icons.send,
                                color: isWaitingAI ? Colors.white38 : Colors.purpleAccent
                              ),
                              onPressed: isWaitingAI ? null : () {
                                if (_inputController.text.trim().isNotEmpty) {
                                  _sendAction(customText: _inputController.text.trim());
                                }
                              },
                            ),
                          )
                        ],
                      )
                    ],
                  ),
                )
              ],
            ),
          ),

          // ---------------------------------------------------------
          // 4. AI 로딩 오버레이 (화면 전체를 흐리게 덮음)
          // ---------------------------------------------------------
          if (isWaitingAI)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.6),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.purpleAccent),
                      SizedBox(height: 20),
                      Text(
                        "AI가 이야기를 이어가고 있습니다...",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 5층: 우상단 캐릭터 챗 진입 버튼 (해금 캐릭터가 있을 때만 활성화)
          Positioned(
            top: 32,
            right: 16,
            child: SafeArea(
              child: Material(
                color: Colors.black.withValues(alpha: 0.5),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: '해금된 캐릭터와 대화',
                  icon: Icon(
                    Icons.forum,
                    color: _unlockedCharacters.isEmpty
                        ? Colors.white24
                        : Colors.purpleAccent,
                  ),
                  onPressed: _openCharacterChatPicker,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ⭐️ 캐릭터 연출 매니저 (위치, 기분에 따른 그래픽 처리)
  // 매개변수도 Map 대신 정규화된 모델 객체를 받음
  Widget _buildCharacterStage(CharacterOnScene char) {
    // 1. 위치(Position) 매핑 -> 화면 Alignment 및 거리감(Scale) 변환
    Alignment targetAlignment;
    double baseScale = 1.0;

    switch (char.position) {
      case 'far_left':
        targetAlignment = const Alignment(-1.0, 1.0); // 좌측 끝
        baseScale = 0.85; // 원거리는 스케일 축소 (원근감)
        break;
      case 'left':
        targetAlignment = const Alignment(-0.5, 1.0); // 좌측 1/4
        break;
      case 'right':
        targetAlignment = const Alignment(0.5, 1.0);  // 우측 3/4
        break;
      case 'far_right':
        targetAlignment = const Alignment(1.0, 1.0);  // 우측 끝
        baseScale = 0.85; // 원거리 원근감
        break;
      case 'center':
      default:
        targetAlignment = const Alignment(0.0, 1.0);  // 중앙
    }

    // 2. 감정(Mood) 매핑 -> 연출 이펙트 변수 설정
    double shakeY = 0.0;           // 위아래 뜀박질 (점프/침울)
    double scaleMod = 1.0;         // 감정에 의한 순간 스케일 변화 (놀람 등)
    double rotationTurns = 0.0;    // 갸우뚱 (Turns 비율: 0.0 ~ 1.0)
    double opacityVal = 1.0;       // 투명도 (페이드 아웃 등)

    // ColorFilter.matrix용 색상 매트릭스 (기본: 원본 색상 유지)
    // 순서: [ R, G, B, Alpha, Offset ]
    List<double> colorMatrix = [
      1, 0, 0, 0, 0, // Red
      0, 1, 0, 0, 0, // Green
      0, 0, 1, 0, 0, // Blue
      0, 0, 0, 1, 0, // Alpha
    ];

    switch (char.mood) {
      case 'angry':
        shakeY = -20.0; // 분노: 씩씩거리며 위로 뛰는 듯한 액션
        // 붉은 톤 증가 (Red 채널 강조)
        colorMatrix = [
          1.2, 0.0, 0.0, 0.0, 30.0, // R 증가 + 오프셋
          0.0, 0.8, 0.0, 0.0, 0.0,  // G 감소
          0.0, 0.0, 0.8, 0.0, 0.0,  // B 감소
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
        break;

      case 'sad':
      case 'gloomy':
        shakeY = 15.0; // 슬픔: 고개를 푹 숙이거나 가라앉는 느낌
        // 명도 감소 (전체적으로 어둡게)
        colorMatrix = [
          0.6, 0.0, 0.0, 0.0, 0.0,
          0.0, 0.6, 0.0, 0.0, 0.0,
          0.0, 0.0, 0.6, 0.0, 0.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
        break;

      case 'surprised':
        scaleMod = 1.15; // 놀람: 순간적으로 15% 튀어오르며 확대
        shakeY = -15.0;  // 깜짝 놀라 뛰어오름
        break;

      case 'suspicious':
        rotationTurns = 0.02; // 의심: 살짝 갸우뚱 (약 7도 회전)
        // 약간 어둡게 (심리적 압박감)
        colorMatrix = [
          0.85, 0.0, 0.0, 0.0, 0.0,
          0.0, 0.85, 0.0, 0.0, 0.0,
          0.0, 0.0, 0.85, 0.0, 0.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
        break;

      case 'shy':
        rotationTurns = -0.01; // 반대로 살짝 갸우뚱
        // 홍조 톤 (Red 약간 강조)
        colorMatrix = [
          1.1, 0.0, 0.0, 0.0, 15.0,
          0.0, 0.9, 0.0, 0.0, 0.0,
          0.0, 0.0, 0.9, 0.0, 0.0,
          0.0, 0.0, 0.0, 1.0, 0.0,
        ];
        break;

      // neutral 및 그 외 기분은 기본값(변화 없음) 유지
    }

    // 최종 스케일 = (원근감 비례 스케일) * (감정 묘사 스케일)
    final double finalScale = baseScale * scaleMod;

    // 3. 부드러운 전환(Tween)을 위한 Animated 위젯 트리 결합
    return AnimatedAlign(
      duration: const Duration(milliseconds: 600), // 위치 이동은 천천히 스르륵
      curve: Curves.easeInOutCubic,
      alignment: targetAlignment,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300), // 감정 묘사는 빠르고 텐션 있게
        curve: Curves.easeOutBack, // 튕기는 듯한 탄성 효과 커브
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
                    ? const Icon(Icons.person, size: 200, color: Colors.white24)
                    : Image.network(
                        char.imageUrl,
                        // 화면 높이의 약 65% 사이즈로 일관된 캐릭터 렌더링
                        height: MediaQuery.of(context).size.height * 0.65,
                        fit: BoxFit.contain,
                        errorBuilder: (ctx, err, stack) => const Icon(
                          Icons.person_off,
                          size: 200,
                          color: Colors.white24
                        ), // 이미지 로드 실패 시 폴백
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
