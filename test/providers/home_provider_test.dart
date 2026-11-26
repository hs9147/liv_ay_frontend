// apiClientProvider 주입 시임 검증 — ProviderContainer override로 ApiClient를
// 모킹해 provider 로직을 실 네트워크/Firebase 없이 테스트하는 템플릿.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:liv_ay_frontend/core/api_client.dart';
import 'package:liv_ay_frontend/providers/home_provider.dart';

class _MockApiClient extends Mock implements ApiClient {}

void main() {
  late _MockApiClient mock;
  late ProviderContainer container;

  setUp(() {
    mock = _MockApiClient();
    container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(mock)],
    );
    addTearDown(container.dispose);
  });

  test('gameSessionsProvider는 /play/sessions를 홈 카드 키로 맞춘다', () async {
    when(() => mock.playSessions()).thenAnswer(
      (_) async => {
        'sessions': [
          {'session_id': 's1', 'content_id': 'c1', 'turn': 4, 'title': '삼국지', 'thumbnail_url': 'https://x/c.webp'},
        ],
      },
    );

    final sessions = await container.read(gameSessionsProvider.future);

    expect(sessions.single['turn_count'], 4);
    expect(sessions.single['cover_image_url'], 'https://x/c.webp');
    expect(sessions.single['title'], '삼국지');
    verify(() => mock.playSessions()).called(1);
  });
}
