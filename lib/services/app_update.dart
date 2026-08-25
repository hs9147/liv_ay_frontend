/// 앱 업데이트 판정 — **틀리면 사람이 갇히거나, 깨진 버전으로 남는다.**
///
/// 서버가 `min_version`·`latest_version`을 준다. 현재 버전이 `min_version`보다
/// 낮으면 **강제**(닫을 수 없는 안내), `latest_version`보다만 낮으면 권장이다.
///
/// 화면 안에 있던 것을 꺼냈다. `State`의 private 메서드로 두면 검사할 수가 없고,
/// 여기서 조용히 틀리면 **둘 다 나쁜 쪽으로 틀린다**: 강제가 안 걸리면 깨진 버전이
/// 계속 돌고, 잘못 걸리면 최신 버전 사용자가 닫을 수 없는 창에 갇힌다.
library;

enum UpdateRequirement {
  /// 최신이다. 아무것도 띄우지 않는다.
  none,

  /// 새 버전이 있다. 닫을 수 있는 안내.
  optional,

  /// 이 버전은 더 이상 지원되지 않는다. 닫을 수 없는 안내.
  forced,
}

/// 점으로 구분된 버전 문자열을 **숫자로** 비교한다. `current < target`이면 true.
///
/// 문자열 비교로 하면 `1.10.0 < 1.9.0`이 참이 되어 최신 사용자에게 강제 업데이트가
/// 걸린다. 자릿수가 다른 경우(`1.0` vs `1.0.0`)는 빈 자리를 0으로 채운다.
bool isVersionLower(String current, String target) {
  final c = current.split('.').map((s) => int.tryParse(s) ?? 0).toList();
  final t = target.split('.').map((s) => int.tryParse(s) ?? 0).toList();
  for (var i = 0; i < c.length || i < t.length; i++) {
    final cv = i < c.length ? c[i] : 0;
    final tv = i < t.length ? t[i] : 0;
    if (cv != tv) return cv < tv;
  }
  return false;
}

/// 서버 설정과 현재 버전을 놓고 무엇을 띄울지 정한다.
///
/// 설정이 비어 있으면 [UpdateRequirement.none]이다 — 값이 없는 것을 "지원 종료"로
/// 읽으면, 설정을 안 넣은 프로젝트의 모든 사용자가 갇힌다.
UpdateRequirement updateRequirement({
  required String current,
  String? minVersion,
  String? latestVersion,
}) {
  if (minVersion != null && isVersionLower(current, minVersion)) {
    return UpdateRequirement.forced;
  }
  if (latestVersion != null && isVersionLower(current, latestVersion)) {
    return UpdateRequirement.optional;
  }
  return UpdateRequirement.none;
}
