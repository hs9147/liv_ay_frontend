import '../l10n/app_localizations.dart';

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
  String label(AppLocalizations l10n) => switch (this) {
        EventPriority.urgent => l10n.eventPriorityUrgent,
        EventPriority.main => l10n.eventPriorityMain,
        EventPriority.sub => l10n.eventPrioritySub,
        EventPriority.daily => l10n.eventPriorityDaily,
      };
}

extension EventStageLabel on EventStage {
  String label(AppLocalizations l10n) => switch (this) {
        EventStage.none => l10n.eventStageNone,
        EventStage.intro => l10n.eventStageIntro,
        EventStage.develop => l10n.eventStageDevelop,
        EventStage.crisis => l10n.eventStageCrisis,
        EventStage.climax => l10n.eventStageClimax,
        EventStage.conclusion => l10n.eventStageConclusion,
        EventStage.end => l10n.eventStageEnd,
      };
}
