import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';

// 웹 전용: dart:js 조건부 임포트
import 'toss_payment_js_stub.dart'
    if (dart.library.html) 'toss_payment_js_web.dart';

/// 토스페이먼츠 결제위젯 연동 서비스 (웹 전용)
/// https://docs.tosspayments.com/reference/widget-sdk
class TossPaymentService {
  static const String clientKey = String.fromEnvironment(
    'TOSS_CLIENT_KEY',
    defaultValue: 'test_ck_D5GePWvyJnrK0W0k6q8gLzN97Eoq', // 테스트 키
  );

  final ApiClient _apiClient;

  TossPaymentService(this._apiClient);

  /// 토스 결제위젯 SDK 로드 (웹 전용)
  Future<void> loadTossPaymentScript() async {
    if (!kIsWeb) {
      throw UnsupportedError('Toss Payment Widget is only supported on web');
    }

    // 이미 로드되어 있는지 확인
    if (_isScriptLoaded()) {
      return;
    }

    final completer = Completer<void>();

    // 스크립트 태그 생성
    context.callMethod('eval', [
      '''
      (function() {
        var script = document.createElement('script');
        script.src = 'https://js.tosspayments.com/v1/payment-widget';
        script.onload = function() {
          window.tossPaymentWidgetLoaded = true;
        };
        script.onerror = function() {
          window.tossPaymentWidgetLoadError = true;
        };
        document.head.appendChild(script);
      })();
      '''
    ]);

    // 로드 완료 대기 (최대 10초)
    var attempts = 0;
    Timer.periodic(const Duration(milliseconds: 100), (timer) {
      attempts++;
      if (_isScriptLoaded()) {
        timer.cancel();
        completer.complete();
      } else if (attempts > 100) {
        // 10초 타임아웃
        timer.cancel();
        completer.completeError(TimeoutException('Toss script load timeout'));
      }
    });

    await completer.future;
  }

  bool _isScriptLoaded() {
    try {
      return context['tossPaymentWidgetLoaded'] == true;
    } catch (e) {
      return false;
    }
  }

  /// 결제 프로세스 시작 (비회원도 접근 가능)
  ///
  /// 1. 백엔드에서 주문 ID 생성 (비회원도 가능)
  /// 2. 토스 결제위젯 초기화
  /// 3. 결제 승인 후 백엔드 confirm (로그인 필요)
  Future<Map<String, dynamic>> startPayment({
    required String productId,
    required String successUrl,
    required String failUrl,
  }) async {
    if (!kIsWeb) {
      throw UnsupportedError('Toss payment is web-only');
    }

    // 1. 백엔드 prepare 호출 (비회원도 가능)
    // ApiClient의 인터셉터가 Authorization 헤더를 추가하지만,
    // 백엔드에서는 인증 없이도 prepare 가능
    final prepareResponse = await _apiClient.tossPreparePayment(productId);

    final orderId = prepareResponse['order_id'] as String;
    final amount = prepareResponse['amount'] as int;
    final orderName = prepareResponse['order_name'] as String;
    final customerEmail = prepareResponse['customer_email'] as String?;
    final customerName = prepareResponse['customer_name'] as String?;

    // 2. 토스 결제위젯 초기화 및 결제 요청
    // (실제 구현은 위젯에서 JS interop으로 처리)
    return {
      'order_id': orderId,
      'amount': amount,
      'order_name': orderName,
      'customer_email': customerEmail,
      'customer_name': customerName,
      'client_key': clientKey,
      'success_url': successUrl,
      'fail_url': failUrl,
    };
  }

  /// 결제 승인 처리 (성공 URL로 리다이렉트된 후 호출)
  ///
  /// IMPORTANT: confirm은 로그인 필요
  /// - 비회원이 prepare로 주문 생성 후 결제 완료
  /// - 토스 승인 완료 후 이 함수 호출 전 로그인 필요
  /// - 로그인한 사용자에게 젬 지급
  Future<Map<String, dynamic>> confirmPayment({
    required String orderId,
    required String paymentKey,
    required int amount,
  }) async {
    return await _apiClient.tossConfirmPayment(orderId, paymentKey, amount);
  }
}

final tossPaymentServiceProvider = Provider<TossPaymentService>((ref) {
  return TossPaymentService(ref.read(apiClientProvider));
});
