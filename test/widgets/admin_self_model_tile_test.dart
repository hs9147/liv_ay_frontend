import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:liv_ay_frontend/core/api_client.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/widgets/admin_self_model_tile.dart';

class _Auth extends Mock implements FirebaseAuth {}

class _OkApi extends ApiClient {
  _OkApi() : super(dio: Dio(), auth: _Auth());
  @override
  Future<Map<String, dynamic>> getSelfModelStatus() async => {
        'configured': true, 'reachable': true, 'model_ready': true, 'model': 'qwen3:8b',
        'image': {
          'configured': true, 'reachable': true, 'adult_ok': true,
          'models': [
            {'style': 'anime', 'name': 'animagine', 'choices': [
              {'name': 'animagine', 'adult': false}, {'name': 'NoobAI', 'adult': true}]},
          ],
        },
        'tts': {'configured': false},
      };
}

class _Api extends ApiClient {
  _Api(this.error) : super(dio: Dio(), auth: _Auth());
  final Object error;
  @override
  Future<Map<String, dynamic>> getSelfModelStatus() async => throw error;
}

DioException _dio(Object? error) =>
    DioException(requestOptions: RequestOptions(path: '/admin/self-model'), error: error);

Future<void> _pump(WidgetTester tester, Object error, {required bool enabled}) async {
  SharedPreferences.setMockInitialValues({'admin_self_model': enabled});
  await tester.pumpWidget(ProviderScope(
    overrides: [apiClientProvider.overrideWithValue(_Api(error))],
    child: const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale('ko'),
      home: Scaffold(body: AdminSelfModelTile()),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    ApiClient.useSelfModel = false;
    ApiClient.selfImageModels = {};
  });

  testWidgets('켜져 있으면 화풍별로 모델을 고르고, 성인 모델은 표시해 준다', (tester) async {
    SharedPreferences.setMockInitialValues({'admin_self_model': true});
    await tester.pumpWidget(ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(_OkApi())],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('ko'),
        home: Scaffold(body: AdminSelfModelTile()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('기본 (animagine)'), findsOneWidget);
    await tester.tap(find.text('기본 (animagine)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('NoobAI · 성인').last);
    await tester.pumpAndSettle();
    expect(ApiClient.selfImageModels, {'anime': 'NoobAI'});
  });

  testWidgets('어드민이 아니면(403) 칸을 숨긴다', (tester) async {
    await _pump(tester, _dio(ApiException(403, 'forbidden')), enabled: true);
    expect(find.byType(SwitchListTile), findsNothing);
  });

  testWidgets('켜 둔 채 상태 조회가 막히면(네트워크·CORS) 끌 수 있게 칸을 남긴다', (tester) async {
    await _pump(tester, _dio(null), enabled: true);
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.textContaining('상태를 불러오지 못했어요'), findsOneWidget);
  });

  testWidgets('꺼져 있고 상태를 모르면 숨긴다', (tester) async {
    await _pump(tester, _dio(null), enabled: false);
    expect(find.byType(SwitchListTile), findsNothing);
  });
}
