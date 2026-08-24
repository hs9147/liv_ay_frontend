/// 밖으로 나가는 이미지에 고지를 새긴다 (총괄 확정 2026-08 — 허구 및 AI 생성 표기).
///
/// **왜 기기에서 하는가.** 서버가 새기면 원본이 훼손된다 — 같은 그림이 굿즈
/// 인쇄(300DPI)와 홍보에도 쓰이는 구조라, 서버 쪽에 도장을 찍으면 그 용도까지
/// 같이 망가진다. 반면 갤러리 저장은 **플랫폼 밖으로 나가는 지점**이라, 여기서
/// 찍으면 나가는 사본에만 붙고 원본은 깨끗하게 남는다.
///
/// 새 의존성은 쓰지 않는다. Flutter가 이미 갖고 있는 `dart:ui`의 디코더·캔버스로
/// 그리고 다시 인코딩한다.
///
/// **서버가 넣은 IPTC 메타데이터와 겹치는 것이 아니라 서로 다른 구멍을 막는다.**
/// 메타데이터는 편집·재인코딩·스크린샷으로 날아가고, 눈에 보이는 글자는 파일을
/// 갈아 끼워도 화면에 남는다. 다만 여기서 PNG로 다시 인코딩하면 원본의 XMP는
/// 실려 오지 않는다 — 나가는 사본은 보이는 표시 쪽으로 간다.
///
/// **문구는 영어 한 벌뿐이다**(총괄 확정 2026-08). 화면에 읽히는 문장이 아니라 파일에
/// 남는 고정 표식이라, 언어마다 달라지면 같은 그림이 사람마다 다른 도장을 달고
/// 나간다. 그래서 지역화 계층이 아니라 여기 상수로 둔다 — 번역하지 않을 문자열을
/// 그 계층에 두면 계층이 거짓말을 한다.
///
/// **한국어 사용자도 영어 표식을 받는다.** 한국 AI 기본법 해석이 국문 표시를 요구하면
/// 이 자리가 다시 걸린다(§11). 화면 고지는 한국어라 그쪽은 무관하다.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// 이미지에 새기는 표식 — 무엇이고 어디서 나왔는지 한 줄로.
const aiNoticeText = 'AI generated image by LIV-AY';

/// 이미지 바이트에 [aiNoticeText]를 새겨 **PNG 바이트**로 돌려준다.
///
/// 넣은 것과 형식이 달라진다(webp → png). 부르는 쪽은 저장 파일 확장자를 그에
/// 맞춰야 한다 — 갤러리가 확장자로 형식을 판단한다.
Future<Uint8List> stampAiNotice(Uint8List source) async {
  final codec = await ui.instantiateImageCodec(source);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final width = image.width;
  final height = image.height;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawImage(image, Offset.zero, Paint());

  // 글자 크기는 짧은 축에 비례시킨다. 세로로 긴 그림에서 폭에만 맞추면 글자가
  // 그림을 가로지른다. 작은 이미지에서도 읽히도록 아래는 잘라 둔다.
  final shortSide = width < height ? width : height;
  final fontSize = (shortSide * 0.04).clamp(11.0, 48.0);
  final pad = fontSize * 0.5;

  final painter = TextPainter(
    text: TextSpan(
      text: aiNoticeText,
      style: TextStyle(
        color: const Color(0xFFFFFFFF),
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width.toDouble());

  // 밝은 그림 위에서도 읽히도록 어두운 판을 깔고 그 위에 쓴다. 흰 글자만
  // 얹으면 밝은 배경에서 표시가 사라진다 — 안 보이는 표시는 표시가 아니다.
  final boxWidth = painter.width + pad * 2;
  final boxHeight = painter.height + pad;
  final left = width - boxWidth - pad;
  final top = height - boxHeight - pad;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, boxWidth, boxHeight),
      Radius.circular(fontSize * 0.3),
    ),
    Paint()..color = const Color(0x99000000),
  );
  painter.paint(canvas, Offset(left + pad, top + pad / 2));

  final picture = recorder.endRecording();
  final stamped = await picture.toImage(width, height);
  final data = await stamped.toByteData(format: ui.ImageByteFormat.png);

  picture.dispose();
  image.dispose();
  stamped.dispose();
  painter.dispose();

  // 디코딩·인코딩이 실패하면 그대로 던진다. 여기서 원본으로 돌아가면 **표시 없는
  // 파일이 조용히 저장되고** 부르는 쪽은 성공했다고 믿는다.
  return data!.buffer.asUint8List();
}
