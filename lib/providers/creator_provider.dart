import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import 'user_provider.dart';

/// 크리에이터 수익 현황을 서버에서 불러오는 비동기 프로바이더
///
/// - [autoDispose]: 유저가 크리에이터 스튜디오 화면을 벗어나면 상태를 폐기(dispose)합니다.
///   이후 화면에 다시 진입할 때 자동으로 API를 재호출하여 항상 최신 정산 내역을 보여줍니다.
final revenueProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  // API Client의 GET /credit/revenue 엔드포인트 호출
  final response = await apiClient.getRevenue();
  return response;
});

/// PRO 크리에이터의 현금화 가능 캐시 잔액 (AppBar 표시용)
final cashBalanceProvider = FutureProvider<int>((ref) async {
  final user = ref.watch(userProvider);
  if (!user.isProCreator) return 0;
  try {
    final data = await apiClient.getRevenue();
    return data['cashable_cash'] as int? ?? 0;
  } catch (_) {
    return 0;
  }
});

/// 팸 시세 및 예상 로열티 (프로 크리에이터만)
final cashRateProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return apiClient.getCashRate();
});
