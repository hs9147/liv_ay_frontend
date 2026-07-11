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

  test('gameSessionsProvider는 주입된 ApiClient로 세션 목록을 파싱한다', () async {
    when(() => mock.getGameSessions()).thenAnswer(
      (_) async => {
        'sessions': [
          {'session_id': 's1', 'status': 'active'},
        ],
      },
    );

    final sessions = await container.read(gameSessionsProvider.future);

    expect(sessions, [
      {'session_id': 's1', 'status': 'active'},
    ]);
    verify(() => mock.getGameSessions()).called(1);
  });

  test('multiUnreadCountsProvider는 종료 세션을 제외하고 unread를 조회한다', () async {
    when(() => mock.getGameSessions()).thenAnswer(
      (_) async => {
        'sessions': [
          {'session_id': 's1', 'status': 'active', 'instance_id': 'i1'},
          {'session_id': 's2', 'status': 'ended', 'instance_id': 'i2'},
          {'session_id': 's3', 'status': 'active'}, // instance_id 없음 → 제외
        ],
      },
    );
    when(() => mock.getMultiUnreadCounts(['i1'])).thenAnswer(
      (_) async => {
        'counts': {'i1': 3},
      },
    );

    final counts = await container.read(multiUnreadCountsProvider.future);

    expect(counts, {'i1': 3});
    verify(() => mock.getMultiUnreadCounts(['i1'])).called(1);
  });

  test('세션이 없으면 unread 조회를 생략하고 빈 맵을 돌려준다', () async {
    when(() => mock.getGameSessions()).thenAnswer((_) async => {'sessions': []});

    final counts = await container.read(multiUnreadCountsProvider.future);

    expect(counts, isEmpty);
    verifyNever(() => mock.getMultiUnreadCounts(any()));
  });
}
