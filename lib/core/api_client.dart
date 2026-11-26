import 'dart:convert';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../l10n/app_localizations.dart';

// 커스텀 예외 클래스 (UI에서 캐치하기 위함)
// code/params가 있으면 백엔드가 구조화된 에러(코드화된 detail)를 보낸 것으로,
// localizedMessage()로 로컬라이즈해 표시한다. code가 없으면(마이그레이션 전
// 백엔드 응답) message를 그대로 표시하는 기존 동작을 유지한다.
class ApiException implements Exception {
  final int statusCode;
  final String message;
  final String? code;
  final Map<String, dynamic> params;
  ApiException(
    this.statusCode,
    this.message, {
    this.code,
    this.params = const {},
  });
}

extension ApiExceptionL10n on ApiException {
  /// 코드가 있고 매핑이 존재하면 로컬라이즈된 문자열을, 아니면 원문 message를 반환.
  String localizedMessage(BuildContext context) {
    final c = code;
    if (c == null) return message;
    return AppLocalizations.of(context).errorMessageOrNull(c, params) ??
        message;
  }
}

// AI 호출 등 처리 시간이 길어 백그라운드 전환 중 타임아웃/네트워크 오류가 나기 쉬운
// 엔드포인트 목록. 서버가 Idempotency-Key로 응답을 캐싱하므로, 네트워크 오류 시
// 같은 키로 즉시 1회 재시도해도 AI 재호출이나 과금 중복이 발생하지 않는다.
/// 요청 경로에서 `/api/v1` 앞부분을 떼어 낸다.
///
/// media 호출은 **절대 URL**이다(`https://…/api/v1/content/generate/cover`) —
/// Dio가 baseUrl 대신 그것을 쓰게 하려면 그래야 한다. 그러면 아래 경로 대조가
/// 전부 빗나가고 **Idempotency-Key가 조용히 안 붙는다.** 그 순간 재시도 한 번에
/// 보석이 두 번 빠지고, 요청은 둘 다 200이라 아무 데서도 실패가 안 난다.
String _relativePath(String path) {
  const marker = '/api/v1';
  final i = path.indexOf(marker);
  return i >= 0 ? path.substring(i + marker.length) : path;
}

bool _isIdempotentPath(String rawPath) {
  final path = _relativePath(rawPath);
  const exact = {
    '/play/turn',
    '/content/generate/cover',
    '/canon/media/redraw',
    '/audio/bgm/generate',
  };
  return exact.contains(path);
}

// 멱등성 키에 uid를 접두해 유저 단위로 네임스페이스한다.
// 서버는 이 키를 Firestore 문서 ID로 그대로 쓰는데(main.py 미들웨어), uid가 없으면
// 두 유저가 우연히 같은 키를 보낼 때 교차 유저 캐시 히트가 이론적으로 가능하다.
// 서버 미들웨어는 라우트 의존성 전에 실행돼 검증된 uid가 없으므로(토큰 재검증은 비용),
// 클라이언트에서 접두하는 게 저비용 해법이다(디버깅 시 키 추적성도 확보).
String _generateIdempotencyKey(String? uid) {
  final rand = Random.secure();
  final random = List.generate(
    32,
    (_) => rand.nextInt(16).toRadixString(16),
  ).join();
  return '${uid ?? 'anon'}:$random';
}

// 응답 검증: 게임 API 응답이 필수 필드를 포함하는지 확인
bool _validateGameResponse(Map<String, dynamic>? response, String apiName) {
  if (response == null) {
    debugPrint('❌ [$apiName] Response is null');
    return false;
  }

  // 공통 검증: 에러 응답이 아닌지 확인
  if (response.containsKey('error') || response.containsKey('blocked')) {
    // 정상적인 에러 응답 (차단, 경고 등)
    return true;
  }

  // API별 필수 필드 검증
  switch (apiName) {
    case 'startGame':
    case 'startGameStream':
    case 'startMultiGame':
    case 'startMultiGameStream':
      // 게임 시작: session_id 또는 status 필수
      if (!response.containsKey('session_id') &&
          !response.containsKey('status')) {
        debugPrint('❌ [$apiName] Missing session_id or status');
        return false;
      }
      break;

    case 'nextScene':
    case 'nextSceneStream':
    case 'submitMultiAction':
    case 'submitMultiActionStream':
      // 다음 장면: waiting 또는 queued 또는 display_scene 있어야 함
      if (!response.containsKey('waiting') &&
          !response.containsKey('queued') &&
          !response.containsKey('display_scene') &&
          !response.containsKey('scene')) {
        debugPrint(
          '❌ [$apiName] Missing required fields (waiting/queued/scene)',
        );
        return false;
      }
      break;

    case 'generateImage':
    case 'generateVideo':
      // 미디어 생성: image_url 또는 video_url 필수
      if (!response.containsKey('image_url') &&
          !response.containsKey('video_url') &&
          !response.containsKey('generation_id')) {
        debugPrint('❌ [$apiName] Missing media url or generation_id');
        return false;
      }
      break;

    default:
      // 기타 API는 응답이 있으면 통과
      break;
  }

  return true;
}

class ApiClient {
  // 백엔드 주소는 --dart-define=API_BASE_URL=https://... 로 주입한다(모든 환경 최우선).
  // 미지정 시 디버그 폴백: Android 에뮬레이터는 호스트 루프백(10.0.2.2), 그 외(웹/데스크톱/
  // 실기기)는 localhost. 실기기에서 개발 머신의 LAN 백엔드로 붙으려면 API_BASE_URL을 주입한다.
  static const _envBase = String.fromEnvironment('API_BASE_URL');
  static String get baseUrl {
    if (_envBase.isNotEmpty) return _envBase;
    if (kDebugMode) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        return 'http://10.0.2.2:8000/api/v1';
      }
      return 'http://localhost:8000/api/v1';
    }
    // 릴리스 기본값. 운영에서는 API_BASE_URL로 정식 도메인을 주입하는 것을 권장한다
    // (raw-IP는 TLS 인증서 검증이 취약).
    return 'https://182.211.50.119:8000/api/v1';
  }

  /// ③ media-api 주소. **이 값이 있어야 미디어가 돈다.**
  ///
  /// 미디어 표면(생성·보관함·BGM·표식)은 app-api에서 내려갔다 — 그래야 app-api
  /// 이미지가 replicate·Pillow·ffmpeg를 지지 않고, 콜드 스타트가 짧아진다.
  /// 그래서 이건 더 이상 "넣으면 좋은 값"이 아니라 **빌드에 반드시 들어가야 하는
  /// 값**이다: 비면 baseUrl로 떨어지고 app-api는 404로 답한다.
  ///
  /// 비워 두는 경우는 하나뿐이다 — 로컬에서 한 프로세스로 다 띄울 때
  /// (`app.main:app`은 여전히 합본이 아니므로, 로컬도 media-api를 따로 띄우거나
  /// 이 값을 그쪽으로 준다).
  static const _envMediaBase = String.fromEnvironment('MEDIA_API_BASE_URL');
  static String get mediaBaseUrl =>
      _envMediaBase.isNotEmpty ? _envMediaBase : baseUrl;

  final Dio _dio;
  final FirebaseAuth _auth;

  /// 어드민 설정 '자체 모델 사용'. 켜져 있으면 요청마다 X-Livay-Self-Model: 1을 싣는다.
  /// 서버는 어드민 요청에서만 이 헤더를 따른다(selfModelProvider가 값을 맞춘다).
  static bool useSelfModel = false;

  /// 어드민이 고른 화풍별 자체 이미지 체크포인트(style → 이름). 자체 모델이 켜져 있을 때만
  /// X-Livay-Self-Image-Model: anime=이름;realistic=이름 으로 싣는다. 성인 모델은 서버가
  /// NSFW 필터를 해제한 어드민에게만 받아 준다.
  static Map<String, String> selfImageModels = {};

  static String? get _selfImageHeader => useSelfModel && selfImageModels.isNotEmpty
      ? selfImageModels.entries.map((e) => '${e.key}=${e.value}').join(';')
      : null;

  // dio/auth는 테스트에서 모킹 주입용. 앱 코드는 인자 없이 생성한다.
  ApiClient({Dio? dio, FirebaseAuth? auth})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 60),
              // 비동기 패턴: API는 즉시 응답, 장면 생성은 백그라운드 + SSE
              receiveTimeout: const Duration(seconds: 60),
              responseType: ResponseType.json,
            ),
          ),
      _auth = auth ?? FirebaseAuth.instance {
    _dio.interceptors.add(_buildInterceptor());
  }

  InterceptorsWrapper _buildInterceptor() {
    return InterceptorsWrapper(
      onRequest: (options, handler) async {
        final user = _auth.currentUser;
        if (user != null) {
          final token = await user.getIdToken();
          options.headers['Authorization'] = 'Bearer $token';
        }
        if (useSelfModel) options.headers['X-Livay-Self-Model'] = '1';
        final imageModels = _selfImageHeader;
        if (imageModels != null) options.headers['X-Livay-Self-Image-Model'] = imageModels;
        // ZIP/GLB 같은 바이너리 계약은 호출자가 지정한 MIME을 유지한다.
        options.headers.putIfAbsent(
          Headers.contentTypeHeader,
          () => 'application/json',
        );
        if (options.method == 'POST' && _isIdempotentPath(options.path)) {
          final key =
              options.extra['idempotencyKey'] as String? ??
              _generateIdempotencyKey(user?.uid);
          options.extra['idempotencyKey'] = key;
          options.headers['Idempotency-Key'] = key;
        }
        return handler.next(options);
      },
      onResponse: (response, handler) async {
        // 응답 검증: Idempotent 경로인 경우 필수 필드 확인
        final requestOptions = response.requestOptions;
        if (requestOptions.method == 'POST' &&
            _isIdempotentPath(requestOptions.path) &&
            response.statusCode == 200) {
          // API 이름 추출 (디버깅용)
          final apiName = requestOptions.path.split('/').last;
          final responseData = response.data is Map<String, dynamic>
              ? response.data as Map<String, dynamic>
              : null;

          // 응답 검증 실패 시 재시도 (1회만)
          final alreadyValidated = requestOptions.extra['validated'] == true;
          if (!_validateGameResponse(responseData, apiName) &&
              !alreadyValidated) {
            debugPrint(
              '⚠️ [$apiName] Response validation failed, retrying with same Idempotency-Key...',
            );
            requestOptions.extra['validated'] = true;

            try {
              // 동일한 Idempotency-Key로 재요청 (백엔드 캐시에서 가져옴)
              await Future.delayed(const Duration(milliseconds: 500));
              final retryResponse = await _dio.fetch(requestOptions);

              // 재시도 응답 검증
              final retryData = retryResponse.data is Map<String, dynamic>
                  ? retryResponse.data as Map<String, dynamic>
                  : null;

              if (_validateGameResponse(retryData, apiName)) {
                debugPrint('✅ [$apiName] Retry successful, response validated');
                return handler.resolve(retryResponse);
              } else {
                debugPrint(
                  '❌ [$apiName] Retry validation failed, using original response',
                );
              }
            } catch (e) {
              debugPrint('❌ [$apiName] Retry failed: $e');
            }
          }
        }

        return handler.next(response);
      },
      onError: (DioException e, handler) async {
        final statusCode = e.response?.statusCode;
        final requestOptions = e.requestOptions;

        if (e.response == null) {
          final alreadyIdempotentRetried =
              requestOptions.extra['idempotencyRetried'] == true;
          if (!alreadyIdempotentRetried &&
              requestOptions.method == 'POST' &&
              _isIdempotentPath(requestOptions.path)) {
            requestOptions.extra['idempotencyRetried'] = true;
            try {
              final response = await _dio.fetch(requestOptions);
              return handler.resolve(response);
            } catch (_) {
              // 재시도도 실패하면 아래의 기존 네트워크 오류 처리로 진행
            }
          }
          final isTimeout =
              e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.receiveTimeout;
          final code = isTimeout ? 'CONNECTION_TIMEOUT' : 'NETWORK_UNAVAILABLE';
          final message = isTimeout ? '연결 시간이 초과되었습니다.' : '서버와 연결할 수 없습니다.';
          return handler.reject(
            DioException(
              requestOptions: requestOptions,
              error: ApiException(0, message, code: code),
            ),
          );
        }

        final alreadyRetried = requestOptions.extra['retried'] == true;
        if (statusCode == 401 && _auth.currentUser != null && !alreadyRetried) {
          try {
            requestOptions.extra['retried'] = true;
            final newToken = await _auth.currentUser!.getIdToken(true);
            final newHeaders = Map<String, dynamic>.from(
              requestOptions.headers,
            );
            newHeaders['Authorization'] = 'Bearer $newToken';
            requestOptions.headers = newHeaders;
            final response = await _dio.fetch(requestOptions);
            return handler.resolve(response);
          } catch (_) {
            return handler.reject(e);
          }
        }

        var data = e.response?.data;
        // 바이너리 GET의 오류 응답도 서버의 구조화된 JSON 오류를 보존한다.
        if (data is List<int>) {
          try {
            data = jsonDecode(utf8.decode(data));
          } catch (_) {}
        }
        final rawDetail = data is Map ? data['detail'] : null;

        // 구조화된 에러: {"code": "ITEM_NOT_FOUND", "params": {...}} — errorMessages.resolve()가 로컬라이즈한다.
        if (rawDetail is Map && rawDetail['code'] is String) {
          final code = rawDetail['code'] as String;
          final params = rawDetail['params'] is Map
              ? Map<String, dynamic>.from(rawDetail['params'] as Map)
              : <String, dynamic>{};
          return handler.reject(
            DioException(
              requestOptions: requestOptions,
              response: e.response,
              error: ApiException(
                statusCode ?? 500,
                code,
                code: code,
                params: params,
              ),
            ),
          );
        }

        final String detail = rawDetail is List
            ? rawDetail
                  .map((err) {
                    if (err is! Map) return err.toString();
                    final loc = (err['loc'] as List?)?.lastOrNull ?? '';
                    final msg = err['msg'] ?? '';
                    return loc.isNotEmpty ? '$loc: $msg' : msg;
                  })
                  .join('\n')
            : (rawDetail?.toString() ?? '서버 오류');

        return handler.reject(
          DioException(
            requestOptions: requestOptions,
            response: e.response,
            error: ApiException(
              statusCode ?? 500,
              detail,
              code: rawDetail == null ? 'GENERIC_SERVER_ERROR' : null,
            ),
          ),
        );
      },
    );
  }

  Future<String> _getSafeDeviceId() async {
    if (kIsWeb) return 'web_device';
    try {
      final info = DeviceInfoPlugin();
      if (defaultTargetPlatform == TargetPlatform.android) {
        return (await info.androidInfo).id;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return (await info.iosInfo).identifierForVendor ?? 'unknown_device';
      }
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

  // ── media-api 호출 ──────────────────────────────────────────
  //
  // 미디어 생성·보관함·BGM은 **app-api에 없다.** 절대 URL로 보내야 Dio가 baseUrl
  // 대신 이쪽을 쓴다. MEDIA_API_BASE_URL이 비어 있으면 mediaBaseUrl이 baseUrl로
  // 떨어지는데, 그건 로컬에서 한 프로세스로 띄울 때의 이야기다.

  Future<dynamic> _mediaPost(
    String path, {
    dynamic data,
    Duration? receiveTimeout,
  }) async {
    final res = await _dio.post(
      '$mediaBaseUrl$path',
      data: data,
      options: receiveTimeout == null
          ? null
          : Options(receiveTimeout: receiveTimeout),
    );
    return res.data;
  }

  Future<dynamic> _mediaGet(String path, {Map<String, dynamic>? query}) async {
    final res = await _dio.get('$mediaBaseUrl$path', queryParameters: query);
    return res.data;
  }

  Future<dynamic> _mediaDelete(String path) async {
    final res = await _dio.delete('$mediaBaseUrl$path');
    return res.data;
  }

  // ==========================================
  // 1. Auth API
  // ==========================================
  Future<Map<String, dynamic>> registerUser(
    String nickname, {
    String? deviceLocale,
    String? birthDate,
  }) async => await _post(
    '/auth/register',
    data: {
      'nickname': nickname,
      'device_id': await _getSafeDeviceId(),
      if (deviceLocale != null) 'device_locale': deviceLocale,
      if (birthDate != null) 'birth_date': birthDate,
    },
  );

  Future<Map<String, dynamic>> getMe() async => await _get('/auth/me');
  Future<Map<String, dynamic>> verifyPhone() async =>
      await _post('/auth/phone-verify');
  Future<Map<String, dynamic>> sendEmailCode(String email) async =>
      await _post('/auth/email-verify/send', data: {'email': email});
  Future<Map<String, dynamic>> verifyEmailCode(
    String email,
    String code,
  ) async => await _post(
    '/auth/email-verify/confirm',
    data: {'email': email, 'code': code},
  );
  Future<Map<String, dynamic>> getDailyCoin() async =>
      await _post('/auth/daily-coin');
  Future<Map<String, dynamic>> getMissions() async =>
      await _get('/auth/missions');
  Future<Map<String, dynamic>> claimPlayMission() async =>
      await _post('/auth/play-mission');
  Future<Map<String, dynamic>> claimTutorialMission(String missionId) async =>
      await _post('/auth/missions/$missionId/claim');
  Future<Map<String, dynamic>> watchAdCoin() async =>
      await _post('/auth/ad-watch');
  Future<Map<String, dynamic>> convertGemToCoin(int amount) async =>
      await _post('/auth/gem-to-coin?gem_amount=$amount');

  Future<Map<String, dynamic>> updateNickname(String nickname) async {
    final res = await _dio.patch(
      '/auth/nickname',
      data: {'nickname': nickname},
    );
    return res.data as Map<String, dynamic>;
  }

  /// 성인 인증 확정. 서버가 verification_id로 세션 소유자를 대조하고, 생년월일은
  /// 본인확인 제공사에 직접 되물어 나이를 판정한다 — 클라이언트가 보내는 값은
  /// 어느 것도 인증 성공의 근거가 되지 않는다.
  Future<Map<String, dynamic>> adultVerify({
    required String verificationId,
    required String method,
  }) async {
    final res = await _dio.post(
      '/auth/adult-verify',
      data: {'verification_id': verificationId, 'method': method},
    );
    return res.data as Map<String, dynamic>;
  }

  /// 성인 인증 시작: PASS(휴대폰 본인인증) 또는 신용카드 인증 흐름의
  /// 외부 인증 URL을 발급받는다. 응답: { "verification_url": "https://..." }
  Future<Map<String, dynamic>> startAdultVerify(String method) async {
    final res = await _dio.post(
      '/auth/adult-verify/start',
      data: {'method': method},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<void> setNsfwFilter(bool enabled) async =>
      await _post('/auth/nsfw-filter', data: {'enabled': enabled});

  Future<void> patchLanguage({String? uiLanguage, String? gameLanguage}) async {
    final body = <String, dynamic>{};
    if (uiLanguage != null) body['ui_language'] = uiLanguage;
    if (gameLanguage != null) body['game_language'] = gameLanguage;
    if (body.isEmpty) return;
    await _dio.patch('/auth/language', data: body);
  }

  Future<Map<String, dynamic>> requestWithdraw() async =>
      await _post('/auth/withdraw');
  Future<void> cancelWithdraw() async => await _delete('/auth/withdraw');
  Future<void> registerFcmToken(String token) async =>
      await _post('/auth/fcm-token', data: {'token': token});
  Future<void> patchNotifications(bool enabled) async =>
      await _dio.patch('/auth/notifications', data: {'enabled': enabled});
  Future<void> patchPreferences({String? category, String? playMode}) async =>
      await _dio.patch(
        '/auth/preferences',
        data: {
          if (category != null) 'preferred_category': category,
          if (playMode != null) 'preferred_play_mode': playMode,
        },
      );
  Future<Map<String, dynamic>> getCreatorStatus() async =>
      await _get('/auth/creator-status');
  Future<Map<String, dynamic>> claimMonthlyGem() async =>
      await _post('/auth/claim-monthly-gem');
  Future<Map<String, dynamic>> getUsage() async => await _get('/auth/usage');

  /// 자체 모델(Ollama) 상태. 어드민이 아니면 403(ApiException).
  Future<Map<String, dynamic>> getSelfModelStatus() async =>
      await _get('/admin/self-model');

  Future<List<String>> getTrendingSearches({int size = 100}) async {
    final res = await _get('/content/search/trending', query: {'size': size});
    return (res['queries'] as List?)?.cast<String>() ?? [];
  }

  Future<List<Map<String, dynamic>>> getTrendingAuthors({
    int size = 100,
  }) async {
    final res = await _get('/content/authors/trending', query: {'size': size});
    return (res['authors'] as List?)?.cast<Map<String, dynamic>>() ?? [];
  }

  // ==========================================
  // 2. Content API
  // ==========================================
  Future<Map<String, dynamic>> getContentList({
    int page = 1,
    int size = 20,
    bool featured = false,
    bool trending = false,
    bool adult = false,
    String? q,
    String? category,
    String? playMode,
  }) async {
    return await _get(
      '/content/list',
      query: {
        'page': page,
        'size': size,
        'featured': featured,
        'trending': trending,
        'adult': adult,
        if (q != null && q.isNotEmpty) 'q': q,
        if (category != null && category != 'all') 'category': category,
        if (playMode != null && playMode != 'all') 'play_mode': playMode,
      },
    );
  }

  Future<Map<String, dynamic>> getContentDetail(String id) async =>
      await _get('/content/$id');

  Stream<Map<String, dynamic>> generateEpisodeStream(
    Map<String, dynamic> data,
  ) => _postEventStream('/content/generate-episode-stream', data);

  /// 가장 최근 에피소드를 현재 작성 내용 + 요청사항을 반영해 다시 생성.
  Stream<Map<String, dynamic>> regenerateEpisodeStream(
    Map<String, dynamic> data,
  ) => _postEventStream('/content/regenerate-episode-stream', data);

  Stream<Map<String, dynamic>> _postEventStream(
    String path,
    Map<String, dynamic> data,
  ) async* {
    final user = _auth.currentUser;
    final token = user != null ? await user.getIdToken() : null;

    final url = Uri.parse('$baseUrl$path');
    final request = http.Request('POST', url);
    request.headers['Content-Type'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (useSelfModel) request.headers['X-Livay-Self-Model'] = '1';
    final imageModels = _selfImageHeader;
    if (imageModels != null) request.headers['X-Livay-Self-Image-Model'] = imageModels;
    request.body = jsonEncode(data);

    final client = http.Client();
    try {
      final streamedResponse = await client.send(request);
      if (streamedResponse.statusCode != 200) {
        final body = await streamedResponse.stream.bytesToString();
        final (detail, code) = _parseSseErrorDetail(
          body,
          streamedResponse.statusCode,
        );
        throw ApiException(streamedResponse.statusCode, detail, code: code);
      }

      final buffer = StringBuffer();
      await for (final chunk in streamedResponse.stream.transform(
        utf8.decoder,
      )) {
        buffer.write(chunk);
        var text = buffer.toString();

        while (text.contains('\n\n')) {
          final idx = text.indexOf('\n\n');
          final block = text.substring(0, idx);
          text = text.substring(idx + 2);
          for (final line in block.split('\n')) {
            if (line.startsWith('data: ')) {
              final jsonStr = line.substring(6).trim();
              if (jsonStr.isNotEmpty) {
                try {
                  yield jsonDecode(jsonStr) as Map<String, dynamic>;
                } catch (_) {}
              }
            }
          }
        }
        buffer.clear();
        buffer.write(text);
      }

      final remaining = buffer.toString().trim();
      if (remaining.isNotEmpty) {
        for (final line in remaining.split('\n')) {
          if (line.startsWith('data: ')) {
            final jsonStr = line.substring(6).trim();
            if (jsonStr.isNotEmpty) {
              try {
                yield jsonDecode(jsonStr) as Map<String, dynamic>;
              } catch (_) {}
            }
          }
        }
      }
    } finally {
      client.close();
    }
  }

  (String, String?) _parseSseErrorDetail(String body, int statusCode) {
    try {
      final data = jsonDecode(body);
      if (data is Map && data['detail'] != null) {
        return (data['detail'].toString(), null);
      }
    } catch (_) {}
    if (statusCode == 400) return ('젬이 부족합니다.', 'INSUFFICIENT_GEM');
    if (statusCode == 429) {
      return ('오늘 추출 횟수를 초과했습니다.', 'DAILY_EXTRACT_LIMIT_EXCEEDED');
    }
    if (statusCode == 403) return ('권한이 없습니다.', 'EXTRACT_PERMISSION_DENIED');
    return ('추출에 실패했습니다.', 'EXTRACT_FAILED');
  }

  Future<Map<String, dynamic>> evaluateContent(String id) async =>
      await _post('/content/$id/evaluate');

  Future<Map<String, dynamic>> publishContent(String id) async =>
      await _post('/content/$id/publish');
  Future<Map<String, dynamic>> registerContent(String id) async =>
      await _post('/content/$id/register');

  Future<Map<String, dynamic>> unpublishContent(String contentId) async {
    final resp = await _dio.post('/content/$contentId/unpublish');
    return resp.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> submitRating(String id, int score) async =>
      await _post('/content/rate', data: {'content_id': id, 'score': score});
  Future<Map<String, dynamic>> reportContent(
    String id,
    String reason,
    String description,
  ) async => await _post(
    '/content/$id/report',
    data: {'reason': reason, 'description': description},
  );

  // ── 콘텐츠/사용자 차단 ─────────────────────────────────
  Future<Map<String, dynamic>> blockContent(String id) async =>
      await _post('/content/$id/block');
  Future<Map<String, dynamic>> unblockContent(String id) async {
    final res = await _delete('/content/$id/block');
    return res as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> blockUser(String uid) async =>
      await _post('/auth/block-user/$uid');
  Future<Map<String, dynamic>> unblockUser(String uid) async {
    final res = await _delete('/auth/block-user/$uid');
    return res as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> getMyContents() async {
    final res = await _get('/content/me/list');
    return res as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> deleteContent(String id) async {
    final res = await _delete('/content/$id');
    return res as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> updateContent(
    String contentId,
    Map<String, dynamic> data,
  ) async {
    final res = await _dio.patch('/content/$contentId', data: data);
    return res.data as Map<String, dynamic>;
  }

  // ==========================================
  // 3. Game API (핵심)
  // ==========================================

  // ==========================================
  // 4. Image API
  // ==========================================
  Future<Map<String, dynamic>> getImageStyles() async =>
      await _mediaGet('/image/styles');

  // ==========================================
  // 4.5 BGM API
  // ==========================================
  Future<Map<String, dynamic>> getThemeBgmPrompt(String contentId) async =>
      await _mediaPost(
        '/audio/bgm/prompt/theme',
        data: {'content_id': contentId},
      );

  Future<Map<String, dynamic>> generateBgm({
    required String contentId,
    required String bgmType,
    required String prompt,
    String? characterId,
    String? emotion,
    String? title,
  }) async => await _mediaPost(
    '/audio/bgm/generate',
    data: {
      'content_id': contentId,
      'bgm_type': bgmType,
      'prompt': prompt,
      if (characterId != null) 'character_id': characterId,
      if (emotion != null) 'emotion': emotion,
      if (title != null) 'title': title,
    },
  );

  // ==========================================
  // 5. Credit API
  // ==========================================
  Future<Map<String, dynamic>> getProducts() async =>
      await _get('/credit/products');
  Future<Map<String, dynamic>> verifyPurchase(
    String productId,
    String store,
    String receipt,
  ) async {
    return await _post(
      '/credit/purchase',
      data: {'product_id': productId, 'store': store, 'store_receipt': receipt},
    );
  }

  // Toss Payments (웹 결제)
  Future<Map<String, dynamic>> tossPreparePayment(String productId) async {
    return await _post('/credit/toss-prepare', data: {'product_id': productId});
  }

  Future<Map<String, dynamic>> tossConfirmPayment(
    String orderId,
    String paymentKey,
    int amount,
  ) async {
    return await _post(
      '/credit/toss-confirm',
      data: {'order_id': orderId, 'payment_key': paymentKey, 'amount': amount},
    );
  }

  // 환불
  Future<Map<String, dynamic>> refundGem(
    String orderId, {
    String? reason,
  }) async {
    return await _post(
      '/credit/refund-gem',
      data: {'order_id': orderId, if (reason != null) 'reason': reason},
    );
  }

  Future<Map<String, dynamic>> cancelSubscription({
    String? subscriptionId,
  }) async {
    return await _post(
      '/credit/subscription/cancel',
      data: {if (subscriptionId != null) 'subscription_id': subscriptionId},
    );
  }

  Future<Map<String, dynamic>> getTransactions(int page) async =>
      await _get('/credit/transactions', query: {'page': page, 'size': 20});
  Future<Map<String, dynamic>> getRevenue() async =>
      await _get('/credit/revenue');
  Future<Map<String, dynamic>> getCashRate() async =>
      await _get('/credit/cash-rate');
  Future<Map<String, dynamic>> cashPurchase(String type, int quantity) async =>
      await _post(
        '/credit/cash-purchase',
        data: {'purchase_type': type, 'quantity': quantity},
      );

  // ==========================================
  // 6. Media API
  // ==========================================
  Future<Map<String, dynamic>> getMediaLibrary({String? type}) async {
    final res = await _mediaGet(
      '/media/library',
      query: {if (type != null && type.isNotEmpty) 'type': type},
    );
    return res as Map<String, dynamic>? ?? {};
  }

  /// 나가는 영상의 표식본 URL을 받아 온다.
  ///
  /// 서버가 요청 안에서 굽고 URL을 준다(5초 영상에 약 1.7초). 한 번 구운 것은
  /// 캐시에서 바로 온다.
  Future<Map<String, dynamic>> requestStampedMedia(String mediaId) async {
    // 인코딩이 도는 곳으로 부른다 — 절대 URL이면 Dio가 baseUrl 대신 이것을 쓴다.
    // 굽기는 서버가 요청 안에서 끝낸다.
    final res = await _mediaPost('/media/$mediaId/stamped');
    return res as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> deleteMedia(String id) async {
    final res = await _mediaDelete('/media/$id');
    return res as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> applyMedia(
    String mediaId, {
    String? contentId,
    String? target,
    String? characterId,
  }) async {
    final res = await _mediaPost(
      '/media/$mediaId/apply',
      data: {
        if (contentId != null) 'content_id': contentId,
        if (target != null) 'target': target,
        if (characterId != null) 'character_id': characterId,
      },
    );
    return res as Map<String, dynamic>? ?? {};
  }

  /// 커버/캐릭터 이미지를 '없음'으로 초기화.
  Future<Map<String, dynamic>> clearContentImage(
    String contentId,
    String target, {
    String? characterId,
  }) async {
    final res = await _mediaPost(
      '/media/clear',
      data: {
        'content_id': contentId,
        'target': target,
        if (characterId != null) 'character_id': characterId,
      },
    );
    return res as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> generateCoverImage(
    String contentId, {
    List<String> characterIds = const [],
    String style = 'anime',
  }) async {
    final res = await _dio.post(
      '$mediaBaseUrl/content/generate/cover',
      data: {
        'content_id': contentId,
        'character_ids': characterIds,
        'target': 'cover',
        'style': style,
      },
    );
    return res.data as Map<String, dynamic>;
  }

  // ==========================================
  // 6-b. Search / Ranking API
  // ==========================================
  // ==========================================
  // 7. Audio API
  // ==========================================
  Future<List<Map<String, dynamic>>> getAudioCatalog({String? category}) async {
    final res = await _mediaGet(
      '/audio/catalog',
      query: {if (category != null) 'category': category},
    );
    final raw = (res as Map?)?['items'] as List? ?? res as List? ?? [];
    return raw
        .cast<Map<String, dynamic>>()
        .where((i) => i['item_id'] != null)
        .toList();
  }

  Future<Map<String, dynamic>> getShopItemById(String itemId) async =>
      await _get('/shop/items/$itemId');

  // ==========================================
  // 8. Shop API
  // ==========================================
  Future<List<Map<String, dynamic>>> getShopItems({String? category}) async {
    final res = await _get(
      '/shop/items',
      query: {if (category != null) 'category': category},
    );
    final items = (res as Map?)?['items'] as List? ?? res as List? ?? [];
    return items.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> purchaseShopItem(String itemId) async =>
      await _post('/shop/purchase', data: {'item_id': itemId});

  Future<Response> get(String path, {Map<String, dynamic>? queryParameters}) =>
      _dio.get(path, queryParameters: queryParameters);
  Future<Response> post(String path, {dynamic data}) =>
      _dio.post(path, data: data);

  // ==========================================
  // 9. Multi-play API
  // ==========================================

  // ── Room ──────────────────────────────────────────

  // ── Party ──────────────────────────────────────────

  // ── Vote ──────────────────────────────────────────

  // ── Game Action ──────────────────────────────────

  // ── Chat ──────────────────────────────────────────

  // ── Party Media ─────────────────────────────────────────

  // ── 사용자 신고 ─────────────────────────────────────────

  // ── 고객센터 문의/신고 ───────────────────────────────────
  Future<Map<String, dynamic>> createSupportInquiry(
    String type,
    String category,
    String content,
  ) async => await _post(
    '/support/inquiry',
    data: {'type': type, 'category': category, 'content': content},
  );

  // ── 공지사항 조회 ───────────────────────────────────────
  Future<Map<String, dynamic>> getNotices({
    int limit = 20,
    int offset = 0,
    String? lang,
  }) async {
    final res = await _get(
      '/support/notices',
      query: {'limit': limit, 'offset': offset, if (lang != null) 'lang': lang},
    );
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> getLatestNotice({String? lang}) async {
    final res = await _get(
      '/support/notices/latest',
      query: {if (lang != null) 'lang': lang},
    );
    return Map<String, dynamic>.from(res as Map);
  }

  Future<Map<String, dynamic>> getAndroidVersionConfig() async {
    final res = await _get('/support/android-version');
    return Map<String, dynamic>.from(res as Map);
  }

  // ── SSE 스트림 URL (클라이언트에서 직접 사용) ───────────

  // ── 원작 도서관(canon) ───────────────────────────────────
  /// 원문을 올려 새 콘텐츠를 만든다. 도서관은 서버가 백그라운드로 짓는다(status: building).
  Future<Map<String, dynamic>> createCanonContent({
    required String title,
    required String text,
    String synopsis = '',
    bool isAdult = false,
  }) async => await _post(
    '/canon/contents',
    data: {
      'title': title,
      'synopsis': synopsis,
      'is_adult': isAdult,
      'text': text,
    },
  );

  Future<Map<String, dynamic>> rebuildCanon(String contentId) async =>
      await _post('/canon/contents/$contentId/build');

  Future<Map<String, dynamic>> getCanonStatus(String contentId) async =>
      await _get('/canon/contents/$contentId');

  Future<Map<String, dynamic>> getCanonCharacters(
    String contentId, {
    String q = '',
    int offset = 0,
    int limit = 50,
  }) async => await _get(
    '/canon/contents/$contentId/characters',
    query: {'q': q, 'offset': offset, 'limit': limit},
  );

  Future<void> updateCanonCard(
    String contentId,
    String characterId, {
    String? description,
    String? faction,
  }) async {
    await _dio.patch(
      '/canon/contents/$contentId/characters/$characterId',
      data: {
        if (description != null) 'description': description,
        if (faction != null) 'faction': faction,
      },
    );
  }

  Future<void> updateCanonSettings(
    String contentId, {
    String? title,
    String? synopsis,
    bool? isAdult,
    int? startChapter,
  }) async {
    await _dio.patch(
      '/canon/contents/$contentId/settings',
      data: {
        if (title != null) 'title': title,
        if (synopsis != null) 'synopsis': synopsis,
        if (isAdult != null) 'is_adult': isAdult,
        if (startChapter != null) 'start_chapter': startChapter,
      },
    );
  }

  /// 장면에 처음 나온 인물의 초상화·목소리를 만든다(이미 있으면 그대로 돌려준다).
  Future<Map<String, dynamic>> ensureCanonMedia(
    String contentId,
    String characterId,
  ) async => await _mediaPost(
    '/canon/media',
    data: {'content_id': contentId, 'character_id': characterId},
    receiveTimeout: const Duration(seconds: 180),
  );

  /// 지금 장면 그림(2보석)·영상(10보석). 결과는 그 판의 장면 배경으로도 남는다.
  Future<Map<String, dynamic>> generatePlaySceneImage(
    String sessionId, {
    String style = 'anime',
  }) async => await _mediaPost(
    '/play/sessions/$sessionId/scene-image',
    data: {'style': style},
    receiveTimeout: const Duration(seconds: 180),
  );
  Future<Map<String, dynamic>> generatePlaySceneVideo(
    String sessionId, {
    String style = 'anime',
  }) async => await _mediaPost(
    '/play/sessions/$sessionId/scene-video',
    data: {'style': style},
    receiveTimeout: const Duration(minutes: 6),
  );

  /// 작가가 인물 초상화를 화풍을 골라 다시 그린다(1💎).
  Future<Map<String, dynamic>> redrawCanonPortrait(
    String contentId,
    String characterId, {
    String style = 'anime',
  }) async => await _mediaPost(
    '/canon/media/redraw',
    data: {'content_id': contentId, 'character_id': characterId, 'style': style},
    receiveTimeout: const Duration(seconds: 180),
  );

  /// 창작 화면 인물 목록의 초상화(만든 것만). character_id → image_url
  Future<Map<String, String>> getCanonPortraits(String contentId, List<String> ids) async {
    final res = await _mediaGet('/canon/media/$contentId/portraits', query: {'ids': ids.join(',')});
    return Map<String, String>.from((res as Map)['portraits'] as Map? ?? {});
  }

  // ── 플레이(원작 시점 + 자유플레이) ─────────────────────────
  Future<Map<String, dynamic>> playStart(
    String contentId, {
    String? protagonistId,
    String? protagonistName,
    int? startChapter,
    int maxPlayers = 1,
  }) async => await _post(
    '/play/start',
    data: {
      'content_id': contentId,
      if (protagonistId != null) 'protagonist_id': protagonistId,
      if (protagonistName != null) 'protagonist_name': protagonistName,
      if (startChapter != null) 'start_chapter': startChapter,
      'max_players': maxPlayers,
    },
  );

  /// 선택지 번호(choice)나 자유 행동(text) 중 하나만 보낸다.
  Future<Map<String, dynamic>> playTurn(
    String sessionId, {
    int? choice,
    String? text,
  }) async => await _post(
    '/play/turn',
    data: {
      'session_id': sessionId,
      if (choice != null) 'choice': choice,
      if (text != null) 'text': text,
    },
  );

  Future<Map<String, dynamic>> playJoin(
    String sessionId, {
    String? protagonistId,
    String? protagonistName,
  }) async => await _post(
    '/play/sessions/$sessionId/join',
    data: {
      if (protagonistId != null) 'protagonist_id': protagonistId,
      if (protagonistName != null) 'protagonist_name': protagonistName,
    },
  );

  Future<Map<String, dynamic>> playSessions() async =>
      await _get('/play/sessions');

  Future<Map<String, dynamic>> playSession(String sessionId) async =>
      await _get('/play/sessions/$sessionId');

  Future<void> deletePlaySession(String sessionId) async =>
      await _delete('/play/sessions/$sessionId');

  // ── TTS 합성 ─────────────────────────────────────────────
  /// tts_configs 항목의 text / voice_profile 을 그대로 넘겨 WAV 바이트를 반환.
  /// 반환: (bytes, coinSpent) — coinSpent=0이면 캐시 히트(무료).
  Future<(List<int>, int)> synthesizeTts({
    required String text,
    String tone = '차분',
    double pitch = 0.0,
    double speed = 1.0,
    String language = 'ko',
    String gender = 'female',
    String ageGroup = '성인',
  }) async {
    // Authorization 헤더는 _buildInterceptor()가 자동으로 주입한다.
    final res = await _dio.post(
      '$mediaBaseUrl/audio/tts',
      data: {
        'text': text,
        'tone': tone,
        'pitch': pitch,
        'speed': speed,
        'language': language,
        'gender': gender,
        'age_group': ageGroup,
      },
      options: Options(responseType: ResponseType.bytes),
    );
    final coinSpent =
        int.tryParse(res.headers.value('X-Coin-Spent') ?? '') ?? 0;
    return (res.data as List<int>, coinSpent);
  }
}

final apiClient = ApiClient(); // 전역 싱글턴 인스턴스

/// Riverpod 주입 시임. Provider 코드는 전역 대신 이걸 읽어야
/// 테스트에서 overrideWithValue로 모킹할 수 있다.
final apiClientProvider = Provider<ApiClient>((ref) => apiClient);
