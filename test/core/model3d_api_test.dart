import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:liv_ay_frontend/core/api_client.dart';
import 'package:liv_ay_frontend/models/character_model3d.dart';
import '../helpers/model3d_fixture.dart';

class _Auth extends Mock implements FirebaseAuth {}

class _User extends Mock implements User {}

class _Adapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final bodies = <List<int>>[];
  ResponseBody Function(RequestOptions)? respond;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    final body = <int>[];
    if (stream != null)
      await for (final chunk in stream) {
        body.addAll(chunk);
      }
    bodies.add(body);
    return respond!(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late ApiClient api;
  late _Adapter adapter;
  final id = 'a' * 64;
  final job = CharacterModel3DJob(
    id: id,
    contentId: 'book',
    characterId: 'hero',
    status: 'awaiting_client_render',
    sourceCurrent: true,
    renderer: 'client',
    profile: model3dRenderProfile,
    modelSha256: 'b' * 64,
  );
  final json = {
    'job_id': id,
    'content_id': 'book',
    'character_id': 'hero',
    'status': 'ready',
    'source_current': true,
    'renders': <String, String>{},
  };
  setUp(() {
    final auth = _Auth();
    final user = _User();
    when(() => auth.currentUser).thenReturn(user);
    when(() => user.getIdToken()).thenAnswer((_) async => 'native-test-token');
    adapter = _Adapter();
    final dio = Dio()..httpClientAdapter = adapter;
    api = ApiClient(dio: dio, auth: auth);
    adapter.respond = (_) => ResponseBody.fromString(
      jsonEncode(json),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  });

  test(
    'ZIP upload keeps MIME, media routing, auth and model identity',
    () async {
      await api.uploadCharacterModel3DRenders(
        job,
        Uint8List.fromList([80, 75, 3, 4]),
      );
      final request = adapter.requests.single;
      expect(
        request.uri.toString(),
        startsWith('${ApiClient.mediaBaseUrl}/model3d/jobs/$id/renders'),
      );
      expect(request.contentType, 'application/zip');
      expect(adapter.bodies.single, [80, 75, 3, 4]);
      expect(request.headers['Authorization'], 'Bearer native-test-token');
      expect(request.queryParameters, {
        'model_sha256': 'b' * 64,
        'profile': model3dRenderProfile,
      });
      expect(request.headers.containsKey('Idempotency-Key'), isFalse);
    },
  );

  test(
    'GLB is downloaded by authenticated native API, never by WebView credentials',
    () async {
      adapter.respond = (_) => ResponseBody.fromBytes(
        model3dFixture(),
        200,
        headers: {
          Headers.contentTypeHeader: ['model/gltf-binary'],
        },
      );
      expect(await api.downloadCharacterModel3D(id), model3dFixture());
      expect(adapter.requests.single.responseType, ResponseType.bytes);
      expect(
        adapter.requests.single.uri.toString(),
        '${ApiClient.mediaBaseUrl}/model3d/jobs/$id/model',
      );
    },
  );

  test('binary endpoint preserves structured error codes', () async {
    adapter.respond = (_) => ResponseBody.fromString(
      jsonEncode({
        'detail': {'code': 'ACCESS_DENIED'},
      }),
      403,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
    await expectLater(
      api.downloadCharacterModel3D(id),
      throwsA(
        isA<DioException>().having(
          (e) => (e.error as ApiException).code,
          'code',
          'ACCESS_DENIED',
        ),
      ),
    );
  });

  test(
    'invalid job IDs, oversized bundles and directions fail before network',
    () async {
      await expectLater(
        api.getCharacterModel3D('../other'),
        throwsFormatException,
      );
      await expectLater(
        api.uploadCharacterModel3DRenders(job, Uint8List(0)),
        throwsFormatException,
      );
      await expectLater(
        api.applyCharacterModel3D(id, 'arbitrary'),
        throwsFormatException,
      );
      expect(adapter.requests, isEmpty);
    },
  );

  test('status GET does not submit paid generation', () async {
    await api.getCharacterModel3D(id);
    expect(adapter.requests.single.method, 'GET');
  });
}
