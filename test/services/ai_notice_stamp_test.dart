import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/services/ai_notice_stamp.dart';

/// 밖으로 나가는 이미지의 고지 — 실제 바이트를 만들어 확인한다.
///
/// "그렸다"는 말만으로는 모자란다. 표시가 안 보이면 표시가 아니므로 **찍힌 자리의
/// 픽셀이 실제로 바뀌었는지** 보고, 동시에 **그림 전체를 덮지 않았는지**도 본다.

/// 단색 이미지를 PNG 바이트로 만든다 — 검사 입력.
Future<Uint8List> _solid(int w, int h, Color color) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()..color = color,
  );
  final image = await recorder.endRecording().toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// 픽셀 하나의 ARGB 값.
Future<int> _pixelAt(Uint8List png, int x, int y) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final data = await image.toByteData();
  final offset = (y * image.width + x) * 4;
  return data!.getUint32(offset);
}

Future<ui.Image> _decode(Uint8List png) async =>
    (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('크기를 바꾸지 않는다 — 잘리거나 늘어나면 그림이 상한다', () async {
    final source = await _solid(320, 200, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(source, '허구 · AI 생성');

    final image = await _decode(stamped);
    expect(image.width, 320);
    expect(image.height, 200);
  });

  test('찍힌 자리의 픽셀이 실제로 바뀐다', () async {
    final source = await _solid(320, 200, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(source, '허구 · AI 생성');

    // 오른쪽 아래 구석 — 고지를 놓는 자리.
    final before = await _pixelAt(source, 300, 185);
    final after = await _pixelAt(stamped, 300, 185);
    expect(after, isNot(before));
  });

  test('그림 전체를 덮지는 않는다', () async {
    final source = await _solid(320, 200, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(source, '허구 · AI 생성');

    // 왼쪽 위 — 원본이 그대로 남아 있어야 한다.
    expect(await _pixelAt(stamped, 10, 10), await _pixelAt(source, 10, 10));
  });

  test('밝은 그림에서도 판을 깔아 글자가 묻히지 않는다', () async {
    // 흰 글자만 얹으면 흰 배경에서 표시가 사라진다.
    final white = await _solid(320, 200, const Color(0xFFFFFFFF));

    final stamped = await stampAiNotice(white, '허구 · AI 생성');

    expect(await _pixelAt(stamped, 300, 185), isNot(await _pixelAt(white, 300, 185)));
  });

  test('납작한 그림에서 글자가 그림을 덮지 않는다 — 짧은 축 기준', () async {
    // 폭에 비례시키면 가로로 긴 그림에서 글자가 높이를 다 먹는다. 짧은 축을
    // 기준으로 잡아야 어느 비율에서도 구석에 머문다.
    final wide = await _solid(960, 120, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(wide, '허구 · AI 생성');

    // 세로 한가운데는 손대지 않는다.
    expect(await _pixelAt(stamped, 900, 60), await _pixelAt(wide, 900, 60));
  });

  test('영어 문구도 같은 자리에 같은 방식으로 새긴다', () async {
    // 문구는 화면이 지역화 계층에서 꺼내 넘긴다. 언어가 달라도 새기는 동작은 같다.
    final source = await _solid(320, 200, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(source, 'Fiction · AI-generated');

    final image = await _decode(stamped);
    expect(image.width, 320);
    expect(await _pixelAt(stamped, 300, 185), isNot(await _pixelAt(source, 300, 185)));
    expect(await _pixelAt(stamped, 10, 10), await _pixelAt(source, 10, 10));
  });

  test('한국어·영어 문구가 둘 다 사전에 있다', () {
    // 키가 빠지면 `_t`가 조용히 한국어로 떨어진다 — 영어 기기에 한국어 도장이
    // 찍히고 아무 데서도 실패하지 않는다.
    final ko = AppLocalizations(const Locale('ko')).aiNoticeStamp;
    final en = AppLocalizations(const Locale('en')).aiNoticeStamp;

    expect(ko, '허구 · AI 생성');
    expect(en, 'Fiction · AI-generated');
    // 같은 것을 말한다: 허구 + AI 생성.
    expect(en, contains('Fiction'));
    expect(en, contains('AI-generated'));
  });

  test('읽을 수 없는 바이트는 조용히 통과시키지 않는다', () async {
    // 원본으로 되돌아가면 표시 없는 파일이 저장되고, 부르는 쪽은 성공했다고 믿는다.
    expect(
      () => stampAiNotice(Uint8List.fromList([1, 2, 3, 4]), '허구 · AI 생성'),
      throwsA(anything),
    );
  });
}
