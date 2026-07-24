import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../core/api_client.dart';
import '../core/app_globals.dart';
import '../core/auth_guard.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import 'toss_payment_service.dart';

class PurchaseManager {
  final InAppPurchase _iap = InAppPurchase.instance;
  late StreamSubscription<List<PurchaseDetails>> _subscription;

  static const _subscriptionIds = {'pro_monthly'};

  void initialize() {
    _subscription = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _subscription.cancel(),
      onError: (_) => _showSnackBar((l10n) => l10n.purchaseStreamError),
    );
  }

  Future<void> buyProduct(String productId) async {
    // 웹: 토스 결제 (로그인 필수)
    if (kIsWeb) {
      final context = navigatorKey.currentContext;
      if (context == null) return;

      // 로그인 확인
      if (!await ensureLoggedIn()) {
        return;
      }

      try {
        final tossService = TossPaymentService(apiClient);
        await tossService.loadTossPaymentScript();

        final paymentData = await tossService.startPayment(
          productId: productId,
          successUrl: '${Uri.base.origin}/payment/success',
          failUrl: '${Uri.base.origin}/payment/fail',
        );

        // TODO: 토스 결제 위젯 표시 (JS interop 필요)
        // 현재는 준비만 완료된 상태
        _showSnackBar((l10n) => '토스 결제 준비 완료 (위젯 구현 필요)');
      } catch (e) {
        _showSnackBar((l10n) => l10n.purchaseFailed);
      }
      return;
    }

    // 모바일: 인앱 결제
    final bool available = await _iap.isAvailable();
    if (!available) {
      _showSnackBar((l10n) => l10n.purchaseStoreUnavailable);
      return;
    }

    final ProductDetailsResponse response =
        await _iap.queryProductDetails({productId});
    if (response.notFoundIDs.isNotEmpty) {
      _showSnackBar((l10n) => l10n.purchaseProductNotFound(productId));
      return;
    }

    final productDetails = response.productDetails.first;
    final purchaseParam = PurchaseParam(productDetails: productDetails);

    if (_subscriptionIds.contains(productId)) {
      await _iap.buyNonConsumable(purchaseParam: purchaseParam);
    } else {
      await _iap.buyConsumable(purchaseParam: purchaseParam);
    }
  }

  Future<void> restorePurchases() async {
    final bool available = await _iap.isAvailable();
    if (!available) {
      _showSnackBar((l10n) => l10n.purchaseStoreConnectFailed);
      return;
    }
    await _iap.restorePurchases();
  }

  Future<void> _onPurchaseUpdate(
      List<PurchaseDetails> purchaseDetailsList) async {
    for (final purchaseDetails in purchaseDetailsList) {
      if (purchaseDetails.status == PurchaseStatus.error) {
        _showSnackBar((l10n) => l10n.purchaseFailed);
        if (purchaseDetails.pendingCompletePurchase) {
          await _iap.completePurchase(purchaseDetails);
        }
      } else if (purchaseDetails.status == PurchaseStatus.purchased ||
          purchaseDetails.status == PurchaseStatus.restored) {
        await _verifyAndComplete(purchaseDetails);
      } else if (purchaseDetails.status == PurchaseStatus.canceled) {
        if (purchaseDetails.pendingCompletePurchase) {
          await _iap.completePurchase(purchaseDetails);
        }
      }
    }
  }

  Future<void> _verifyAndComplete(PurchaseDetails purchaseDetails) async {
    try {
      final receiptData =
          purchaseDetails.verificationData.serverVerificationData;
      final store = defaultTargetPlatform == TargetPlatform.iOS
          ? 'app_store'
          : 'google_play';

      final res = await apiClient.verifyPurchase(
        purchaseDetails.productID,
        store,
        receiptData,
      );

      final isSubscription =
          _subscriptionIds.contains(purchaseDetails.productID);
      if (isSubscription) {
        _showSnackBar((l10n) => l10n.purchaseProSubscriptionActivated);
      } else {
        final gemBalance = res['gem_balance'];
        _showSnackBar((l10n) => l10n.purchaseGemCharged(gemBalance.toString()));
      }
      _refreshUserBalance();

      if (purchaseDetails.pendingCompletePurchase) {
        await _iap.completePurchase(purchaseDetails);
      }
    } catch (_) {
      _showSnackBar((l10n) => l10n.purchaseVerificationFailed);
    }
  }

  void _showSnackBar(String Function(AppLocalizations) getMessage) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    final message = getMessage(AppLocalizations.of(context));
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
