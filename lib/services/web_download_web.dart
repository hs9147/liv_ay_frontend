/// 브라우저에 파일을 내려 준다 — 웹 전용 구현.
///
/// 앱에서는 내려받은 파일을 갤러리에 넣지만(`media_export.dart`), 웹에는 갤러리가
/// 없다. 대신 바이트로 blob을 만들고 앵커를 눌러 브라우저의 다운로드로 넘긴다.
///
/// **`launchUrl`로 원본 주소를 여는 것과 다르다.** 그건 서버 파일을 그대로
/// 받는 것이라 표식을 새길 틈이 없다 — 웹에서 AI 표식이 빠져 있던 이유가 그것이다.
/// 여기서는 이미 새긴 바이트를 넘기므로, 나가는 사본에 표식이 붙는다.
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<void> saveBytesInBrowser(Uint8List bytes, String filename) async {
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = filename;
  // 문서에 붙여야 클릭이 먹는 브라우저가 있다.
  web.document.body!.append(anchor);
  anchor.click();
  anchor.remove();
  // 즉시 회수하면 다운로드가 시작되기 전에 blob이 사라지는 브라우저가 있다.
  await Future<void>.delayed(const Duration(seconds: 1));
  web.URL.revokeObjectURL(url);
}
