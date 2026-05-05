import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';

// ---------------------------------------------------------
// [1] UserState: 유저 재화 및 구독 상태 불변 객체
// ---------------------------------------------------------
class UserState {
  final int coins;
  final int gems;
  final bool isRewardEligible;
  final int adViewsToday;
  final bool isPro;
  final DateTime? adNoExpiry;

  const UserState({
    required this.coins,
    required this.gems,
    required this.isRewardEligible,
    required this.adViewsToday,
    required this.isPro,
    this.adNoExpiry,
  });

  // credits.ad_no_expiry가 현재 시각 이후이면 광고 비활성
  bool get isAdDisabled =>
      adNoExpiry != null && adNoExpiry!.isAfter(DateTime.now());

  UserState copyWith({
    int? coins,
    int? gems,
    bool? isRewardEligible,
    int? adViewsToday,
    bool? isPro,
    DateTime? adNoExpiry,
  }) {
    return UserState(
      coins: coins ?? this.coins,
      gems: gems ?? this.gems,
      isRewardEligible: isRewardEligible ?? this.isRewardEligible,
      adViewsToday: adViewsToday ?? this.adViewsToday,
      isPro: isPro ?? this.isPro,
      adNoExpiry: adNoExpiry ?? this.adNoExpiry,
    );
  }
}

// ---------------------------------------------------------
// [2] v2.0 아키텍처: Firestore 스트림이 유일한 진실 공급원
// ---------------------------------------------------------
class UserNotifier extends Notifier<UserState> {

  @override
  UserState build() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> sub =
          FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .snapshots()
              .listen((snap) {
        if (!snap.exists) return;
        final data = snap.data()!;
        final credits = data['credits'] as Map<String, dynamic>?;
        final adNoExpiryTs = credits?['ad_no_expiry'];
        final DateTime? adNoExpiry = adNoExpiryTs is Timestamp
            ? adNoExpiryTs.toDate()
            : null;

        state = UserState(
          coins: data['coin'] as int? ?? 0,
          gems: data['gem'] as int? ?? 0,
          isRewardEligible: data['is_reward_eligible'] as bool? ?? false,
          adViewsToday: data['ad_views_today'] as int? ?? 0,
          isPro: (data['subscription_plan'] as String?) == 'pro',
          adNoExpiry: adNoExpiry,
        );
      });
      ref.onDispose(sub.cancel);
    }

    return const UserState(
      coins: 0,
      gems: 0,
      isRewardEligible: false,
      adViewsToday: 0,
      isPro: false,
    );
  }

  void syncBalance(int coinBalance) {
    state = state.copyWith(coins: coinBalance);
  }

  Future<void> fetchMe() async {
    try {
      final data = await apiClient.getMe();
      state = state.copyWith(
        coins: data['coin'] as int? ?? state.coins,
        gems: data['gem'] as int? ?? state.gems,
        isRewardEligible:
            data['is_reward_eligible'] as bool? ?? state.isRewardEligible,
        isPro: (data['subscription_plan'] as String?) == 'pro',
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
