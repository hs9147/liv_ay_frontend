import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/services/toss_payment_service.dart';

void main() {
  group('TossPaymentService.parseRedirectUri', () {
    test('successUrl 복귀 주소에서 승인에 필요한 값을 뽑는다', () {
      final result = TossPaymentService.parseRedirectUri(Uri.parse(
        'https://app.example.com/payment/success'
        '?paymentKey=pk_123&orderId=toss_abc_1&amount=10000',
      ));

      expect(result, isNotNull);
      expect(result!.isSuccess, isTrue);
      expect(result.paymentKey, 'pk_123');
      expect(result.orderId, 'toss_abc_1');
      expect(result.amount, 10000);
    });

    test('failUrl 복귀 주소는 실패로 판정한다', () {
      final result = TossPaymentService.parseRedirectUri(Uri.parse(
        'https://app.example.com/payment/fail'
        '?code=PAY_PROCESS_CANCELED&message=%EC%B7%A8%EC%86%8C&orderId=toss_abc_1',
      ));

      expect(result, isNotNull);
      expect(result!.isSuccess, isFalse);
    });

    // 값이 하나라도 비면 승인 요청을 만들 수 없으므로 실패로 떨어져야 한다.
    test('successUrl이어도 필수 쿼리가 빠지면 성공으로 보지 않는다', () {
      final result = TossPaymentService.parseRedirectUri(
        Uri.parse('https://app.example.com/payment/success?orderId=toss_abc_1'),
      );

      expect(result, isNotNull);
      expect(result!.isSuccess, isFalse);
    });

    test('결제와 무관한 주소는 null을 돌려준다', () {
      for (final url in [
        'https://app.example.com/',
        'https://app.example.com/payment',
        'https://app.example.com/payment/unknown',
        'https://app.example.com/success',
      ]) {
        expect(
          TossPaymentService.parseRedirectUri(Uri.parse(url)),
          isNull,
          reason: url,
        );
      }
    });
  });
}
