// api_client.dart의 경로 리터럴이 백엔드 OpenAPI 스냅숏에 존재하는지 검증하는
// 계약 테스트. 백엔드에서 라우트가 개명/삭제되면 여기서 드러난다.
//
// **어느 배포 단위로 보내는지까지 본다.** 앱은 이제 두 곳을 부른다: 대부분은
// app-api, 미디어(생성·보관함·BGM·표식)는 media-api다. "백엔드 어딘가에는 있다"로
// 만족하면 **미디어 경로를 app-api로 부르는 실수**를 못 잡는데, 그게 지금 실제로
// 깨지는 방식이다 — media 표면이 app-api에서 내려갔고, 그쪽으로 부르면 404다.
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
  final snapshot =
      json.decode(File('test/core/openapi_paths.json').readAsStringSync())
          as Map<String, dynamic>;

  Set<String> pathsOf(String unit) =>
      (snapshot[unit] as Map<String, dynamic>).keys.map(_normalize).toSet();

  test('api_client.dart의 모든 경로가 그 경로를 서비스하는 단위에 존재한다', () {
    final appPaths = pathsOf('app');
    final mediaPaths = pathsOf('media');
    final source = File('lib/core/api_client.dart').readAsStringSync();

    final wrongUnit = <String>{};
    final missing = <String>{};

    // **줄이 아니라 호출 단위로 읽는다.** 여러 줄에 걸친 호출이 많아서
    // (`_mediaGet(\n  '/media/library',`) 줄만 보면 어느 헬퍼로 보내는지 놓친다.
    final calls = RegExp(
      r"(_media(?:Post|Get|Delete)|_post|_get|_delete|_dio\.(?:post|get|put|delete))"
      r"(?:<[A-Za-z0-9_<>,?\s]+>)?\(\s*'(?:\$(?:media)?[bB]aseUrl)?(/[^']*)'",
      dotAll: true,
    );

    for (final m in calls.allMatches(source)) {
      final helper = m.group(1)!;
      final literal = source.substring(m.start, m.end);
      final toMedia =
          helper.startsWith('_media') || literal.contains(r'$mediaBaseUrl');

      var path = m.group(2)!;
      final q = path.indexOf('?');
      if (q >= 0) path = path.substring(0, q);
      if (path == '/' || path.endsWith('/')) continue;

      final normalized = _normalize('/api/v1$path');
      final expected = toMedia ? mediaPaths : appPaths;
      final other = toMedia ? appPaths : mediaPaths;

      if (expected.contains(normalized)) continue;
      if (other.contains(normalized)) {
        wrongUnit.add('$path → ${toMedia ? "media-api" : "app-api"}로 보내는데 '
            '${toMedia ? "app-api" : "media-api"}에 있다');
      } else {
        missing.add(path);
      }
    }

    expect(
      wrongUnit,
      isEmpty,
      reason: '경로는 있는데 **다른 서비스**로 보내고 있습니다(404가 됩니다):\n'
          '${wrongUnit.join("\n")}',
    );
    expect(
      missing,
      isEmpty,
      reason:
          '백엔드 OpenAPI에 없는 경로를 호출하고 있습니다: $missing\n'
          '백엔드 라우트가 바뀌었다면 스냅숏을 재생성해 test/core/openapi_paths.json 을 갱신하세요.',
    );
  });

  test('Idempotency-Key 대상 경로가 백엔드에 실재한다', () {
    // 이 목록은 호출이 아니라 문자열 집합이라 위 검사가 못 본다. 여기 이름이
    // 어긋나면 헤더가 조용히 안 붙고, 재시도 한 번에 보석이 두 번 빠진다.
    final all = pathsOf('app').union(pathsOf('media'));
    final source = File('lib/core/api_client.dart').readAsStringSync();
    final block = RegExp(r'const exact = \{(.*?)\};', dotAll: true)
        .firstMatch(source)!
        .group(1)!;

    final unknown = RegExp(r"'(/[^']*)'")
        .allMatches(block)
        .map((m) => m.group(1)!)
        .where((p) => !all.contains(_normalize('/api/v1$p')))
        .toSet();

    expect(unknown, isEmpty, reason: '백엔드에 없는 멱등 경로: $unknown');
  });

  test('미디어 경로는 app-api에 없다', () {
    // 스냅숏 쪽 사실 확인 — 위 검사가 "둘 다에 있어서" 통과하는 일이 없게 한다.
    final appPaths = pathsOf('app');
    final leaked = appPaths.where((p) =>
        p.startsWith('/api/v1/media') ||
        p.startsWith('/api/v1/image') ||
        p.startsWith('/api/v1/audio') ||
        p.contains('/generate/'));

    expect(leaked, isEmpty, reason: 'app-api 스냅숏에 남은 media 경로: $leaked');
  });
}
