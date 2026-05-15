import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';

// ---------------------------------------------------------
// [1] UserState: 유저 재화 및 구독 상태 불변 객체
// ---------------------------------------------------------
class UserState {
  final int coins;
  final int gems;
  final bool isPro;
  final bool isProCreator;
  final DateTime? subscriptionExpiresAt;
  final bool isRewardEligible;
  final bool isAdultVerified;
  final int adWatchCount;
  final DateTime? adNoExpiry;
  final DateTime? withdrawRequestedAt;
  final DateTime? nicknameChangedAt;
  final String nickname;

  const UserState({
    required this.coins,
    required this.gems,
    required this.isPro,
    required this.isProCreator,
    this.subscriptionExpiresAt,
    required this.isRewardEligible,
    required this.isAdultVerified,
    required this.adWatchCount,
    this.adNoExpiry,
    this.withdrawRequestedAt,
    this.nicknameChangedAt,
    required this.nickname,
  });

  UserState.empty()
    : coins = 0,
      gems = 0,
      isPro = false,
      isProCreator = false,
      subscriptionExpiresAt = null,
      isRewardEligible = false,
      isAdultVerified = false,
      adWatchCount = 0,
      adNoExpiry = null,
      withdrawRequestedAt = null,
      nicknameChangedAt = null,
      nickname = '';

  // PRO 구독 중이거나 ad_no_expiry가 미래이면 광고 비활성
  bool get isAdDisabled {
    if (isPro || isProCreator) return true;
    if (adNoExpiry == null) return false;
    return adNoExpiry!.isAfter(DateTime.now());
  }

  bool get hasPendingWithdraw => withdrawRequestedAt != null;

  UserState copyWith({
    int? coins,
    int? gems,
    bool? isPro,
    bool? isProCreator,
    DateTime? subscriptionExpiresAt,
    bool? isRewardEligible,
    bool? isAdultVerified,
    int? adWatchCount,
    DateTime? adNoExpiry,
    DateTime? withdrawRequestedAt,
    DateTime? nicknameChangedAt,
    String? nickname,
  }) => UserState(
    coins: coins ?? this.coins,
    gems: gems ?? this.gems,
    isPro: isPro ?? this.isPro,
    isProCreator: isProCreator ?? this.isProCreator,
    subscriptionExpiresAt: subscriptionExpiresAt ?? this.subscriptionExpiresAt,
    isRewardEligible: isRewardEligible ?? this.isRewardEligible,
    isAdultVerified: isAdultVerified ?? this.isAdultVerified,
    adWatchCount: adWatchCount ?? this.adWatchCount,
    adNoExpiry: adNoExpiry ?? this.adNoExpiry,
    withdrawRequestedAt: withdrawRequestedAt ?? this.withdrawRequestedAt,
    nicknameChangedAt: nicknameChangedAt ?? this.nicknameChangedAt,
    nickname: nickname ?? this.nickname,
  );
}

// ---------------------------------------------------------
// [2] v2.0 아키텍처: Firestore 스트림이 실시간 상태 공급원
//     fetchMe() 는 로그인 직후 / 주요 액션 후 전체 필드 동기화
// ---------------------------------------------------------
class UserNotifier extends Notifier<UserState> {
  
  @override
  UserState build() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _registerFcmToken();

      final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>
      
      // 프론트엔드는 Firestore 직접 접근 제거, 백엔드 API로 변경 필요
      sub = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots()
          .listen((snap) {
            if (!snap.exists) return;
            final data = snap.data()!;
            final credits = (data['credits'] as Map<String, dynamic>?) ?? {};
            final subscription = (data['subscription'] as Map<String, dynamic>?) ?? {};
            final creatorgrade = (data['creator_grade'] as Map<String, dynamic>?) ?? {};
            final daily = (data['daily_status'] as Map<String, dynamic>?) ?? {};

            DateTime? tsToDate(dynamic ts) =>
                ts is Timestamp ? ts.toDate() : null;

            state = UserState(
              coins: credits['coin'] as int? ?? 0,
              gems: credits['gem'] as int? ?? 0,
              isPro: (subscription['plan'] as String?) == 'pro',
              isProCreator: (creatorgrade['grade'] as String?) == 'pro_creator',
              subscriptionExpiresAt: tsToDate(subscription['expires_at']),
              isRewardEligible: data['is_reward_eligible'] as bool? ?? false,
              isAdultVerified: data['is_adult_verified'] as bool? ?? false,
              adWatchCount: daily['ad_watch_count'] as int? ?? 0,
              adNoExpiry: tsToDate(credits['ad_no_expiry']),
              withdrawRequestedAt: tsToDate(data['withdraw_requested_at']),
              nicknameChangedAt: tsToDate(data['nickname_changed_at']),
              nickname: data['nickname'] as String? ?? '',
            );
          });
      ref.onDispose(sub.cancel);
    }

    return UserState.empty();
  }

  Future<void> _registerFcmToken() async {
    if (kIsWeb) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final token = await messaging.getToken();
      if (token != null) {
        await apiClient.registerFcmToken(token);
      }
      final sub = messaging.onTokenRefresh.listen(
        (t) => apiClient.registerFcmToken(t).ignore(),
      );
      ref.onDispose(sub.cancel);
    } catch (_) {}
  }

  void syncBalance(int coinBalance) {
    state = state.copyWith(coins: coinBalance);
  }

  Future<void> fetchMe() async {
    try {
      final data = await apiClient.getMe();
      DateTime? parseDt(dynamic v) => v is String ? DateTime.tryParse(v) : null;
      state = UserState(
        coins: data['coin'] as int? ?? 0,
        gems: data['gem'] as int? ?? 0,
        isPro: (data['subscription_plan'] as String?) == 'pro',
        isProCreator: (data['creator_grade'] as String?) == 'pro_creator',
        subscriptionExpiresAt: parseDt(data['subscription_expires_at']),
        isRewardEligible: data['is_reward_eligible'] as bool? ?? false,
        isAdultVerified: data['is_adult_verified'] as bool? ?? false,
        adWatchCount: data['ad_watch_count'] as int? ?? 0,
        adNoExpiry: parseDt(data['ad_no_expiry']),
        withdrawRequestedAt: parseDt(data['withdraw_requested_at']),
        nicknameChangedAt: parseDt(data['nickname_changed_at']),
        nickname: data['nickname'] as String? ?? '',
      );
    } catch (_) {
      // 조용히 실패 — Firestore 스트림이 최신 상태를 유지함
    }
  }
}

// ---------------------------------------------------------
// [3] 전역 Provider
// ---------------------------------------------------------
final userProvider = NotifierProvider<UserNotifier, UserState>(() {
  return UserNotifier();
});
