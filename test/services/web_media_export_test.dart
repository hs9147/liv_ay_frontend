// 웹에서 나가는 이미지에는 표식이 붙는다.
//
// 지금까지 웹 다운로드는 `launchUrl`로 원본 주소를 새 탭에 여는 것이 전부였다.
// 서버 파일을 그대로 받는 것이라 새길 틈이 없었고, **웹에서만 AI 표식이 빠져
// 있었다** — 앱에서는 붙으니 눈으로는 알기 어렵다.
//
// 실제 브라우저 저장(blob 앵커)까지는 여기서 못 본다. 그 앞의 두 가지를 본다:
// 바이트를 새겨서 넘기는가, 그리고 **읽기에 실패하면 원본으로 물러서지 않는가.**
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/services/ai_notice_stamp.dart';
import 'package:liv_ay_frontend/services/web_media_export.dart';

/// 표식을 새기기 전 원본 역할을 할 단색 PNG.
Future<Uint8List> _solidPng(int w, int h) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()..color = const Color(0xFFEEEEEE),
  );
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('읽어 온 바이트를 새겨서 넘긴다', () async {
    final source = await _solidPng(160, 100);
    Uint8List? handed;

    await downloadStampedImage(
      'https://cdn.test/a.webp',
      fetch: (_) async => source,
      save: (bytes, name) async => handed = bytes,
    );

    expect(handed, isNotNull);
    // 새기면 바이트가 달라진다. 그대로면 원본이 나간 것이다.
    expect(handed, isNot(equals(source)));
    // 새긴 결과는 PNG다(ai_notice_stamp가 PNG로 다시 인코딩한다).
    expect(handed!.sublist(1, 4), equals('PNG'.codeUnits));
  });

  test('바이트를 못 읽으면 던진다 — 원본 주소로 물러서지 않는다', () async {
    // 버킷 CORS가 안 열려 있으면 여기서 실패한다. 그때 원본을 열어 주면
    // 표식 없는 파일이 나가고 사람은 성공했다고 믿는다.
    var saved = false;

    await expectLater(
      downloadStampedImage(
        'https://cdn.test/a.webp',
        fetch: (_) async => throw StateError('CORS'),
        save: (_, __) async => saved = true,
      ),
      throwsA(isA<StateError>()),
    );
    expect(saved, isFalse);
  });

  test('파일 이름은 png다 — 새기고 나면 형식이 바뀐다', () async {
    String? name;

    await downloadStampedImage(
      'https://cdn.test/a.webp',
      fetch: (_) async => await _solidPng(160, 100),
      save: (_, n) async => name = n,
    );

    expect(name, endsWith('.png'));
  });

  test('표식 문구는 영어 한 벌뿐이다', () {
    // 파일에 남는 고정 표식이라 언어마다 달라지면 같은 그림이 사람마다 다른
    // 도장을 달고 나간다(총괄 확정 2026-08).
    expect(aiNoticeText, 'AI generated image by LIV-AY');
  });
}
