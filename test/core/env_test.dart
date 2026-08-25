// `.env`의 주소가 `/api/v1`로 끝나는지.
//
// 이 파일은 `--dart-define-from-file=.env`로 빌드에 실린다. 클라이언트는 여기에
// 경로를 그대로 이어 붙이므로(`$mediaBaseUrl/media/library`), **접미가 빠지면
// 두 가지가 동시에 조용히 깨진다:**
//
// 1. 모든 미디어 호출이 404가 된다.
// 2. `_relativePath`가 `/api/v1`을 찾아 경로를 떼어 내는데 그게 없으면 전체 URL을
//    경로 집합과 대조하게 되어 **Idempotency-Key가 안 붙는다** — 재시도 한 번에
//    보석이 두 번 빠지고, 요청은 둘 다 200이다.
//
// 실제로 MEDIA_API_BASE_URL이 접미 없이 들어온 적이 있다(2026-08).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('API 주소는 /api/v1로 끝난다', () {
    final env = <String, String>{};
    for (final line in File('.env').readAsLinesSync()) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('#') || !t.contains('=')) continue;
      final i = t.indexOf('=');
      env[t.substring(0, i).trim()] = t.substring(i + 1).trim();
    }

    for (final key in ['API_BASE_URL', 'MEDIA_API_BASE_URL']) {
      final value = env[key];
      expect(value, isNotNull, reason: '$key이 .env에 없다');
      expect(
        value,
        endsWith('/api/v1'),
        reason: '$key이 /api/v1로 끝나지 않는다: $value\n'
            '경로를 그대로 이어 붙이므로 모든 호출이 404가 되고, '
            'Idempotency-Key도 안 붙는다.',
      );
    }
  });
}
