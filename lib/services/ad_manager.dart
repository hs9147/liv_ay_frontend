import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flutter/foundation.dart';
import '../core/api_client.dart';

class AdManager {
  RewardedAd? _rewardedAd;
  bool _isAdLoaded = false;

  // 테스트용 광고 단위 ID (출시 전 반드시 본인 AdMob ID로 교체 필요)
  final String _adUnitId = defaultTargetPlatform == TargetPlatform.android
      ? 'ca-app-pub-3940256099942544/5224354917'
      : 'ca-app-pub-3940256099942544/1712485313';

  // 1. 광고 미리 불러오기 (상점 진입 시 호출)
  void loadAd() {
    RewardedAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isAdLoaded = true;
          print('✅ 보상형 광고 로드 완료');
        },
        onAdFailedToLoad: (error) {
          print('❌ 광고 로드 실패: $error');
          _isAdLoaded = false;
        },
      ),
    );
  }

  // 2. 유저가 "광고 보고 코인 받기" 클릭 시 호출
  void showAd({required Function() onRewardGranted, required Function(String) onError}) {
    if (!_isAdLoaded || _rewardedAd == null) {
      onError("광고가 아직 준비되지 않았습니다. 잠시 후 다시 시도해주세요.");
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadAd(); // 다음 광고를 위해 미리 로드
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        onError("광고 재생 중 오류가 발생했습니다.");
      },
    );

    // 3. 광고 재생 및 보상 로직
    _rewardedAd!.show(onUserEarnedReward: (AdWithoutView ad, RewardItem reward) async {
      print("🎁 유저가 광고를 끝까지 시청함!");
      
      try {
        // ⭐️ 백엔드에 광고 시청 완료 API(POST /auth/ad-watch) 전송
        final res = await apiClient.post('/auth/ad-watch');
        print(res.data['message']); // "20코인이 지급되었습니다."
        onRewardGranted(); // UI 업데이트 (Riverpod 재화 증가 등)
      } catch (e) {
        // 하루 5회 초과 시 백엔드에서 에러(429) 반환
        onError("오늘 광고 시청 한도(3회)를 초과했습니다.");
      }
    });
  }
}

final adManager = AdManager(); // 싱글톤