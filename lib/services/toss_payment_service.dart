import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';

// 웹 전용: dart:js 조건부 임포트
import 'toss_payment_js_stub.dart'
    if (dart.library.html) 'toss_payment_js_web.dart';

/// 토스 결제창에서 successUrl/failUrl로 리다이렉트되어 돌아온 결과.
class TossPaymentReturn {
  /// 결제 성공 시 토스가 쿼리로 넘겨주는 값들. 실패 시에는 모두 null이다.
  final String? paymentKey;
  final String? orderId;
  final int? amount;

  const TossPaymentReturn({this.paymentKey, this.orderId, this.amount});

  bool get isSuccess => paymentKey != null && orderId != null && amount != null;
}

/// 토스페이먼츠 결제위젯(V2) 연동 서비스 (웹 전용)
/// https://docs.tosspayments.com/sdk/v2/js
class TossPaymentService {
  // 결제위젯은 '결제위젯 연동 키'(gck)를 쓴다. API 개별 연동 키(ck)로는 뜨지 않는다.
  // 실결제는 빌드 시 --dart-define=TOSS_CLIENT_KEY=live_gck_... 로 주입한다.
  static const String clientKey = String.fromEnvironment(
    'TOSS_CLIENT_KEY',
    defaultValue: 'test_gck_docs_Ovk5rk1EwkEbP0W43n07xlzm', // 문서용 테스트 키
  );

  static TossPaymentReturn? _redirectResult;

  final ApiClient _apiClient;

  TossPaymentService(this._apiClient);

  /// 앱 시작 시 1회 호출한다. 현재 주소가 토스 리다이렉트(successUrl/failUrl)면
  /// 결과를 보관한 뒤 주소창을 '/'로 되돌린다. 주소를 정리하지 않으면 새로고침
  /// 때마다 같은 결제를 다시 승인 시도하게 된다.
  static void captureRedirectResult() {
    if (!kIsWeb) return;

    final result = parseRedirectUri(Uri.base);
    if (result == null) return;

    _redirectResult = result;
    context.callMethod('eval', ["window.history.replaceState(null, '', '/')"]);
  }

  /// 주소를 결제 복귀 결과로 파싱한다. 결제 복귀 주소가 아니면 null.
  @visibleForTesting
  static TossPaymentReturn? parseRedirectUri(Uri uri) {
    final segments = uri.pathSegments;
    if (segments.length < 2 || segments[segments.length - 2] != 'payment') {
      return null;
    }

    switch (segments.last) {
      case 'success':
        final query = uri.queryParameters;
        return TossPaymentReturn(
          paymentKey: query['paymentKey'],
          orderId: query['orderId'],
          amount: int.tryParse(query['amount'] ?? ''),
        );
      case 'fail':
        return const TossPaymentReturn();
      default:
        return null;
    }
  }

  /// 보관된 리다이렉트 결과를 꺼낸다(1회성 — 중복 승인 방지).
  static TossPaymentReturn? takeRedirectResult() {
    final result = _redirectResult;
    _redirectResult = null;
    return result;
  }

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
        script.src = 'https://js.tosspayments.com/v2/standard';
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

  /// 결제 프로세스 시작 (로그인 필요 — 백엔드 prepare가 인증을 요구한다)
  ///
  /// 1. 백엔드에서 주문 ID 생성
  /// 2. 토스 결제위젯을 오버레이로 띄움
  /// 3. 사용자가 결제하면 successUrl로 리다이렉트 → 복귀 후 [confirmPayment]로 승인
  Future<void> startPayment({
    required String productId,
    required String successUrl,
    required String failUrl,
    required String payLabel,
    required String cancelLabel,
  }) async {
    if (!kIsWeb) {
      throw UnsupportedError('Toss payment is web-only');
    }

    final prepareResponse = await _apiClient.tossPreparePayment(productId);

    final config = jsonEncode({
      'clientKey': clientKey,
      'orderId': prepareResponse['order_id'],
      'orderName': prepareResponse['order_name'],
      'amount': prepareResponse['amount'],
      'customerEmail': prepareResponse['customer_email'],
      'customerName': prepareResponse['customer_name'],
      'successUrl': successUrl,
      'failUrl': failUrl,
      'payLabel': payLabel,
      'cancelLabel': cancelLabel,
    });

    context.callMethod('eval', ['($_widgetScript)($config)']);
  }

  /// 결제 승인 처리 (successUrl로 리다이렉트되어 돌아온 후 호출)
  ///
  /// 승인이 끝나야 실제 청구가 확정되고 젬이 지급된다.
  Future<Map<String, dynamic>> confirmPayment({
    required String orderId,
    required String paymentKey,
    required int amount,
  }) async {
    return await _apiClient.tossConfirmPayment(orderId, paymentKey, amount);
  }
}

// Flutter 웹은 화면을 캔버스로 그리므로 결제위젯이 붙을 DOM이 없다.
// 캔버스 위에 오버레이 <div>를 직접 만들어 그 안에 위젯을 렌더링한다.
const String _widgetScript = r'''
function (cfg) {
  var doc = document;
  if (doc.getElementById('toss-overlay')) return;

  var overlay = doc.createElement('div');
  overlay.id = 'toss-overlay';
  overlay.style.cssText = 'position:fixed;top:0;left:0;right:0;bottom:0;' +
    'z-index:2147483647;background:rgba(0,0,0,.6);overflow-y:auto';

  var panel = doc.createElement('div');
  panel.style.cssText = 'background:#fff;max-width:480px;margin:24px auto;' +
    'border-radius:12px;padding:16px';
  panel.innerHTML =
    '<div id="toss-methods"></div><div id="toss-agreement"></div>' +
    '<div style="display:flex;gap:8px;margin-top:12px">' +
    '<button id="toss-cancel" style="flex:1;padding:14px;border:1px solid #ddd;' +
    'background:#fff;border-radius:8px;font-size:15px;cursor:pointer"></button>' +
    '<button id="toss-pay" style="flex:2;padding:14px;border:0;background:#3182f6;' +
    'color:#fff;border-radius:8px;font-size:15px;cursor:pointer"></button>' +
    '</div>';
  overlay.appendChild(panel);
  doc.body.appendChild(overlay);

  var payBtn = doc.getElementById('toss-pay');
  var cancelBtn = doc.getElementById('toss-cancel');
  payBtn.textContent = cfg.payLabel;
  cancelBtn.textContent = cfg.cancelLabel;
  cancelBtn.onclick = function () { overlay.remove(); };

  var widgets = TossPayments(cfg.clientKey).widgets({
    customerKey: TossPayments.ANONYMOUS
  });

  // 금액이 정해지기 전에는 결제 UI를 그릴 수 없다(setAmount → render 순서 고정).
  // 다 그려질 때까지 결제 버튼을 잠가 둔다.
  payBtn.disabled = true;
  widgets.setAmount({ currency: 'KRW', value: cfg.amount })
    .then(function () {
      return Promise.all([
        widgets.renderPaymentMethods({ selector: '#toss-methods' }),
        widgets.renderAgreement({ selector: '#toss-agreement' })
      ]);
    })
    .then(function () { payBtn.disabled = false; })
    .catch(function () { overlay.remove(); });

  payBtn.onclick = function () {
    payBtn.disabled = true;
    var request = {
      orderId: cfg.orderId,
      orderName: cfg.orderName,
      successUrl: cfg.successUrl,
      failUrl: cfg.failUrl
    };
    if (cfg.customerEmail) request.customerEmail = cfg.customerEmail;
    if (cfg.customerName) request.customerName = cfg.customerName;

    widgets.requestPayment(request).catch(function () {
      payBtn.disabled = false;
      overlay.remove();
    });
  };
}
''';

final tossPaymentServiceProvider = Provider<TossPaymentService>((ref) {
  return TossPaymentService(ref.read(apiClientProvider));
});
