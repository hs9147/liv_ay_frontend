import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/core/api_client.dart';

/// ③ media-api 주소.
///
/// **안 넣어도 앱이 돌아야 한다.** 미디어 라우트는 app-api에도 그대로 마운트돼 있어서
/// (라우터를 복사하지 않고 같은 것을 마운트한다 — 결정 32), media-api를 띄우기 전에도
/// 배포가 밀려도 앱은 깨지지 않는다.
void main() {
  test('주입하지 않으면 app-api 주소로 떨어진다', () {
    // dart-define 없이 도는 검사 환경이 곧 그 상황이다.
    expect(ApiClient.mediaBaseUrl, ApiClient.baseUrl);
  });

  test('주소는 비어 있지 않다 — 빈 값이면 상대 경로로 나가 엉뚱한 곳을 친다', () {
    expect(ApiClient.mediaBaseUrl, isNotEmpty);
  });
}
