// ApiClient Dio 인터셉터 테스트 — 수기 작성 로직 중 가장 위험한 부분을 검증한다:
// 토큰 부착, Idempotency-Key 주입, 네트워크 오류 시 동일 키 재시도,
// 401 토큰 갱신 재시도, 구조화 에러 → ApiException 매핑.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:liv_ay_frontend/core/api_client.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

/// 요청을 기록하고 주입된 핸들러로 응답하는 어댑터 (실 네트워크 없음)
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.onFetch);
  final Future<ResponseBody> Function(RequestOptions options) onFetch;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, int status) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

void main() {
  late _MockFirebaseAuth auth;
  late _MockUser user;

  setUp(() {
    auth = _MockFirebaseAuth();
    user = _MockUser();
    when(() => auth.currentUser).thenReturn(user);
    when(() => user.uid).thenReturn('user-1');
    when(() => user.getIdToken()).thenAnswer((_) async => 'tok123');
  });

  ApiClient buildClient(_FakeAdapter adapter) {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://api.test/api/v1',
        responseType: ResponseType.json,
      ),
    )..httpClientAdapter = adapter;
    return ApiClient(dio: dio, auth: auth);
  }

  test('모든 요청에 Firebase ID 토큰이 Authorization 헤더로 붙는다', () async {
    final adapter = _FakeAdapter((_) async => _json({}, 200));
    final client = buildClient(adapter);

    await client.get('/auth/me');

    expect(
      adapter.requests.single.headers['Authorization'],
      'Bearer tok123',
    );
  });

  test('어드민 자체 모델 설정이 켜졌을 때만 X-Livay-Self-Model 헤더가 붙는다', () async {
    final adapter = _FakeAdapter((_) async => _json({}, 200));
    final client = buildClient(adapter);
    addTearDown(() => ApiClient.useSelfModel = false);

    await client.get('/auth/me');
    ApiClient.useSelfModel = true;
    await client.post('/play/turn', data: {});

    expect(adapter.requests[0].headers.containsKey('X-Livay-Self-Model'), isFalse);
    expect(adapter.requests[1].headers['X-Livay-Self-Model'], '1');
  });

  test('고른 자체 이미지 모델은 자체 모델이 켜졌을 때만 헤더로 실린다', () async {
    final adapter = _FakeAdapter((_) async => _json({}, 200));
    final client = buildClient(adapter);
    addTearDown(() {
      ApiClient.useSelfModel = false;
      ApiClient.selfImageModels = {};
    });

    ApiClient.selfImageModels = {'anime': 'NoobAI-XL-v1.1', 'realistic': 'asianRealism'};
    await client.get('/auth/me');
    ApiClient.useSelfModel = true;
    await client.get('/auth/me');

    expect(adapter.requests[0].headers.containsKey('X-Livay-Self-Image-Model'), isFalse);
    expect(adapter.requests[1].headers['X-Livay-Self-Image-Model'],
        'anime=NoobAI-XL-v1.1;realistic=asianRealism');
  });

  test('Idempotency-Key는 AI 과금 POST 경로에만 주입된다', () async {
    final adapter = _FakeAdapter((_) async => _json({}, 200));
    final client = buildClient(adapter);

    await client.post('/play/turn', data: {});
    await client.post('/auth/register', data: {});
    await client.post('/audio/bgm/generate', data: {});

    final gameNext = adapter.requests[0];
    final register = adapter.requests[1];
    final bgm = adapter.requests[2];
    expect(gameNext.headers['Idempotency-Key'], isNotNull);
    // 새로 추가된 과금 경로(bgm)도 키가 주입되어야 한다
    expect(bgm.headers['Idempotency-Key'], isNotNull);
    // uid로 네임스페이스된 키: "<uid>:<32 hex>"
    expect(
      gameNext.headers['Idempotency-Key'],
      matches(RegExp(r'^user-1:[0-9a-f]{32}$')),
    );
    expect(register.headers['Idempotency-Key'], isNull);
  });

  test('media-api로 가는 절대 URL에도 Idempotency-Key가 붙는다', () async {
    // 미디어 생성은 app-api를 떠났고, 그쪽은 `https://…/api/v1/...` 절대 URL로
    // 부른다. 경로 대조가 절대 URL을 못 읽으면 **헤더가 조용히 안 붙는다** —
    // 재시도 한 번에 보석이 두 번 빠지고 요청은 둘 다 200이다.
    final adapter = _FakeAdapter((_) async => _json({}, 200));
    final client = buildClient(adapter);

    await client.post(
        'https://liv-ay-media-api.run.app/api/v1/content/generate/cover',
        data: {});
    await client.post(
        'https://liv-ay-media-api.run.app/api/v1/audio/bgm/generate',
        data: {});
    // 과금이 없는 미디어 경로에는 붙지 않는다 — 캐시할 이유가 없다.
    await client.post(
        'https://liv-ay-media-api.run.app/api/v1/media/abc/apply', data: {});

    expect(adapter.requests[0].headers['Idempotency-Key'], isNotNull);
    expect(adapter.requests[1].headers['Idempotency-Key'], isNotNull);
    expect(adapter.requests[2].headers['Idempotency-Key'], isNull);
  });

  test('초상화·목소리 생성은 긴 전용 receive timeout을 쓴다', () async {
    final adapter = _FakeAdapter((_) async => _json({'status': 'ready'}, 200));
    final client = buildClient(adapter);

    await client.ensureCanonMedia('c1', 'ch1');

    expect(adapter.requests.single.receiveTimeout, const Duration(seconds: 180));
  });

  test('네트워크 오류 시 같은 Idempotency-Key로 1회 자동 재시도한다', () async {
    var calls = 0;
    final adapter = _FakeAdapter((options) async {
      calls++;
      if (calls == 1) throw const SocketException('connection reset');
      return _json({'ok': true}, 200);
    });
    final client = buildClient(adapter);

    final res = await client.post('/play/turn', data: {});

    expect(res.statusCode, 200);
    expect(adapter.requests, hasLength(2));
    final key1 = adapter.requests[0].headers['Idempotency-Key'];
    final key2 = adapter.requests[1].headers['Idempotency-Key'];
    expect(key1, isNotNull);
    expect(key2, key1, reason: '재시도는 반드시 같은 키를 재사용해야 중복 과금이 없다');
  });

  test('401이면 토큰을 강제 갱신해 1회 재시도한다', () async {
    var refreshed = false;
    when(() => user.getIdToken()).thenAnswer(
      (_) async => refreshed ? 'tok-new' : 'tok-old',
    );
    when(() => user.getIdToken(true)).thenAnswer((_) async {
      refreshed = true;
      return 'tok-new';
    });

    var calls = 0;
    final adapter = _FakeAdapter((options) async {
      calls++;
      if (calls == 1) return _json({'detail': 'Unauthorized'}, 401);
      return _json({'ok': true}, 200);
    });
    final client = buildClient(adapter);

    final res = await client.get('/auth/me');

    expect(res.statusCode, 200);
    verify(() => user.getIdToken(true)).called(1);
    expect(adapter.requests, hasLength(2));
    expect(adapter.requests[1].headers['Authorization'], 'Bearer tok-new');
  });

  test('구조화 에러(detail.code)는 code/params를 가진 ApiException으로 매핑된다', () async {
    final adapter = _FakeAdapter(
      (_) async => _json({
        'detail': {
          'code': 'INSUFFICIENT_COIN_BALANCE',
          'params': {'required': 5},
        },
      }, 400),
    );
    final client = buildClient(adapter);

    try {
      await client.get('/auth/me');
      fail('예외가 발생해야 한다');
    } on DioException catch (e) {
      final apiError = e.error;
      expect(apiError, isA<ApiException>());
      final api = apiError as ApiException;
      expect(api.statusCode, 400);
      expect(api.code, 'INSUFFICIENT_COIN_BALANCE');
      expect(api.params, {'required': 5});
    }
  });

  test('비구조화 서버 오류는 GENERIC_SERVER_ERROR 없이 detail 원문을 전달한다', () async {
    final adapter = _FakeAdapter(
      (_) async => _json({'detail': '이미 사용 중인 닉네임입니다.'}, 409),
    );
    final client = buildClient(adapter);

    try {
      await client.get('/auth/me');
      fail('예외가 발생해야 한다');
    } on DioException catch (e) {
      final api = e.error as ApiException;
      expect(api.statusCode, 409);
      expect(api.code, isNull, reason: 'detail이 있으면 원문 메시지를 그대로 쓴다');
      expect(api.message, '이미 사용 중인 닉네임입니다.');
    }
  });
}
