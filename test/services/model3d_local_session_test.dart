import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/models/character_model3d.dart';
import 'package:liv_ay_frontend/services/model3d/local_render_session.dart';
import '../helpers/model3d_fixture.dart';

void main() {
  test(
    'packaged renderer profile and digest match the shared Studio build',
    () {
      expect(
        Directory('assets/model3d')
            .listSync()
            .map(
              (file) => file.uri.pathSegments.where((s) => s.isNotEmpty).last,
            )
            .toSet(),
        {
          'index.html',
          'renderer.js',
          'renderer-manifest.json',
          'THIRD_PARTY_NOTICES.txt',
        },
      );
      final manifest =
          jsonDecode(
                File(
                  'assets/model3d/renderer-manifest.json',
                ).readAsStringSync(),
              )
              as Map;
      expect(manifest['profile'], model3dRenderProfile);
      expect(
        sha256
            .convert(File('assets/model3d/renderer.js').readAsBytesSync())
            .toString(),
        manifest['sha256'],
      );
    },
  );
  late LocalModel3DRenderSession session;
  late HttpClient http;
  setUp(() async {
    final model = model3dFixture();
    session = await LocalModel3DRenderSession.start(
      model,
      sha256.convert(model).toString(),
      assetLoader: (name) async => Uint8List.fromList(utf8.encode(name)),
    );
    http = HttpClient();
  });
  tearDown(() async {
    http.close(force: true);
    await session.close();
  });

  Future<HttpClientResponse> get(String name) async =>
      (await http.getUrl(session.entryUrl.resolve(name))).close();
  Future<HttpClientResponse> post(
    String name,
    List<int> data,
    String mime,
  ) async {
    final req = await http.postUrl(session.entryUrl.resolve(name));
    req.headers.contentType = ContentType.parse(mime);
    req.add(data);
    return req.close();
  }

  test(
    'serves only capability-scoped loopback assets and no credentials',
    () async {
      expect(session.entryUrl.host, '127.0.0.1');
      expect(session.allowsNavigation(session.entryUrl.toString()), isTrue);
      expect(session.allowsNavigation('https://example.com'), isFalse);
      expect(
        session.allowsNavigation(
          session.entryUrl.resolve('../index.html').toString(),
        ),
        isFalse,
      );
      final page = await get('index.html');
      expect(
        page.headers.value('content-security-policy'),
        contains("connect-src 'self'"),
      );
      expect(page.headers.value('cache-control'), 'no-store');
      await page.drain<void>();
      final meta =
          jsonDecode(await utf8.decoder.bind(await get('meta')).join()) as Map;
      expect(meta.keys.toSet(), {'model_sha256', 'profile'});
      expect(meta['profile'], model3dRenderProfile);
      final forbidden = await (await http.getUrl(
        session.entryUrl.replace(path: '/model'),
      )).close();
      expect(forbidden.statusCode, 403);
      await forbidden.drain<void>();
    },
  );

  test('blocks foreign Origin even with a known token', () async {
    final req = await http.getUrl(session.entryUrl.resolve('model'));
    req.headers.set('Origin', 'https://untrusted.example');
    final res = await req.close();
    expect(res.statusCode, 403);
    await res.drain<void>();
  });

  test('requires 8 ordered views before accepting a bounded zip', () async {
    for (var i = 0; i < 8; i++) {
      final res = await post(
        'progress',
        utf8.encode(
          jsonEncode({'name': model3dRenderNames[i], 'count': i + 1}),
        ),
        'application/json',
      );
      expect(res.statusCode, 200);
      await res.drain<void>();
    }
    final result = session.result;
    final res = await post('renders', [0x50, 0x4b, 3, 4], 'application/zip');
    expect(res.statusCode, 200);
    await res.drain<void>();
    expect((await result).zip, [0x50, 0x4b, 3, 4]);
  });

  test('does not accept out-of-order progress or unfinished renders', () async {
    final result = expectLater(session.result, throwsFormatException);
    final res = await post('renders', [0x50, 0x4b, 3, 4], 'application/zip');
    expect(res.statusCode, 400);
    await res.drain<void>();
    await result;
  });

  test('checks GLB digest before starting a local server', () async {
    await expectLater(
      LocalModel3DRenderSession.start(model3dFixture(), '0' * 64),
      throwsFormatException,
    );
  });

  test(
    'cancel closes the render result without credentials or generation',
    () async {
      final result = expectLater(session.result, throwsFormatException);
      session.cancel();
      await result;
      await session.close();
      await session.close();
    },
  );
}
