import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/services/stamped_video.dart';

/// 나가는 영상의 표식본을 받아 오는 길.
///
/// 지키려는 것은 하나다 — **표식 없는 파일이 조용히 나가지 않는 것.** 실패도 시간
/// 초과도 던져야 하고, 어느 쪽이든 원본으로 물러서면 안 된다. 물러서면 사람은
/// 성공했다고 믿는다.

StampRequest _accepts(Map<String, dynamic> response) =>
    (_) async => response;

StampStatuses _emits(List<Map<String, dynamic>?> docs) =>
    (_) => Stream.fromIterable(docs);

void main() {
  test('이미 구워져 있으면 기다리지 않고 그대로 쓴다', () async {
    // 한 번 구운 영상을 다시 굽지 않는다 — 서버가 파생물로 들고 있다.
    final url = await stampedVideoUrl(
      'vid1',
      request: _accepts({'status': 'ready', 'url': 'https://cdn/s.mp4'}),
      statuses: (_) => const Stream<Map<String, dynamic>?>.empty(),
    );

    expect(url, 'https://cdn/s.mp4');
  });

  test('대기 중이면 준비될 때까지 기다렸다가 그 URL을 준다', () async {
    final url = await stampedVideoUrl(
      'vid1',
      request: _accepts({'status': 'pending', 'url': null}),
      statuses: _emits([
        {'status': 'pending', 'url': null},
        {'status': 'pending', 'url': null},
        {'status': 'ready', 'url': 'https://cdn/s.mp4'},
      ]),
    );

    expect(url, 'https://cdn/s.mp4');
  });

  test('준비됐다면서 URL이 비어 있으면 준비된 것으로 치지 않는다', () async {
    // 빈 URL을 그대로 넘기면 다운로드가 엉뚱한 실패로 끝나고 이유를 알 수 없다.
    final url = await stampedVideoUrl(
      'vid1',
      request: _accepts({'status': 'pending'}),
      statuses: _emits([
        {'status': 'ready', 'url': ''},
        {'status': 'ready', 'url': 'https://cdn/s.mp4'},
      ]),
    );

    expect(url, 'https://cdn/s.mp4');
  });

  test('실패는 던진다 — 원본으로 물러서지 않는다', () async {
    expect(
      () => stampedVideoUrl(
        'vid1',
        request: _accepts({'status': 'pending'}),
        statuses: _emits([
          {'status': 'failed', 'error': 'ffmpeg exploded'}
        ]),
      ),
      throwsA(isA<StampedVideoFailed>()),
    );
  });

  test('오래 걸리면 시간 초과로 던진다 — 조용히 원본이 나가지 않는다', () async {
    expect(
      () => stampedVideoUrl(
        'vid1',
        request: _accepts({'status': 'pending'}),
        // 영영 준비되지 않는 경우 — 닫히지도 않는 스트림이라야 시간 초과를 본다.
        statuses: (_) => StreamController<Map<String, dynamic>?>().stream,
        timeout: const Duration(milliseconds: 50),
      ),
      throwsA(isA<StampedVideoTimeout>()),
    );
  });

  test('접수 응답이 ready라도 URL이 없으면 기다린다', () async {
    final url = await stampedVideoUrl(
      'vid1',
      request: _accepts({'status': 'ready', 'url': ''}),
      statuses: _emits([
        {'status': 'ready', 'url': 'https://cdn/s.mp4'}
      ]),
    );

    expect(url, 'https://cdn/s.mp4');
  });
}
