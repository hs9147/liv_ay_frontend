enum EventPriority {
  urgent,     // 0 — 긴급
  main,       // 1 — 메인
  sub,        // 2 — 서브
  daily,      // 3 — 일상
}

enum EventStage {
  none,       // 0 — 미발생
  intro,      // 1 — 도입
  develop,    // 2 — 전개
  crisis,     // 3 — 위기
  climax,     // 4 — 절정
  conclusion, // 5 — 결론
  end,        // 6 — 종료
}

extension EventPriorityLabel on EventPriority {
  String get label => const ['긴급', '메인', '서브', '일상'][index];
}

extension EventStageLabel on EventStage {
  String get label => const ['미발생', '도입', '전개', '위기', '절정', '결론', '종료'][index];
}
