import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:liv_ay_frontend/core/api_client.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/models/character_model3d.dart';
import 'package:liv_ay_frontend/screens/character_model3d_screen.dart';

class _Api extends Mock implements ApiClient {}

void main() {
  late _Api api;
  final id = 'a' * 64;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    api = _Api();
  });
  Widget app() => MaterialApp(
    locale: const Locale('ko'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: CharacterModel3DScreen(
      contentId: 'book',
      characterId: 'hero',
      characterName: 'Hero',
      client: api,
      preferenceScope: 'test-user',
    ),
  );

  testWidgets('opening the mobile screen does not start a paid generation', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Hero'), findsOneWidget);
    verifyNever(
      () => api.createCharacterModel3D(
        contentId: any(named: 'contentId'),
        characterId: any(named: 'characterId'),
      ),
    );
    verifyNever(() => api.advanceCharacterModel3D(any()));
  });

  testWidgets('loads existing job read-only and persists only its id', (
    tester,
  ) async {
    when(
      () => api.getCharacterModel3D(id, cancelToken: any(named: 'cancelToken')),
    ).thenAnswer(
      (_) async => CharacterModel3DJob(
        id: id,
        contentId: 'book',
        characterId: 'hero',
        status: 'generating',
        sourceCurrent: true,
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, id);
    await tester.tap(find.text('상태 불러오기'));
    await tester.pumpAndSettle();
    expect(find.text('외부 API에서 모델 생성 중'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('model3d_job_test-user_book_hero'), id);
    verifyNever(() => api.advanceCharacterModel3D(any()));
  });

  testWidgets('rejects a job from another character without applying it', (
    tester,
  ) async {
    when(
      () => api.getCharacterModel3D(id, cancelToken: any(named: 'cancelToken')),
    ).thenAnswer(
      (_) async => CharacterModel3DJob(
        id: id,
        contentId: 'other',
        characterId: 'hero',
        status: 'ready',
        sourceCurrent: true,
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, id);
    await tester.tap(find.text('상태 불러오기'));
    await tester.pumpAndSettle();
    expect(find.text('선택한 콘텐츠·캐릭터의 작업이 아닙니다.'), findsOneWidget);
    verifyNever(() => api.applyCharacterModel3D(any(), any()));
  });

  testWidgets('paid generation requires explicit confirmation', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ExpansionTile));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('유료 모델 생성 요청'));
    await tester.tap(find.text('유료 모델 생성 요청'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    verifyNever(
      () => api.createCharacterModel3D(
        contentId: any(named: 'contentId'),
        characterId: any(named: 'characterId'),
      ),
    );
  });
}
