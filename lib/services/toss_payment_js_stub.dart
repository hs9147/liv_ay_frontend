/// Stub implementation for dart:js (non-web platforms)
/// 이 파일은 iOS/Android에서 사용됩니다.

class JsContext {
  dynamic operator [](String key) => null;
  dynamic callMethod(String method, [List<dynamic>? args]) {}
}

final JsContext context = JsContext();
