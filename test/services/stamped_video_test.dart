import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/services/stamped_video.dart';

/// 나가는 영상의 표식본을 받아 오는 길.
///
/// 지키려는 것은 하나다 — **표식 없는 파일이 조용히 나가지 않는 것.** 서버가 URL을
/// 안 주면 던져야 하고, 원본으로 물러서면 안 된다.

StampRequest _answers(Map<String, dynamic> response) => (_) async => response;

void main() {
  test('서버가 준 표식본 URL을 그대로 쓴다', () async {
    final url = await stampedVideoUrl(
      'vid1',
      request: _answers({'status': 'ready', 'url': 'https://cdn/s.mp4'}),
    );

    expect(url, 'https://cdn/s.mp4');
  });

  test('URL이 없으면 던진다 — 원본으로 물러서지 않는다', () async {
    expect(
      () => stampedVideoUrl('vid1', request: _answers({'status': 'failed'})),
      throwsA(isA<StampedVideoFailed>()),
    );
  });

  test('URL이 빈 문자열이어도 던진다', () async {
    // 빈 URL을 그대로 넘기면 다운로드가 엉뚱한 실패로 끝나고 이유를 알 수 없다.
    expect(
      () => stampedVideoUrl(
          'vid1', request: _answers({'status': 'ready', 'url': ''})),
      throwsA(isA<StampedVideoFailed>()),
    );
  });
}
