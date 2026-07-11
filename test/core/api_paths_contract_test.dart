// api_client.dart의 경로 리터럴이 백엔드 OpenAPI 스냅숏에 존재하는지 검증하는
// 계약 테스트. 백엔드에서 라우트가 개명/삭제되면 여기서 드러난다.
//
// 스냅숏(openapi_paths.json) 갱신 방법: 백엔드 저장소에서
//   UPDATE_OPENAPI_SNAPSHOT=1 pytest tests/test_openapi_snapshot.py
// 실행 후 liv_ay_backend/tests/openapi_paths.json 을 test/core/ 로 복사.
//
// 주의: 이 테스트는 api_client.dart 안의 리터럴만 검사한다. 제네릭
// get()/post()에 화면 코드가 직접 넘기는 경로는 커버하지 않는다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// 경로 세그먼트 정규화: 백엔드 '{param}'과 클라이언트 '$variable'을 모두 '*'로.
String _normalize(String path) => path
    .split('/')
    .map((s) => s.startsWith('{') || s.contains(r'$') ? '*' : s)
    .join('/');

void main() {
  test('api_client.dart의 모든 경로가 백엔드 OpenAPI 스냅숏에 존재한다', () {
    final source = File('lib/core/api_client.dart').readAsStringSync();
    final snapshot =
        json.decode(File('test/core/openapi_paths.json').readAsStringSync())
            as Map<String, dynamic>;
    final backendPaths = snapshot.keys.map(_normalize).toSet();

    final missing = <String>{};
    for (final line in const LineSplitter().convert(source)) {
      // _isIdempotentPath 등의 접두/접미 검사용 문자열 조각은 경로가 아니다.
      if (line.contains('startsWith(') ||
          line.contains('endsWith(') ||
          line.contains('.contains(')) {
        continue;
      }
      // '/x/y' 및 '$baseUrl/x/y' 형태의 리터럴을 모두 수집
      for (final m in RegExp(r"'(?:\$baseUrl)?(/[^']*)'").allMatches(line)) {
        var path = m.group(1)!;
        final q = path.indexOf('?');
        if (q >= 0) path = path.substring(0, q);
        if (path == '/' || path.endsWith('/')) continue;
        if (!backendPaths.contains(_normalize('/api/v1$path'))) {
          missing.add(path);
        }
      }
    }

    expect(
      missing,
      isEmpty,
      reason:
          '백엔드 OpenAPI에 없는 경로를 호출하고 있습니다: $missing\n'
          '백엔드 라우트가 바뀌었다면 스냅숏을 재생성해 test/core/openapi_paths.json 을 갱신하세요.',
    );
  });
}
