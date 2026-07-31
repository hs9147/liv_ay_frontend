import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';

// ---------------------------------------------------------
// [1] UserState: 유저 재화 상 구독 상태 불변 객체
// ---------------------------------------------------------
class UserState {
  final int coins;
  final int gems;
  final bool isPro;
  final bool isProCreator;
  final String creatorGrade;
  final DateTime? subscriptionExpiresAt;
  final DateTime? nextGemGrant;
  final bool isRewardEligible;
  final bool isAdultVerified;
  final bool isPhoneVerified;
  final bool nsfwEnabled;
  final int adWatchCount;
  final DateTime? adNoExpiry;
  final DateTime? withdrawRequestedAt;
  final DateTime? nicknameChangedAt;
  final String nickname;
  final bool firstContentPosted;
  final String uiLanguage;
  final String gameLanguage;
  final bool notificationsEnabled;
  final String preferredCategory;
  final String preferredPlayMode;
  final DateTime? lastAttendanceAt;
  final bool hasAchieved90Score;
  final List<String> blockedUids;

  const UserState({
    required this.coins,
    required this.gems,
    required this.isPro,
    required this.isProCreator,
    this.creatorGrade = 'player',
    this.subscriptionExpiresAt,
    this.nextGemGrant,
    required this.isRewardEligible,
    required this.isAdultVerified,
    required this.isPhoneVerified,
    required this.nsfwEnabled,
    required this.adWatchCount,
    this.adNoExpiry,
    this.withdrawRequestedAt,
    this.nicknameChangedAt,
    required this.nickname,
    required this.firstContentPosted,
    this.uiLanguage = 'ko',
    this.gameLanguage = 'ko',
    this.notificationsEnabled = false,
    this.preferredCategory = 'all',
    this.preferredPlayMode = 'all',
    this.lastAttendanceAt,
    this.hasAchieved90Score = false,
    this.blockedUids = const [],
  });

  UserState.empty()
    : coins = 0,
      gems = 0,
      isPro = false,
      isProCreator = false,
      creatorGrade = 'player',
      subscriptionExpiresAt = null,
      nextGemGrant = null,
      isRewardEligible = false,
      isAdultVerified = false,
      isPhoneVerified = false,
      nsfwEnabled = false,
      adWatchCount = 0,
      adNoExpiry = null,
      withdrawRequestedAt = null,
      nicknameChangedAt = null,
      nickname = '',
      firstContentPosted = false,
      uiLanguage = 'ko',
      gameLanguage = 'ko',
      notificationsEnabled = false,
      preferredCategory = 'all',
      preferredPlayMode = 'all',
      lastAttendanceAt = null,
      hasAchieved90Score = false,
      blockedUids = const [];

  // PRO 구독 중이거나 ad_no_expiry가 미래이면 광고 비활성
  bool get isAdDisabled {
    if (isPro || isProCreator) return true;
    if (adNoExpiry == null) return false;
    return adNoExpiry!.isAfter(DateTime.now());
  }

  bool get isCreator => creatorGrade == 'creator' || creatorGrade == 'pro_creator';

  bool get hasPendingWithdraw => withdrawRequestedAt != null;

  bool get canClaimMonthlyGem {
    if (!isPro) return false;
    if (nextGemGrant == null) return true;
    return DateTime.now().isAfter(nextGemGrant!);
  }

  // Tier-based limits
  int get writingSlotLimit => isProCreator ? 10 : (isCreator ? 5 : 3);
  int get contextMaxLength => isProCreator ? 100000 : (isCreator ? 12000 : 5000);
  int get maxCharacters => isProCreator ? 30 : (isCreator ? 5 : 3);
  int get maxEvents => isProCreator ? 100 : (isCreator ? 12 : 9);
  int get gameSlotLimit => (isPro || isProCreator) ? 10 : 3;

  UserState copyWith({
    int? coins,
    int? gems,
    bool? isPro,
    bool? isProCreator,
    String? creatorGrade,
    DateTime? subscriptionExpiresAt,
    DateTime? nextGemGrant,
    bool? isRewardEligible,
    bool? isAdultVerified,
    bool? isPhoneVerified,
    bool? nsfwEnabled,
    int? adWatchCount,
    DateTime? adNoExpiry,
    DateTime? withdrawRequestedAt,
    DateTime? nicknameChangedAt,
    String? nickname,
    bool? firstContentPosted,
    String? uiLanguage,
    String? gameLanguage,
    bool? notificationsEnabled,
    String? preferredCategory,
    String? preferredPlayMode,
    DateTime? lastAttendanceAt,
    bool? hasAchieved90Score,
    List<String>? blockedUids,
  }) => UserState(
    coins: coins ?? this.coins,
    gems: gems ?? this.gems,
    isPro: isPro ?? this.isPro,
    isProCreator: isProCreator ?? this.isProCreator,
    creatorGrade: creatorGrade ?? this.creatorGrade,
    subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
    nextGemGrant: nextGemGrant ?? this.nextGemGrant,
    isRewardEligible: isRewardEligible ?? this.isRewardEligible,
    isAdultVerified: isAdultVerified ?? this.isAdultVerified,
    isPhoneVerified: isPhoneVerified ?? this.isPhoneVerified,
    nsfwEnabled: nsfwEnabled ?? this.nsfwEnabled,
    adWatchCount: adWatchCount ?? this.adWatchCount,
    adNoExpiry: adNoExpiry ?? this.adNoExpiry,
    withdrawRequestedAt: withdrawRequestedAt ?? this.withdrawRequestedAt,
    nicknameChangedAt: nicknameChangedAt ?? this.nicknameChangedAt,
    nickname: nickname ?? this.nickname,
    firstContentPosted: firstContentPosted ?? this.firstContentPosted,
    uiLanguage: uiLanguage ?? this.uiLanguage,
    gameLanguage: gameLanguage ?? this.gameLanguage,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    preferredCategory: preferredCategory ?? this.preferredCategory,
    preferredPlayMode: preferredPlayMode ?? this.preferredPlayMode,
    lastAttendanceAt: lastAttendanceAt ?? this.lastAttendanceAt,
    hasAchieved90Score: hasAchieved90Score ?? this.hasAchieved90Score,
    blockedUids: blockedUids ?? this.blockedUids,
  );
}

// ---------------------------------------------------------
// [2] v1.4 아키텍쳍: 백엔드 API가 유일한 상태 공급원
//     fetchMe() 로그인 직후 / 주요 액션 후 전체 필드 동기화
// ---------------------------------------------------------
class UserNotifier extends Notifier<UserState> {

  @override
  UserState build() {
    // Firebase는 세션 복원을 비동기로 처리한다.
    // currentUser를 스냅샷으로 읽으면 앱 시작 시점에 uid가 없어 fetchMe가 호출되지 않는다.
    // authStateChanges 스트림을 구독해 로그인/세션 복원 시 자동으로 동기화한다.
    final sub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _registerFcmToken();
        fetchMe();
      }
    });
    ref.onDispose(sub.cancel);
    return UserState.empty();
  }

  Future<void> _registerFcmToken() async {
    if (kIsWeb) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final token = await messaging.getToken();
      if (token != null) {
        await ref.read(apiClientProvider).registerFcmToken(token);
      }
      final sub = messaging.onTokenRefresh.listen(
        (t) => ref.read(apiClientProvider).registerFcmToken(t).ignore(),
      );
      ref.onDispose(sub.cancel);
    } catch (_) {}
  }

  void updateLanguage({String? uiLanguage, String? gameLanguage}) {
    state = state.copyWith(uiLanguage: uiLanguage, gameLanguage: gameLanguage);
  }

  void updateNotifications(bool enabled) {
    state = state.copyWith(notificationsEnabled: enabled);
  }

  void updatePreferences({String? category, String? playMode}) {
    state = state.copyWith(preferredCategory: category, preferredPlayMode: playMode);
  }

  void syncBalance(int coinBalance) {
    state = state.copyWith(coins: coinBalance);
  }

  /// 출석 수령 확정 직후 마지막 출석 시각을 반영한다.
  /// 홈 화면이 재생성돼도(fetchMe 재호출 전까지) 배너가 '완료' 상태를 유지한다.
  void markAttendanceClaimed() {
    state = state.copyWith(lastAttendanceAt: DateTime.now());
  }

  /// 서버 차감이 백그라운드로 진행되는 경우(멀티 행동 제출) 표시 잔액을 먼저 반영한다.
  /// 실제 값은 서버가 알려주는 즉시 syncBalance로 덮어쓴다.
  void adjustCoins(int delta) {
    final next = state.coins + delta;
    state = state.copyWith(coins: next < 0 ? 0 : next);
  }

  /// 광고 시청 시작 시 UI에 남은 횟수를 즉시 반영(선차감)하고, 시청 실패 시
  /// delta: -1로 되돌린다. 실제 DB 반영은 시청 완료 시 백엔드 호출로 처리된다.
  void adjustAdWatchCount(int delta) {
    state = state.copyWith(adWatchCount: state.adWatchCount + delta);
  }

  void updateBalance({int? coin, int? gem}) {
    state = state.copyWith(
      coins: coin ?? state.coins,
      gems: gem ?? state.gems,
    );
  }

  /// 차단/해제 성공 직후 로컬 상태 즉시 반영 (재조회 없이 채팅 필터 등에 적용)
  void setUserBlocked(String uid, bool blocked) {
    final list = [...state.blockedUids];
    if (blocked && !list.contains(uid)) list.add(uid);
    if (!blocked) list.remove(uid);
    state = state.copyWith(blockedUids: list);
  }

  static bool _parseIsProCreator(dynamic grade) {
    if (grade is Map) return grade['grade'] == 'pro_creator';
    return grade?.toString() == 'pro_creator';
  }

  static String _parseCreatorGrade(dynamic grade) {
    if (grade is Map) return grade['grade'] as String? ?? 'player';
    return grade?.toString() ?? 'player';
  }

  Future<void> fetchMe() async {
    try {
      final data = await ref.read(apiClientProvider).getMe();
      DateTime? parseDt(dynamic v) => v is String ? DateTime.tryParse(v) : null;
      state = UserState(
        coins: data['coin'] as int? ?? 0,
        gems: data['gem'] as int? ?? 0,
        isPro: (data['subscription_plan'] as String?) == 'pro',
        isProCreator: _parseIsProCreator(data['creator_grade']),
        creatorGrade: _parseCreatorGrade(data['creator_grade']),
        subscriptionExpiresAt: parseDt(data['subscription_expires_at']),
        nextGemGrant: parseDt(data['next_gem_grant']),
        isRewardEligible: data['is_reward_eligible'] as bool? ?? false,
        isAdultVerified: data['is_adult_verified'] as bool? ?? false,
        isPhoneVerified: data['is_phone_verified'] as bool? ?? false,
        nsfwEnabled: data['nsfw_enabled'] as bool? ?? false,
        adWatchCount: data['ad_watch_count'] as int? ?? 0,
        adNoExpiry: parseDt(data['ad_no_expiry']),
        withdrawRequestedAt: parseDt(data['withdraw_requested_at']),
        nicknameChangedAt: parseDt(data['nickname_changed_at']),
        nickname: data['nickname'] as String? ?? '',
        firstContentPosted: data['first_content_posted'] as bool? ?? false,
        uiLanguage: data['ui_language'] as String? ?? 'ko',
        gameLanguage: data['game_language'] as String? ?? 'ko',
        notificationsEnabled: data['notifications_enabled'] as bool? ?? false,
        preferredCategory: data['preferred_category'] as String? ?? 'all',
        preferredPlayMode: data['preferred_play_mode'] as String? ?? 'all',
        lastAttendanceAt: parseDt(data['last_attendance_at']),
        hasAchieved90Score: data['has_achieved_90_score'] as bool? ?? false,
        blockedUids: (data['blocked_uids'] as List?)?.cast<String>() ?? const [],
      );
    } catch (_) {}
  }
}

// ---------------------------------------------------------
// [3] 전역 Provider
// ---------------------------------------------------------
final userProvider = NotifierProvider<UserNotifier, UserState>(() {
  return UserNotifier();
});
