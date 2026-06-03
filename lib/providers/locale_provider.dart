import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    return const Locale('ko'); // 앱이 켜질 때의 초기 기본값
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