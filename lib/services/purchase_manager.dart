import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../core/api_client.dart';
import '../core/app_globals.dart';
import '../providers/user_provider.dart';

class PurchaseManager {
  final InAppPurchase _iap = InAppPurchase.instance;
  late StreamSubscription<List<PurchaseDetails>> _subscription;

  void initialize() {
    _subscription = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _subscription.cancel(),
      onError: (_) => _showSnackBar('결제 스트림 오류가 발생했습니다.'),
    );
  }

  Future<void> buyProduct(String productId) async {
    final bool available = await _iap.isAvailable();
    if (!available) {
      _showSnackBar('스토어 결제를 사용할 수 없는 환경입니다.');
      return;
    }

    final ProductDetailsResponse response =
        await _iap.queryProductDetails({productId});
    if (response.notFoundIDs.isNotEmpty) {
      _showSnackBar('상품을 찾을 수 없습니다: $productId');
      return;
    }

    final purchaseParam =
        PurchaseParam(productDetails: response.productDetails.first);
    await _iap.buyConsumable(purchaseParam: purchaseParam);
  }

  Future<void> _onPurchaseUpdate(
      List<PurchaseDetails> purchaseDetailsList) async {
    for (final purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.status == PurchaseStatus.error) {
        _showSnackBar('결제에 실패했습니다. 다시 시도해 주세요.');
      } else if (purchaseDetails.status == PurchaseStatus.purchased ||
          purchaseDetails.status == PurchaseStatus.restored) {
        await _verifyAndComplete(purchaseDetails);
      }
    }
  }

  Future<void> _verifyAndComplete(PurchaseDetails purchaseDetails) async {
    try {
      final receiptData =
          purchaseDetails.verificationData.serverVerificationData;
      // F-P0-1: 백엔드는 'app_store'만 인식 ('apple_store' 아님)
      final store = defaultTargetPlatform == TargetPlatform.iOS
          ? 'app_store'
          : 'google_play';

      final res = await apiClient.verifyPurchase(
        purchaseDetails.productID,
        store,
        receiptData,
      );

      final gemBalance = res['gem_balance'];
      _showSnackBar('💎 보석이 충전되었습니다! (잔액: ${gemBalance}보석)');
      _refreshUserBalance();

      if (purchaseDetails.pendingCompletePurchase) {
        await _iap.completePurchase(purchaseDetails);
      }
    } catch (_) {
      _showSnackBar('결제 검증에 실패했습니다. 영수증을 보관해 주세요.');
    }
  }

  void _showSnackBar(String message) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _refreshUserBalance() {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    ProviderScope.containerOf(context).read(userProvider.notifier).fetchMe();
  }

  void dispose() => _subscription.cancel();
}

final purchaseManager = PurchaseManager();
