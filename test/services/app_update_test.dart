// 강제 업데이트 판정.
//
// 둘 다 나쁜 쪽으로 틀린다. 강제가 **안** 걸리면 깨진 버전이 계속 돌고, 잘못
// 걸리면 최신 사용자가 닫을 수 없는 창에 갇힌다. 화면 안 private 메서드로 있어서
// 지금까지 검사가 하나도 없었다.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_frontend/l10n/app_localizations.dart';
import 'package:liv_ay_frontend/services/app_update.dart';

void main() {
  group('버전 비교', () {
    test('앞자리부터 숫자로 본다', () {
      expect(isVersionLower('1.0.0', '1.1.0'), isTrue);
      expect(isVersionLower('1.1.0', '1.0.0'), isFalse);
      expect(isVersionLower('1.0.0', '1.0.0'), isFalse);
    });

    test('두 자리 숫자를 문자열로 비교하지 않는다', () {
      // 문자열이면 '10' < '9'가 참이 되어 **최신 사용자에게 강제 업데이트가 걸린다.**
      expect(isVersionLower('1.10.0', '1.9.0'), isFalse);
      expect(isVersionLower('1.9.0', '1.10.0'), isTrue);
    });

    test('자릿수가 달라도 같은 버전은 같다', () {
      expect(isVersionLower('1.0', '1.0.0'), isFalse);
      expect(isVersionLower('1.0.0', '1.0'), isFalse);
      expect(isVersionLower('1.0', '1.0.1'), isTrue);
    });

    test('숫자가 아닌 조각은 0으로 읽는다 — 던지지 않는다', () {
      // 스토어 표기가 '1.2.0-beta'처럼 올 수 있다. 여기서 던지면 확인 자체가
      // best-effort catch에 먹혀 **아무 안내도 안 뜬다.**
      expect(isVersionLower('1.2.beta', '1.3.0'), isTrue);
    });
  });

  group('무엇을 띄울지', () {
    test('min_version보다 낮으면 강제다', () {
      expect(
        updateRequirement(
            current: '1.0.0', minVersion: '1.1.0', latestVersion: '1.2.0'),
        UpdateRequirement.forced,
      );
    });

    test('latest_version보다만 낮으면 권장이다', () {
      expect(
        updateRequirement(
            current: '1.1.0', minVersion: '1.1.0', latestVersion: '1.2.0'),
        UpdateRequirement.optional,
      );
    });

    test('둘 다 만족하면 아무것도 안 띄운다', () {
      expect(
        updateRequirement(
            current: '1.2.0', minVersion: '1.1.0', latestVersion: '1.2.0'),
        UpdateRequirement.none,
      );
    });

    test('설정이 비어 있으면 강제하지 않는다', () {
      // 값이 없는 것을 "지원 종료"로 읽으면, 설정을 안 넣은 순간 **모든 사용자가
      // 닫을 수 없는 창에 갇힌다.**
      expect(
        updateRequirement(current: '1.0.0'),
        UpdateRequirement.none,
      );
      expect(
        updateRequirement(current: '1.0.0', latestVersion: '1.1.0'),
        UpdateRequirement.optional,
      );
    });

    test('min만 있고 최신이면 안 띄운다', () {
      expect(
        updateRequirement(current: '2.0.0', minVersion: '1.1.0'),
        UpdateRequirement.none,
      );
    });
  });

  test('강제 안내 문구가 네 언어에 다 있다', () {
    // 키가 빠진 언어는 조용히 한국어로 떨어진다 — 영어로 쓰는 사람이 한국어
    // 안내를 앞에 두고 앱을 못 쓰게 된다.
    for (final key in [
      (String c) => AppLocalizations(Locale(c)).homeUpdateRequiredBody,
      (String c) => AppLocalizations(Locale(c)).homeUpdateAvailableTitle,
      (String c) => AppLocalizations(Locale(c)).homeUpdateNowButton,
    ]) {
      final seen = {for (final c in ['ko', 'en', 'ja', 'zh']) key(c)};
      expect(seen, hasLength(4));
      for (final s in seen) {
        expect(s, isNotEmpty);
      }
    }
  });
}
