import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../core/api_client.dart'; // 앞서 만든 통신 코어

class PurchaseManager {
  final InAppPurchase _iap = InAppPurchase.instance;
  late StreamSubscription<List<PurchaseDetails>> _subscription;

  // 1. 결제 모듈 초기화 (앱 시작 시 호출해야 함)
  void initialize() {
    _subscription = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _subscription.cancel(),
      onError: (error) => print("결제 스트림 에러: $error"),
    );
  }

  // 2. 백엔드에서 준 상품 ID로 결제창 띄우기 (예: "gem_6_5500")
  Future<void> buyProduct(String productId) async {
    final bool available = await _iap.isAvailable();
    if (!available) {
      print("스토어 결제를 사용할 수 없는 환경입니다.");
      return;
    }

    // 스토어에서 상품 정보 조회
    final ProductDetailsResponse response = await _iap.queryProductDetails({productId});
    if (response.notFoundIDs.isNotEmpty) {
      print("상품을 찾을 수 없습니다: $productId");
      return;
    }

    // 결제창 호출!
    final PurchaseParam purchaseParam = PurchaseParam(productDetails: response.productDetails.first);
    await _iap.buyConsumable(purchaseParam: purchaseParam);
  }

  // 3. 결제 결과(영수증) 수신 및 백엔드 검증 요청
  Future<void> _onPurchaseUpdate(List<PurchaseDetails> purchaseDetailsList) async {
    for (final purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.status == PurchaseStatus.pending) {
        print("결제 진행 중...");
      } else if (purchaseDetails.status == PurchaseStatus.error) {
        print("결제 실패: ${purchaseDetails.error}");
      } else if (purchaseDetails.status == PurchaseStatus.purchased || 
                 purchaseDetails.status == PurchaseStatus.restored) {
        
        // ⭐️ 가장 중요한 보안 로직: 스토어 영수증을 백엔드 서버로 보냄
        try {
          String receiptData = purchaseDetails.verificationData.serverVerificationData;
          String store = defaultTargetPlatform == TargetPlatform.iOS ? 'apple_store' : 'google_play';

          final res = await apiClient.post('/credit/purchase', data: {
            "product_id": purchaseDetails.productID,
            "store": store,
            "store_receipt": receiptData // 영수증 원문 (Base64)
          });
          
          print("✅ 결제 검증 및 재화 지급 성공! : ${res.data}");
          
          // 검증 성공 후 스토어에 "결제 완료 처리(소비)" 요청
          if (purchaseDetails.pendingCompletePurchase) {
            await _iap.completePurchase(purchaseDetails);
          }
        } catch (e) {
          print("❌ 백엔드 영수증 검증 실패 (어뷰징 의심 또는 네트워크 오류)");
        }
      }
    }
  }

  void dispose() => _subscription.cancel();
}

// 전역 싱글톤 (main.dart에서 initialize() 호출)
final purchaseManager = PurchaseManager();