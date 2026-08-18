import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../core/api_client.dart';
import '../core/app_globals.dart';
import '../providers/user_provider.dart';

enum AdErrorCode {
  adDisabled,
  webUnsupported,
  notReady,
  playbackError,
  dailyLimitExceeded,
}

class AdManager {
  RewardedAd? _rewardedAd;
  bool _isAdLoaded = false;

  // 리워드(보상) 광고 단위. Android는 운영값이고, iOS는 아직 Google 공식 테스트 계정
  // (3940256099942544) 것이다. iOS 출시 전 AdMob에 iOS 앱을 등록해 발급받은
  // 광고 단위 ID로 바꿔야 한다.
  final String _adUnitId = defaultTargetPlatform == TargetPlatform.android
      ? 'ca-app-pub-4573554770588783/5530134590'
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

  /// [onRewardGranted]는 지급 후 코인 잔액을 전달한다(호출부에서 잔액 동기화용).
  /// [onError]는 로컬라이즈용 에러 코드를 전달한다 (AdErrorCode 참고).
  /// 호출부에서 AppLocalizations로 변환해 표시해야 한다.
  void showAd({
    required void Function(int coinBalance) onRewardGranted,
    required void Function(AdErrorCode) onError,
  }) {
    if (_isAdDisabledForUser()) {
      onError(AdErrorCode.adDisabled);
      return;
    }

    if (kIsWeb) {
      onError(AdErrorCode.webUnsupported);
      return;
    }

    if (!_isAdLoaded || _rewardedAd == null) {
      onError(AdErrorCode.notReady);
      return;
    }

    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadAd();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        onError(AdErrorCode.playbackError);
      },
    );

    // 3. 광고 재생 및 보상 로직
    _rewardedAd!.show(onUserEarnedReward: (AdWithoutView ad, RewardItem reward) async {
      if (kDebugMode) {
        debugPrint("🎁 유저가 광고를 끝까지 시청함!");
      }

      try {
        // ⭐️ 백엔드에 광고 시청 완료 API(POST /auth/ad-watch) 전송
        final res = await apiClient.post('/auth/ad-watch');
        if (kDebugMode) {
          debugPrint('${res.data['message']}');
        } // "10코인이 지급되었습니다."
        onRewardGranted(res.data['coin_balance'] as int); // UI 업데이트 (재화 동기화)
      } catch (e) {
        // 하루 3회 초과 시 백엔드에서 에러(429) 반환
        onError(AdErrorCode.dailyLimitExceeded);
      }
    });
  }
}

final adManager = AdManager();
