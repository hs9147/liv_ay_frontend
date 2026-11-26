import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';

const _kSelfModelKey = 'admin_self_model';
const _kSelfImageModelsKey = 'admin_self_image_models';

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

/// 어드민이 고른 화풍별 자체 이미지 체크포인트(style → 이름). 이 기기에만 저장하고, ApiClient가 헤더로 싣는다.
final selfImageModelsProvider =
    NotifierProvider<SelfImageModelsNotifier, Map<String, String>>(SelfImageModelsNotifier.new);

class SelfImageModelsNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() {
    _load();
    return ApiClient.selfImageModels;
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSelfImageModelsKey);
    Map<String, String> value = {};
    if (raw != null) {
      try {
        value = (jsonDecode(raw) as Map).map((k, v) => MapEntry('$k', '$v'));
      } catch (_) {}
    }
    ApiClient.selfImageModels = value;
    state = value;
  }

  /// name이 null이면 그 화풍은 칸 기본으로 돌린다.
  Future<void> choose(String style, String? name) async {
    final next = {...state};
    if (name == null) {
      next.remove(style);
    } else {
      next[style] = name;
    }
    ApiClient.selfImageModels = next;
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSelfImageModelsKey, jsonEncode(next));
  }
}
