import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../core/api_client.dart';
import '../core/app_globals.dart';
import '../providers/user_provider.dart';

class AdManager {
  RewardedAd? _rewardedAd;
  bool _isAdLoaded = false;

  // 출시 전 AdMob 콘솔에서 발급받은 운영 ID로 교체 필요 (F-P0-4)
  final String _adUnitId = defaultTargetPlatform == TargetPlatform.android
      ? 'ca-app-pub-3940256099942544/5224354917'
      : 'ca-app-pub-3940256099942544/1712485313';

  bool _isAdDisabledForUser() {
    final context = navigatorKey.currentContext;
    if (context == null) return false;
    return ProviderScope.containerOf(context).read(userProvider).isAdDisabled;
  }

  void loadAd() {
    if (_isAdDisabledForUser()) return;
    RewardedAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _isAdLoaded = true;
        },
        onAdFailedToLoad: (_) {
          _isAdLoaded = false;
        },
      ),
    );
  }

  void showAd({
    required void Function() onRewardGranted,
    required void Function(String) onError,
  }) {
    if (_isAdDisabledForUser()) {
      onError('광고 없는 이용권이 적용 중입니다.');
      return;
    }
    if (!_isAdLoaded || _rewardedAd == null) {
      onError('광고가 아직 준비되지 않았습니다. 잠시 후 다시 시도해주세요.');
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadAd();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        onError('광고 재생 중 오류가 발생했습니다.');
      },
    );

    _rewardedAd!.show(
      onUserEarnedReward: (AdWithoutView ad, RewardItem reward) async {
        try {
          await apiClient.watchAdCoin();
          onRewardGranted();
        } catch (_) {
          onError('오늘 광고 시청 한도(5회)를 초과했습니다.');
        }
      },
    );
  }
}

final adManager = AdManager();
