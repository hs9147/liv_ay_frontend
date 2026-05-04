import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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

  const UserState({
    required this.coins,
    required this.gems,
    required this.isRewardEligible,
    required this.adViewsToday,
    required this.isPro,
  });

  UserState copyWith({
    int? coins,
    int? gems,
    bool? isRewardEligible,
    int? adViewsToday,
    bool? isPro,
  }) {
    return UserState(
      coins: coins ?? this.coins,
      gems: gems ?? this.gems,
      isRewardEligible: isRewardEligible ?? this.isRewardEligible,
      adViewsToday: adViewsToday ?? this.adViewsToday,
      isPro: isPro ?? this.isPro,
    );
  }
}

// ---------------------------------------------------------
// [2] v2.0 아키텍처: Firestore 스트림이 유일한 진실 공급원
//   - 클라이언트에서 직접 재화를 계산하는 메서드 전부 제거
//   - build()에서 Firestore를 구독하여 서버 변경사항을 즉시 반영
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
        state = UserState(
          coins: data['coin'] as int? ?? 0,
          gems: data['gem'] as int? ?? 0,
          isRewardEligible: data['is_reward_eligible'] as bool? ?? false,
          adViewsToday: data['ad_views_today'] as int? ?? 0,
          isPro: (data['subscription_plan'] as String?) == 'pro',
        );
      });
      // 화면 이탈 또는 로그아웃 시 구독 해제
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

  // API 응답으로 Firestore 반영 전 즉각적인 잔액 낙관적 업데이트
  void syncBalance(int coinBalance) {
    state = state.copyWith(coins: coinBalance);
  }

  // 명시적 재조회 (당겨서 새로고침 등)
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
    } catch (e) {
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
