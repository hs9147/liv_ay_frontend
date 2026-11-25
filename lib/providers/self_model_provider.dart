import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';

const _kSelfModelKey = 'admin_self_model';

/// 어드민 설정 '자체 모델 사용'. 이 기기에만 저장하고, ApiClient가 헤더로 싣는다.
final selfModelProvider = NotifierProvider<SelfModelNotifier, bool>(SelfModelNotifier.new);

class SelfModelNotifier extends Notifier<bool> {
  @override
  bool build() {
    _load();
    return ApiClient.useSelfModel;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getBool(_kSelfModelKey) ?? false;
    ApiClient.useSelfModel = value;
    state = value;
  }

  Future<void> setEnabled(bool value) async {
    ApiClient.useSelfModel = value;
    state = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSelfModelKey, value);
  }
}
