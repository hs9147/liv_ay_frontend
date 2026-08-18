import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../providers/user_provider.dart';

/// PRO 미구독자에게만 표시되는 배너 광고. 하단 내비게이션 바 위에 배치한다.
class BannerAdWidget extends ConsumerStatefulWidget {
  const BannerAdWidget({super.key});

  @override
  ConsumerState<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends ConsumerState<BannerAdWidget> {
  BannerAd? _bannerAd;
  bool _adLoadedOrLoading = false;

  // 교체 필요 — 앱 ID는 운영값(ca-app-pub-4573554770588783~...)인데 아래 광고 단위는
  // 아직 Google 공식 테스트 계정(3940256099942544) 것이다. 이대로 배포하면 운영에서
  // 테스트 광고가 나가 수익이 발생하지 않는다.
  // 아래는 Google 공식 테스트 '배너 광고 단위' ID
  static final String _adUnitId = defaultTargetPlatform == TargetPlatform.android
      ? 'ca-app-pub-3940256099942544/6300978111'
      : 'ca-app-pub-3940256099942544/2934735716';

  @override
  void initState() {
    super.initState();
  }

  void _loadAd() {
    if (_adLoadedOrLoading) return;
    _adLoadedOrLoading = true;
    final ad = BannerAd(
      adUnitId: _adUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (mounted) setState(() => _bannerAd = ad as BannerAd);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) {
            setState(() {
              _bannerAd = null;
              _adLoadedOrLoading = false;
            });
          }
        },
      ),
    );
    ad.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    
    // 기본값은 끄기 (유저 정보가 로드되기 전에는 배너 광고를 요청하거나 노출하지 않음)
    if (user.nickname.isEmpty) {
      return const SizedBox.shrink();
    }

    // 조건 확인 (PRO 구독 등으로 광고 비활성화 상태이거나 웹 환경인 경우 끄기)
    if (user.isAdDisabled || kIsWeb) {
      return const SizedBox.shrink();
    }

    // 조건이 확인되면 배너 로드 및 보이기
    _loadAd();

    final ad = _bannerAd;
    if (ad == null) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}
