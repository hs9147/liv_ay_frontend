/// 웹에서 밖으로 나가는 이미지 — **표식을 새겨서 내보낸다.**
///
/// 앱에는 갤러리가 있어서 `media_export.dart`가 그쪽을 맡는다. 웹에는 갤러리가
/// 없고, 지금까지는 `launchUrl`로 원본 주소를 새 탭에 여는 것이 전부였다. 그건
/// 서버 파일을 그대로 받는 것이라 새길 틈이 없다 — **웹 다운로드에만 AI 표식이
/// 빠져 있던 이유가 그것이다.**
///
/// 여기서는 바이트를 먼저 읽고, 새기고, 그 사본을 내려 준다.
///
/// **바이트를 읽으려면 버킷 CORS가 열려 있어야 한다**(`liv_ay_backend/cors.json`,
/// `apply-cors.sh`). 안 열려 있으면 읽기에서 실패하고 여기서 던진다 — 원본으로
/// 물러서지 않는다. 표식 없는 파일이 조용히 저장되는 쪽이 더 나쁘다.
library;

import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'ai_notice_stamp.dart';
import 'web_download_stub.dart'
    if (dart.library.js_interop) 'web_download_web.dart';

/// 브라우저에서 이미지를 내려받는다 — 표식을 새긴 PNG로.
///
/// 이름이 `.png`인 것은 새기고 나면 형식이 바뀌기 때문이다(webp → png).
/// [fetch]·[save]는 검사용 주입점이다.
Future<void> downloadStampedImage(
  String url, {
  String filename = 'liv-ay.png',
  Future<Uint8List> Function(String url)? fetch,
  Future<void> Function(Uint8List bytes, String filename)? save,
}) async {
  final bytes = await (fetch ?? _fetchBytes)(url);
  final stamped = await stampAiNotice(bytes);
  await (save ?? saveBytesInBrowser)(stamped, filename);
}

Future<Uint8List> _fetchBytes(String url) async {
  final res = await Dio().get<List<int>>(
    url,
    options: Options(responseType: ResponseType.bytes),
  );
  return Uint8List.fromList(res.data!);
}
