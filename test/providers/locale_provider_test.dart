import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/providers/locale_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// UI 언어의 초기값은 **기기 언어**다 (총괄 확정 2026-08).
///
/// 고정 기본값을 두면 일본어 기기에서 앱을 켠 사람이 한국어 화면을 먼저 본다.
/// 다만 지원하지 않는 언어를 그대로 두면 설정에는 그 언어가 뜨는데 화면은 한국어가
/// 나온다 — 설정과 보이는 것이 어긋나므로 지원 목록 안으로 좁힌다.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(binding.platformDispatcher.clearLocaleTestValue);

  test('기기 언어가 지원 목록에 있으면 그대로 쓴다', () {
    for (final code in ['ko', 'en', 'ja', 'zh']) {
      binding.platformDispatcher.localeTestValue = Locale(code);
      expect(deviceLocale(), Locale(code));
    }
  });

  test('지원하지 않는 기기 언어는 한국어로 떨어진다', () {
    binding.platformDispatcher.localeTestValue = const Locale('fr', 'FR');
    expect(deviceLocale(), const Locale('ko'));
  });

  test('provider가 그 값으로 시작한다 — 고정 기본값이 아니다', () async {
    // `deviceLocale()`이 맞는 값을 내도 provider가 안 쓰면 아무 소용이 없다.
    SharedPreferences.setMockInitialValues({});
    binding.platformDispatcher.localeTestValue = const Locale('ja');

    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(localeProvider), const Locale('ja'));
  });

  test('저장된 값이 있으면 사람이 고른 것이 기기 설정을 이긴다', () async {
    SharedPreferences.setMockInitialValues({'app_locale': 'en'});
    binding.platformDispatcher.localeTestValue = const Locale('ja');

    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(localeProvider);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(localeProvider), const Locale('en'));
  });

  test('나라 코드는 떼고 언어만 본다 — 사전이 언어 코드로 되어 있다', () {
    binding.platformDispatcher.localeTestValue = const Locale('en', 'GB');
    expect(deviceLocale(), const Locale('en'));
    expect(AppLocalizations(deviceLocale()).cancel, isNotEmpty);
  });
}
