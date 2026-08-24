import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/widgets/fullscreen_media_overlay.dart';

/// 영상 다운로드는 서버가 표식을 구울 때까지 기다린다(5초 영상에 약 1.7초, 인스턴스가
/// 식어 있었으면 콜드 스타트가 더 붙는다).
///
/// 그동안 아무 말이 없으면 멈춘 것처럼 보이고, 사람은 다시 누르거나 나가 버린다.

Widget _app(Widget home) => MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // 오버레이는 실제로 Scaffold 위에 얹히는 라우트다(showGeneralDialog).
      // 스낵바가 표시될 곳이 있어야 한다.
      home: Scaffold(body: home),
    );

void main() {
  test('기다림 안내가 네 언어에 다 있다', () {
    // 키가 빠진 언어는 `_t`가 조용히 한국어로 떨어진다 — 영어로 쓰는 사람이 한국어
    // 안내를 보고, 아무 데서도 실패하지 않는다.
    String msg(String code) => AppLocalizations(Locale(code)).mediaStampPreparing;

    expect({for (final c in ['ko', 'en', 'ja', 'zh']) msg(c)}, hasLength(4));
    for (final c in ['ko', 'en', 'ja', 'zh']) {
      expect(msg(c), isNotEmpty);
    }
  });

  group('버튼 글자', () {
    final l10n = AppLocalizations(const Locale('ko'));

    test('영상을 기다리는 동안에는 왜 기다리는지 말한다', () {
      expect(downloadLabel(l10n, downloading: true, isVideo: true),
          l10n.mediaStampPreparing);
    });

    test('이미지는 기다림 안내를 쓰지 않는다 — 기기에서 바로 새긴다', () {
      expect(downloadLabel(l10n, downloading: true, isVideo: false),
          l10n.mediaDownloadButton);
    });

    test('누르기 전에는 그냥 다운로드다', () {
      expect(downloadLabel(l10n, downloading: false, isVideo: true),
          l10n.mediaDownloadButton);
    });
  });

  testWidgets('id 없는 영상은 표식 없는 원본을 저장하지 않는다', (tester) async {
    // 저장 대신 실패를 말한다. (막는 것과 `!`로 터지는 것을 이 검사가 가르지는
    // 못한다 — 어느 쪽이든 원본은 안 나간다는 것까지가 여기서 확인되는 것이다.)
    await tester.pumpWidget(_app(const FullscreenMediaOverlay(
      url: 'https://example.test/v.mp4',
      isVideo: true,
    )));
    await tester.pump();

    await tester.tap(find.byIcon(Icons.download_outlined));
    await tester.pump();

    final l10n = AppLocalizations(const Locale('ko'));
    expect(find.text(l10n.mediaDownloadFailed), findsOneWidget);
    // 기다리는 것처럼 보이면 안 된다 — 시작조차 안 했다.
    expect(find.text(l10n.mediaStampPreparing), findsNothing);
  });

}
