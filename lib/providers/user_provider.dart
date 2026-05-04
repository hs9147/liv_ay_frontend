import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';

// ---------------------------------------------------------
// [1] UserState: 유저의 상태(데이터)를 담는 불변 객체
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
// [2] UserNotifier: Riverpod 2.0 최신 문법 (Notifier 상속)
// 기존 StateNotifier 대신 Notifier를 사용하여 에러를 원천 차단합니다.
// ---------------------------------------------------------
class UserNotifier extends Notifier<UserState> {
  
  @override
  UserState build() {
    // ⭐️ 초기 상태를 여기서 반환합니다.
    return const UserState(
      coins: 100, 
      gems: 0, 
      isRewardEligible: true,
      adViewsToday: 0,
      isPro: false,
    );
  }

  // ✅ 신규: 백엔드 상태를 Riverpod State로 동기화
  Future<void> fetchMe() async {
    try {
      final data = await apiClient.getMe();
      state = state.copyWith(
        coins: data['coin'] ?? state.coins,
        gems: data['gem'] ?? state.gems,
        isRewardEligible: data['is_reward_eligible'] ?? state.isRewardEligible,
        isPro: data['subscription_plan'] == 'pro',
      );
    } catch (e) {
      print("[System] 프로필 동기화 실패: $e");
    }
  }

  // 코인 잔액을 백엔드 응답(coin_balance) 기준으로 직접 갱신하는 메서드 추가
  void syncBalance(int coinBalance) {
    state = state.copyWith(coins: coinBalance);
  }

  // 코인 획득
  void addCoin(int amount) {
    state = state.copyWith(coins: state.coins + amount);
  }

  // 보석 획득
  void addGem(int amount) {
    state = state.copyWith(gems: state.gems + amount);
  }

  // 코인 소비 (성공 시 true 반환)
  bool spendCoin(int amount) {
    if (state.coins >= amount) {
      state = state.copyWith(coins: state.coins - amount);
      return true; 
    }
    return false; 
  }

  // 보석 소비
  bool spendGem(int amount) {
    if (state.gems >= amount) {
      state = state.copyWith(gems: state.gems - amount);
      return true;
    }
    return false;
  }

  // 광고 시청 보상
  bool watchAd() {
    if (state.adViewsToday < 5) {
      state = state.copyWith(
        coins: state.coins + 20, 
        adViewsToday: state.adViewsToday + 1, 
      );
      return true; 
    }
    return false; 
  }

  // 보석을 코인으로 교환
  bool exchangeGemForCoin(int gemAmount) {
    if (state.gems >= gemAmount) {
      state = state.copyWith(
        gems: state.gems - gemAmount, 
        coins: state.coins + (gemAmount * 50)
      );
      return true;
    }
    return false;
  }

  // 서버와 데이터 동기화
  void syncWithServer({
    required int serverCoins, 
    required int serverGems, 
    required bool isRewardEligible,
    bool isPro = false,
  }) {
    state = state.copyWith(
      coins: serverCoins,
      gems: serverGems,
      isRewardEligible: isRewardEligible,
      isPro: isPro,
    );
  }
}

// ---------------------------------------------------------
// [3] 최신 NotifierProvider 선언
// ---------------------------------------------------------
final userProvider = NotifierProvider<UserNotifier, UserState>(() {
  return UserNotifier();
});