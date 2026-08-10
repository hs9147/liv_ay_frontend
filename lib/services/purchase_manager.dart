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
    // 웹: 토스 결제 (주문 준비/승인 모두 로그인을 요구한다)
    if (kIsWeb) {
      if (!await ensureLoggedIn()) return;
      final labels = _payButtonLabels();
      if (labels == null) return;

      try {
        final tossService = TossPaymentService(apiClient);
        await tossService.loadTossPaymentScript();

        await tossService.startPayment(
          productId: productId,
          successUrl: '${Uri.base.origin}/payment/success',
          failUrl: '${Uri.base.origin}/payment/fail',
          payLabel: labels.$1,
          cancelLabel: labels.$2,
        );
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

  /// 웹 결제 복귀 처리 — 토스가 successUrl로 돌려보낸 결제를 승인하고 젬을 받는다.
  /// 승인 전까지는 청구가 확정되지 않으므로 복귀 직후 반드시 호출해야 한다.
  Future<void> completePendingWebPayment() async {
    final result = TossPaymentService.takeRedirectResult();
    if (result == null) return;

    if (!result.isSuccess) {
      _showSnackBar((l10n) => l10n.purchaseFailed);
      return;
    }
    if (!await ensureLoggedIn()) return;

    try {
      final res = await TossPaymentService(apiClient).confirmPayment(
        orderId: result.orderId!,
        paymentKey: result.paymentKey!,
        amount: result.amount!,
      );
      final gemBalance = res['gem_balance'];
      _showSnackBar((l10n) => l10n.purchaseGemCharged(gemBalance.toString()));
      _refreshUserBalance();
    } catch (_) {
      _showSnackBar((l10n) => l10n.purchaseVerificationFailed);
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

  /// 결제창의 (결제, 취소) 버튼 문구. context를 async 경계 밖에서 읽는다.
  (String, String)? _payButtonLabels() {
    final context = navigatorKey.currentContext;
    if (context == null) return null;
    final l10n = AppLocalizations.of(context);
    return (l10n.storePurchaseButton, l10n.cancel);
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
