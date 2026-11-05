import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:liv_ay_frontend/models/character_model3d.dart';
import 'package:liv_ay_frontend/widgets/model3d_renderer.dart';
import '../test/helpers/model3d_fixture.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('offline native WebView GLB → 8 PNG → ZIP', (tester) async {
    final model = model3dFixture();
    final result = Completer<Model3DRenderResult>();
    Object? failure;
    var progress = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 220,
            child: Model3DRenderer(
              model: model,
              sha256: sha256.convert(model).toString(),
              onResult: result.complete,
              onError: (error) {
                failure = error;
              },
              onProgress: (count) {
                progress = count;
              },
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 120 && !result.isCompleted && failure == null; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(failure, isNull, reason: failure?.toString());
    expect(
      result.isCompleted,
      isTrue,
      reason: 'native renderer did not finish; progress=$progress',
    );
    final zip = (await result.future).zip;
    final files = model3dStoredZip(zip);
    expect(
      files.keys.toSet(),
      model3dRenderNames.map((name) => '$name.png').toSet(),
    );
    expect(progress, 8);
    for (final bytes in files.values) {
      expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      final header = ByteData.sublistView(bytes);
      expect(header.getUint32(16), 512);
      expect(header.getUint32(20), 768);
    }
    // 生成アーティファクトのみ。認証・生成プロバイダー・運用データは使用しない。
    final file = File(
      '${Directory.systemTemp.path}/livay-model3d-native-renders.zip',
    );
    await file.writeAsBytes(zip);
    // 선택적인 호스트 loopback 수집기로 전달하면 같은 백엔드 PNG 검증기까지 통과한다.
    // 테스트 바이너리에만 포함되며 운영·유료 API는 호출하지 않는다.
    const collector = String.fromEnvironment('MODEL3D_TEST_COLLECTOR');
    if (collector.isNotEmpty) {
      final uri = Uri.parse(
        '$collector/artifacts/${Platform.isAndroid ? "android" : "ios"}',
      );
      expect(['127.0.0.1', '10.0.2.2'].contains(uri.host), isTrue);
      expect(uri.port, 8768);
      final http = HttpClient();
      try {
        final request = await http.postUrl(uri);
        request.headers.contentType = ContentType('application', 'zip');
        request.add(zip);
        final response = await request.close();
        expect(response.statusCode, 200);
        final validation =
            jsonDecode(await utf8.decoder.bind(response).join()) as Map;
        expect(validation['validated'], 8);
      } finally {
        http.close(force: true);
      }
    }
    debugPrint(
      'MODEL3D_OFFLINE_VERIFIED views=${files.length} bytes=${zip.length} artifact=${file.path}',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
