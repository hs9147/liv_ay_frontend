import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

// 커스텀 예외 클래스 (UI에서 캐치하기 위함)
class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);
}

class ApiClient {
  // kDebugMode(flutter run)일 때는 로컬 서버로, 릴리즈 빌드는 프로덕션으로 자동 전환
  // Android 에뮬레이터: 호스트 localhost = 10.0.2.2
  // iOS 시뮬레이터 / 웹: localhost 직접 사용
  static String get baseUrl {
    if (kDebugMode) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8000/api/v1';
      return 'http://localhost:8000/api/v1';
    }
    return 'https://api.liv-ay.com/api/v1';
  }

  final Dio _dio;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  ApiClient() : _dio = Dio(BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 30),
    responseType: ResponseType.json,
  )) {
    _dio.interceptors.add(_buildInterceptor());
  }

  InterceptorsWrapper _buildInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) async {
        final user = _auth.currentUser;
        if (user != null) {
          // ✅ 수정 1: 평소에는 캐시된 토큰 사용 (비용/지연 0)
          final token = await user.getIdToken(); 
          options.headers['Authorization'] = 'Bearer $token';
        }
        options.headers['Content-Type'] = 'application/json';
        return handler.next(options);
      },
      onError: (DioException e, handler) async {
        final statusCode = e.response?.statusCode;
        
        // ✅ 수정 2: 401 발생 시 토큰 강제 갱신(true) 후 API 재요청(Retry)
        if (statusCode == 401 && _auth.currentUser != null) {
          try {
            final newToken = await _auth.currentUser!.getIdToken(true);
            final opts = e.requestOptions;
            opts.headers['Authorization'] = 'Bearer $newToken';
            
            // 동일한 요청 다시 보내기
            final cloneReq = await _dio.fetch(opts);
            return handler.resolve(cloneReq);
          } catch (refreshErr) {
            return handler.reject(e); // 갱신 실패 시 로그아웃 처리 등
          }
        }
        
        // 402(재화), 429(한도) 처리는 기존과 동일하게 ApiException으로 던짐
        final detail = e.response?.data?['detail'] ?? '서버 오류';
        return handler.reject(DioException(requestOptions: e.requestOptions, error: ApiException(statusCode ?? 500, detail)));
      },
    );
  }
  
  Future<String> _getSafeDeviceId() async {
    if (kIsWeb) return 'web_device';
    try {
      final info = DeviceInfoPlugin();
      if (defaultTargetPlatform == TargetPlatform.android) return (await info.androidInfo).id;
      if (defaultTargetPlatform == TargetPlatform.iOS) return (await info.iosInfo).identifierForVendor ?? 'unknown_device';
    } catch (_) {}
    return 'unknown_device';
  }

  Future<dynamic> _post(String path, {dynamic data}) async {
    final res = await _dio.post(path, data: data);
    return res.data;
  }

  Future<dynamic> _get(String path, {Map<String, dynamic>? query}) async {
    final res = await _dio.get(path, queryParameters: query);
    return res.data;
  }

  Future<dynamic> _delete(String path) async {
    final res = await _dio.delete(path);
    return res.data;
  }

  // ==========================================
  // 1. Auth API
  // ==========================================
  Future<Map<String, dynamic>> registerUser(String nickname) async => 
      await _post('/auth/register', data: {'nickname': nickname, 'device_id': await _getSafeDeviceId()});
  
  Future<Map<String, dynamic>> getMe() async => await _get('/auth/me');
  Future<Map<String, dynamic>> verifyPhone(String phone) async => await _post('/auth/phone-verify', data: {'phone_number': phone});
  Future<Map<String, dynamic>> getDailyCoin() async => await _post('/auth/daily-coin');
  Future<Map<String, dynamic>> watchAdCoin() async => await _post('/auth/ad-watch');
  Future<Map<String, dynamic>> convertGemToCoin(int amount) async => await _post('/auth/gem-to-coin?gem_amount=$amount');
  Future<Map<String, dynamic>> requestWithdraw() async => await _post('/auth/withdraw');
  Future<Map<String, dynamic>> cancelWithdraw() async => await _delete('/auth/withdraw');

  // ==========================================
  // 2. Content API
  // ==========================================
  Future<Map<String, dynamic>> getContentList({int page=1, int size=20, bool featured=false, bool trending=false, bool adult=false}) async {
    return await _get('/content/list', query: {'page': page, 'size': size, 'featured': featured, 'trending': trending, 'adult': adult});
  }
  Future<Map<String, dynamic>> getContentDetail(String id) async => await _get('/content/$id');
  Future<Map<String, dynamic>> createContent(Map<String, dynamic> data) async => await _post('/content', data: data);
  Future<Map<String, dynamic>> evaluateContent(String id) async => await _post('/content/$id/evaluate');
  Future<Map<String, dynamic>> submitRating(String id, int score) async => await _post('/content/rate', data: {'content_id': id, 'score': score});

  // ==========================================
  // 3. Game API (핵심)
  // ==========================================
  Future<Map<String, dynamic>> startGame(String contentId, int slot, {bool forceNew=false}) async {
    return await _post('/game/start', data: {'content_id': contentId, 'slot': slot, 'force_new': forceNew});
  }
  // ⭐️ 코인 선차감 및 AI 호출을 서버에 전적으로 위임
  Future<Map<String, dynamic>> nextTurn(String sessionId, String contentId, {int? choiceId, String? customText}) async {
    return await _post('/game/next', data: {
      'session_id': sessionId,
      'content_id': contentId,
      if (choiceId != null) 'choice_id': choiceId,
      if (customText != null) 'custom_text': customText,
    });
  }
  Future<Map<String, dynamic>> getGameSessions() async => await _get('/game/sessions');
  Future<Map<String, dynamic>> deleteGameSession(String contentId) async => await _delete('/game/sessions/$contentId');
  Future<Map<String, dynamic>> chatWithCharacter(String charId, String contentId, String message) async {
    return await _post('/game/chat/$charId', data: {'content_id': contentId, 'message': message});
  }

  // ==========================================
  // 4. Image API
  // ==========================================
  Future<Map<String, dynamic>> getImageStyles() async => await _get('/image/styles');
  Future<Map<String, dynamic>> generateImage(Map<String, dynamic> request) async => await _post('/image/generate', data: request);

  // ==========================================
  // 5. Credit API
  // ==========================================
  Future<Map<String, dynamic>> getProducts() async => await _get('/credit/products');
  Future<Map<String, dynamic>> verifyPurchase(String productId, String store, String receipt) async {
    return await _post('/credit/purchase', data: {'product_id': productId, 'store': store, 'store_receipt': receipt});
  }
  Future<Map<String, dynamic>> getTransactions(int page) async => await _get('/credit/transactions?page=$page&size=20&currency=coin');
  Future<Map<String, dynamic>> getRevenue() async => await _get('/credit/revenue');
  Future<Map<String, dynamic>> requestCashout(Map<String, dynamic> data) async => await _post('/credit/cashout', data: data);

  // 범용 GET / POST 메서드
  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) => _dio.get(path, queryParameters: queryParameters);
  Future<Response> post(String path, {dynamic data}) => _dio.post(path, data: data);
}

final apiClient = ApiClient(); // 전역 싱글톤 인스턴스