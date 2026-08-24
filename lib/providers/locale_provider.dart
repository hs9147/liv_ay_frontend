import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';

const _kLocaleKey = 'app_locale';

// 1. Riverpod 3.x 규격: StateNotifierProvider 대신 NotifierProvider를 사용합니다.
final localeProvider = NotifierProvider<LocaleNotifier, Locale>(LocaleNotifier.new);

// 2. StateNotifier 대신 Notifier를 상속받습니다.
class LocaleNotifier extends Notifier<Locale> {
  
  // 3. 생성자 대신 build() 메서드를 오버라이드하여 초기 상태를 반환합니다.
  @override
  Locale build() {
    // 기존 생성자에서 호출하던 비동기 로드 함수를 여기서 실행합니다.
    _load();
    // 고른 적이 없으면 **기기 언어**로 시작한다(총괄 확정 2026-08). 저장된 값이
    // 있으면 _load()가 곧 덮어쓴다 — 사람이 고른 것이 기기 설정을 이긴다.
    return deviceLocale();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLocaleKey);
    if (code != null) {
      state = Locale(code); // 저장된 언어가 있다면 상태를 업데이트합니다.
    }
  }

  Future<void> setLocale(Locale locale) async {
    state = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocaleKey, locale.languageCode);
  }
}

/// 기기 언어 — UI 언어의 **초기값**이다(총괄 확정 2026-08).
///
/// 지원하지 않는 언어면 한국어로 떨어진다. 지원 목록에 없는 언어를 그대로 두면
/// `AppLocalizations`가 어차피 한국어를 돌려주는데, 화면에는 그 언어를 고른 것처럼
/// 남아 **설정과 보이는 것이 어긋난다.**
Locale deviceLocale() {
  // `PlatformDispatcher.instance`가 아니라 바인딩을 거친다 — 앞의 것은 검사 더블을
  // 지나치므로 언어별 검사를 아예 쓸 수 없다.
  final code = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final supported =
      AppLocalizations.supportedLocales.any((l) => l.languageCode == code);
  return supported ? Locale(code) : const Locale('ko');
}
