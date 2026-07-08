import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/core/api_client.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';

void main() {
  group('ApiExceptionL10n.localizedMessage', () {
    Widget buildTestWidget(Widget child) {
      return MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(body: child),
      );
    }

    testWidgets('Returns original message when code is null', (WidgetTester tester) async {
      final exception = ApiException(500, 'Original Server Error');

      late String localizedMessage;
      await tester.pumpWidget(buildTestWidget(
        Builder(
          builder: (BuildContext context) {
            localizedMessage = exception.localizedMessage(context);
            return Container();
          },
        ),
      ));

      expect(localizedMessage, 'Original Server Error');
    });

    testWidgets('Returns original message when code exists but no mapping is found', (WidgetTester tester) async {
      final exception = ApiException(400, 'Unknown error', code: 'UNKNOWN_CODE');

      late String localizedMessage;
      await tester.pumpWidget(buildTestWidget(
        Builder(
          builder: (BuildContext context) {
            localizedMessage = exception.localizedMessage(context);
            return Container();
          },
        ),
      ));

      expect(localizedMessage, 'Unknown error');
    });

    testWidgets('Returns localized string when code exists and mapping is found', (WidgetTester tester) async {
      final exception = ApiException(403, 'Fallback error', code: 'ACCESS_DENIED');

      late String localizedMessage;
      await tester.pumpWidget(buildTestWidget(
        Builder(
          builder: (BuildContext context) {
            localizedMessage = exception.localizedMessage(context);
            return Container();
          },
        ),
      ));

      expect(localizedMessage, 'You do not have access permission.');
    });

    testWidgets('Returns localized string with interpolated parameters when code and params exist', (WidgetTester tester) async {
      final exception = ApiException(400, 'Fallback error', code: 'CASHOUT_BELOW_MINIMUM', params: {'min_cash': 10000});

      late String localizedMessage;
      await tester.pumpWidget(buildTestWidget(
        Builder(
          builder: (BuildContext context) {
            localizedMessage = exception.localizedMessage(context);
            return Container();
          },
        ),
      ));

      expect(localizedMessage, 'Minimum cashout amount: 10000 cash');
    });
  });
}
