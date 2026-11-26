import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/widgets/media_gen_confirm.dart';

/// 보석이 드는 생성은 소요 보석을 보여 주고, 확인을 눌러야만 진행한다.
void main() {
  Future<bool?> open(WidgetTester tester, String tap) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ko'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () async => result = await confirmMediaGen(ctx, cost: '2💎', title: '장면 그림'),
          child: const Text('go'),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2💎 젬이 소모됩니다'), findsOneWidget);
    await tester.tap(find.text(tap));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('확인을 누르면 진행한다', (tester) async {
    expect(await open(tester, '확인'), isTrue);
  });

  testWidgets('취소하면 진행하지 않는다', (tester) async {
    expect(await open(tester, '취소'), isFalse);
  });
}
