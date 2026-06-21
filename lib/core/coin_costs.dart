/// 행동 코인 비용 (프론트 표시 전용).
///
/// 백엔드도 동일한 값을 자체 상수로 보유하며 실제 차감의 근거로 사용한다.
/// 어뷰징 방지를 위해 비용 값은 프론트↔백엔드 간 주고받지 않고 각자 정의한다.
class CoinCosts {
  CoinCosts._();

  static const int text = 3; // 기본 선택지
  static const int customText = 10; // 자유 입력
  static const int hint = 2; // 힌트
}
