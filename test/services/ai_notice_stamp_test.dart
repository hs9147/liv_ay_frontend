import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/services/ai_notice_stamp.dart';

/// 밖으로 나가는 이미지의 표식 — 실제 바이트를 만들어 확인한다.
///
/// "그렸다"는 말만으로는 모자란다. 표시가 안 보이면 표시가 아니므로 **찍힌 자리가
/// 실제로 달라졌는지** 보고, 동시에 **그림 전체를 덮지 않았는지**도 본다.
///
/// 픽셀 하나를 집어 보지는 않는다. 문구는 UI 언어를 따라 달라지고, 길이가 바뀌면
/// 같은 자리가 글자일 수도 판일 수도 있어서 검사가 표식이 아니라 글자 수에 걸린다.
/// 아래쪽 띠 전체를 본다.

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

Future<ui.Image> _decode(Uint8List png) async =>
    (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;

Future<ByteData> _pixels(Uint8List png) async =>
    (await (await _decode(png)).toByteData())!;

/// [fromY]~[toY] 줄에서 두 이미지가 다른 픽셀 수.
Future<int> _differingRows(Uint8List a, Uint8List b, int fromY, int toY) async {
  final pa = await _pixels(a);
  final pb = await _pixels(b);
  final width = (await _decode(a)).width;
  var n = 0;
  for (var y = fromY; y < toY; y++) {
    for (var x = 0; x < width; x++) {
      final o = (y * width + x) * 4;
      if (pa.getUint32(o) != pb.getUint32(o)) n++;
    }
  }
  return n;
}

/// [fromY]~[toY] 줄에 **확실히 어두운** 픽셀이 있는가.
///
/// 흰 그림에 흰 글자만 얹으면 글자 픽셀이 배경과 같은 값이라 아무것도 안 보인다.
/// 어두운 판이 깔렸는지는 이렇게만 확인된다.
Future<bool> _hasDark(Uint8List png, int fromY, int toY) async {
  final p = await _pixels(png);
  final width = (await _decode(png)).width;
  for (var y = fromY; y < toY; y++) {
    for (var x = 0; x < width; x++) {
      // rawRgba의 첫 바이트가 R이다.
      if (((p.getUint32((y * width + x) * 4) >> 24) & 0xFF) < 0x80) return true;
    }
  }
  return false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('크기를 바꾸지 않는다 — 잘리거나 늘어나면 그림이 상한다', () async {
    final source = await _solid(320, 200, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(source, 'AI generated image by LIV-AY');

    final image = await _decode(stamped);
    expect(image.width, 320);
    expect(image.height, 200);
  });

  test('아래쪽에 실제로 무언가 찍힌다', () async {
    final source = await _solid(320, 200, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(source, 'AI generated image by LIV-AY');

    expect(await _differingRows(source, stamped, 170, 200), greaterThan(0));
  });

  test('그림 전체를 덮지는 않는다', () async {
    final source = await _solid(320, 200, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(source, 'AI generated image by LIV-AY');

    // 위쪽 절반은 원본 그대로.
    expect(await _differingRows(source, stamped, 0, 100), 0);
  });

  test('밝은 그림에서도 판을 깔아 글자가 묻히지 않는다', () async {
    // 흰 글자만 얹으면 흰 배경에서 표시가 사라진다 — 안 보이는 표시는 표시가 아니다.
    final white = await _solid(320, 200, const Color(0xFFFFFFFF));

    final stamped = await stampAiNotice(white, 'AI generated image by LIV-AY');

    expect(await _hasDark(stamped, 170, 200), isTrue);
  });

  test('납작한 그림에서 글자가 그림을 덮지 않는다 — 짧은 축 기준', () async {
    // 폭에 비례시키면 가로로 긴 그림에서 글자가 높이를 다 먹는다. 짧은 축을
    // 기준으로 잡아야 어느 비율에서도 구석에 머문다.
    final wide = await _solid(960, 120, const Color(0xFF3366CC));

    final stamped = await stampAiNotice(wide, 'AI generated image by LIV-AY');

    // 세로 한가운데는 손대지 않는다.
    expect(await _differingRows(wide, stamped, 40, 80), 0);
  });

  test('표식은 UI 언어를 따른다 — 네 언어 모두 자기 문구가 있다', () {
    // 키가 빠진 언어는 `_t`가 조용히 한국어로 떨어진다. 영어로 쓰는 사람이 한국어
    // 도장을 받고, 아무 데서도 실패하지 않는다.
    String stamp(String code) => AppLocalizations(Locale(code)).aiNoticeStamp;

    expect(stamp('en'), 'AI generated image by LIV-AY');
    expect(stamp('ko'), 'AI 생성 이미지 · LIV-AY');
    expect({for (final c in ['ko', 'en', 'ja', 'zh']) stamp(c)}, hasLength(4));
    // 어느 언어든 무엇인지와 어디서 왔는지를 말한다.
    for (final c in ['ko', 'en', 'ja', 'zh']) {
      expect(stamp(c), contains('AI'));
      expect(stamp(c), contains('LIV-AY'));
    }
  });

  test('읽을 수 없는 바이트는 조용히 통과시키지 않는다', () async {
    // 원본으로 되돌아가면 표시 없는 파일이 저장되고, 부르는 쪽은 성공했다고 믿는다.
    expect(
      () => stampAiNotice(Uint8List.fromList([1, 2, 3, 4]), 'AI generated image by LIV-AY'),
      throwsA(anything),
    );
  });
}
