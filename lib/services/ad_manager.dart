import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../core/api_client.dart';
import '../core/app_globals.dart';
import '../providers/user_provider.dart';

class AdManager {
  RewardedAd? _rewardedAd;
  bool _isAdLoaded = false;
  InterstitialAd? _interstitialAd;

  // 출시 전 AdMob 콘솔에서 발급받은 운영 광고 단위 ID로 교체 필요 (F-P0-4)
  // 아래는 Google 공식 테스트 '리워드 광고 단위' ID (App ID '~'가 아닌 광고 단위 ID '/')
  final String _adUnitId = defaultTargetPlatform == TargetPlatform.android
      ? 'ca-app-pub-3940256099942544/5224354917'
      : 'ca-app-pub-3940256099942544/1712485313';

  // 출시 전 교체 필요 (F-P0-4) — Google 공식 테스트 '전면 광고 단위' ID
  final String _interstitialAdUnitId = defaultTargetPlatform == TargetPlatform.android
      ? 'ca-app-pub-3940256099942544/1033173712'
      : 'ca-app-pub-3940256099942544/4411468910';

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

    if (kIsWeb) {
      onError('web에서는 광고 시청이 지원되지 않습니다. 모바일 앱에서 이용해주세요.');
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
        } // "20코인이 지급되었습니다."
        onRewardGranted(); // UI 업데이트 (Riverpod 재화 증가 등)
      } catch (e) {
        // 하루 3회 초과 시 백엔드에서 에러(429) 반환
        onError("오늘 광고 시청 한도(3회)를 초과했습니다.");
      }
    });
  }

  void loadInterstitialAd() {
    if (kIsWeb || _isAdDisabledForUser()) return;
    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitialAd = ad,
        onAdFailedToLoad: (_) => _interstitialAd = null,
      ),
    );
  }

  /// 전면 광고 표시 (다음 턴 대기 등 자연스러운 로딩 지점에서 호출).
  /// 준비되지 않았거나 광고 비활성 사용자면 조용히 무시한다.
  void showInterstitialAd() {
    if (kIsWeb || _isAdDisabledForUser()) return;
    final ad = _interstitialAd;
    if (ad == null) return;
    _interstitialAd = null; // 중복 show() 방지
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        loadInterstitialAd();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        loadInterstitialAd();
      },
    );
    ad.show();
  }
}

final adManager = AdManager();
