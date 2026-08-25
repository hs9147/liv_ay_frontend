import 'dart:typed_data';

/// 웹이 아닌 빌드용 자리. 여기까지 오는 경로는 `kIsWeb` 뒤에만 있다.
Future<void> saveBytesInBrowser(Uint8List bytes, String filename) async {
  throw UnsupportedError('saveBytesInBrowser는 웹에서만 쓴다');
}
