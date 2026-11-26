import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/widgets/chapter_picker.dart';

/// 시작 시점은 소제목 목록에서 고른다. 소제목을 비운 회는 n화로 보인다.
void main() {
  testWidgets('소제목 목록에서 고른 회를 돌려준다', (tester) async {
    int? result;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () async =>
              result = await pickChapter(ctx, current: 1, chapters: 3, titles: const ['도원의 맹세', '', '탁군의 장터']),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('1. 도원의 맹세'), findsOneWidget);
    expect(find.text('2화'), findsOneWidget);
    await tester.tap(find.text('3. 탁군의 장터'));
    await tester.pumpAndSettle();
    expect(result, 3);
  });
}
