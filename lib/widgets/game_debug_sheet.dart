import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../l10n/app_localizations.dart';
import '../models/event_enums.dart';
import '../providers/game_state_provider.dart';
import '../providers/user_provider.dart';
import '../core/app_colors.dart';

class GameDebugSheet extends ConsumerWidget {
  const GameDebugSheet({super.key});

  static void show(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => const GameDebugSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gameState = ref.read(gameStateProvider);
    final debugState = gameState.debugState;
    final charIdToName = gameState.charIdToName;
    final eventIdToName = gameState.eventIdToName;
    final protagonistCharId = gameState.protagonistCharId;
    final playerNickname = ref.read(userProvider).nickname;
    final worldState = debugState['world_state'] as Map? ?? {};
    final charStates = debugState['char_states'] as Map? ?? {};
    final l10n = AppLocalizations.of(context);

    // character_id → 표시 이름
    // 주인공/플레이어: 닉네임, 임시 캐릭터: role_hint (임시)
    String resolveChar(String id, [Map? cs]) {
      if (protagonistCharId != null &&
          id == protagonistCharId &&
          playerNickname.isNotEmpty) {
        return playerNickname;
      }
      if (charIdToName.containsKey(id)) return charIdToName[id]!;
      final hint = cs?['role_hint']?.toString() ?? '';
      return hint.isNotEmpty ? l10n.gameDebugTempCharSuffix(hint) : id;
    }

    // event_id → 표시 이름 (없으면 id 그대로)
    String resolveEvent(String id) => eventIdToName[id] ?? id;

    // 텍스트 내 캐릭터/사건 id를 이름으로 치환
    String replaceIdsWithNames(String text) {
      if (text.isEmpty) return text;
      var result = text;
      final idMap = <String, String>{};
      if (protagonistCharId != null && playerNickname.isNotEmpty) {
        idMap[protagonistCharId] = playerNickname;
      }
      idMap.addAll(charIdToName);
      idMap.addAll(eventIdToName);
      for (final entry in idMap.entries) {
        if (entry.key.isEmpty) continue;
        result = result.replaceAll(
          RegExp(r'\b' + RegExp.escape(entry.key) + r'\b'),
          entry.value,
        );
      }
      return result;
    }

    final ct = worldState['current_time'];
    String timeStr;
    if (ct is Map) {
      timeStr = [
        ct['year'],
        ct['date'],
        ct['day_of_week'],
        ct['time_period'],
      ].where((v) => v != null && v.toString().isNotEmpty).join(' ');
    } else {
      timeStr = ct?.toString() ?? '';
    }
    final site = worldState['current_site'] as Map?;
    final region = site?['region']?.toString() ?? '';
    final place = site?['place']?.toString() ?? '';

    final stageNames = EventStage.values.map((s) => s.label(l10n)).toList();

    final eventsState = (worldState['events'] as Map?) ?? {};
    final activeIds = List<String>.from(worldState['active_event_ids'] ?? []);

    final referencedSceneId = debugState['referenced_scene_id']?.toString();
    final referencedScenePosition =
        (debugState['referenced_scene_position'] as num?)?.toDouble();

    // state_changes / stage_advances
    final stateChanges = debugState['state_changes'] as Map? ?? {};
    final stageAdvances = debugState['stage_advances'] as List? ?? [];

    String signed(dynamic v) {
      final n = num.tryParse(v?.toString() ?? '0') ?? 0;
      return n >= 0 ? '+$n' : '$n';
    }

    // state_changes 섹션 라인 구성
    final scLines = <String>[];
    final scOutcome = stateChanges['outcome_description']?.toString() ?? '';
    final rawScChar = stateChanges['char_states'];
    final scCharStates = rawScChar is List
        ? {
            for (final c in rawScChar)
              if (c is Map && c['character_id'] != null)
                c['character_id'] as String: c,
          }
        : rawScChar is Map
        ? Map<String, dynamic>.from(rawScChar)
        : <String, dynamic>{};
    final scEventUpdates = stateChanges['event_updates'] as Map? ?? {};
    final scTime = stateChanges['current_time'] as Map?;
    final scSite = stateChanges['current_site'] as Map?;

    if (scOutcome.isNotEmpty) scLines.add(l10n.gameDebugOutcomeLine(scOutcome));
    if (scTime != null) {
      final tv = [
        scTime['year'],
        scTime['date'],
        scTime['day_of_week'],
        scTime['time_period'],
      ].where((v) => v != null && v.toString().isNotEmpty).join(' ');
      if (tv.isNotEmpty) scLines.add(l10n.gameDebugTimeArrowLine(tv));
    }
    if (scSite != null) {
      final sv = [
        scSite['region'],
        scSite['place'],
      ].where((v) => v != null && v.toString().isNotEmpty).join(' > ');
      if (sv.isNotEmpty) scLines.add(l10n.gameDebugPlaceArrowLine(sv));
    }
    for (final entry in scCharStates.entries) {
      final cs = entry.value as Map? ?? {};
      final parts = <String>[];
      final emoDelta = cs['emotion_delta'] as Map? ?? {};
      final enDelta = cs['energy_delta'] as Map? ?? {};
      final impDelta = cs['impairment_delta'] as Map? ?? {};
      final rawRelDelta = cs['relationship_delta'];
      final relDelta = rawRelDelta is List
          ? {
              for (final r in rawRelDelta)
                if (r is Map && r['character_id'] != null)
                  r['character_id'] as String: r,
            }
          : rawRelDelta is Map
          ? Map<String, dynamic>.from(rawRelDelta)
          : <String, dynamic>{};
      final loc = cs['location'] as Map?;
      final app = cs['appearance'] as Map?;
      final secret = cs['reveal_secret']?.toString() ?? '';

      final nonZeroEmo = emoDelta.entries.where(
        (e) => (num.tryParse(e.value.toString()) ?? 0) != 0,
      );
      if (nonZeroEmo.isNotEmpty)
        parts.add(
          l10n.gameDebugParenLine(l10n.gameDebugEmotionLabel,
              nonZeroEmo.map((e) => '${e.key}:${signed(e.value)}').join('/')),
        );
      final nonZeroEn = enDelta.entries.where(
        (e) => (num.tryParse(e.value.toString()) ?? 0) != 0,
      );
      if (nonZeroEn.isNotEmpty)
        parts.add(
          l10n.gameDebugParenLine(l10n.gameDebugEnergyLabel,
              nonZeroEn.map((e) => '${e.key}:${signed(e.value)}').join('/')),
        );
      final nonZeroImp = impDelta.entries.where(
        (e) => (num.tryParse(e.value.toString()) ?? 0) != 0,
      );
      if (nonZeroImp.isNotEmpty)
        parts.add(
          l10n.gameDebugParenLine(l10n.gameDebugImpairmentLabel,
              nonZeroImp.map((e) => '${e.key}:${signed(e.value)}').join('/')),
        );
      for (final rel in relDelta.entries) {
        final relMap = rel.value is Map
            ? Map<String, dynamic>.from(rel.value as Map)
            : <String, dynamic>{};
        final nonZero = relMap.entries.where(
          (e) =>
              e.key != 'character_id' &&
              (num.tryParse(e.value.toString()) ?? 0) != 0,
        );
        if (nonZero.isNotEmpty) {
          parts.add(
            '→${resolveChar(rel.key)}(${nonZero.map((e) => '${e.key}:${signed(e.value)}').join('/')})',
          );
        }
      }
      if (loc != null) {
        final locStr = [
          loc['region'],
          loc['place'],
        ].where((v) => v != null && v.toString().isNotEmpty).join(' > ');
        if (locStr.isNotEmpty) parts.add(l10n.gameDebugLocationArrowLine(locStr));
      }
      if (app != null) {
        final appParts = <String>[];
        if (app['outfit'] != null && app['outfit'].toString().isNotEmpty)
          appParts.add(l10n.gameDebugOutfitLine(app['outfit'].toString()));
        if (app['hair'] != null && app['hair'].toString().isNotEmpty)
          appParts.add(l10n.gameDebugHairLine(app['hair'].toString()));
        if (appParts.isNotEmpty) {
          parts.add(l10n.gameDebugParenLine(l10n.gameDebugAppearanceLabel, appParts.join('/')));
        }
      }
      if (secret.isNotEmpty) parts.add(l10n.gameDebugSecretLine(secret));
      scLines.add(
        '${resolveChar(entry.key, cs)}: ${parts.isEmpty ? l10n.gameDebugNoChangeCompact : parts.join(' / ')}',
      );
    }
    final activated = scEventUpdates.entries
        .where((e) => (e.value as Map?)?['activate'] == true)
        .map((e) => e.key)
        .toList();
    if (activated.isNotEmpty) {
      scLines.add(
        l10n.gameDebugEventActivatedLine(
            activated.map((id) => resolveEvent(id.toString())).join(", ")),
      );
    }
    if (scLines.isEmpty) scLines.add(l10n.gameDebugNoChanges);

    // stage_advances 섹션 라인 구성
    final saLines = stageAdvances.isEmpty
        ? [l10n.gameDebugNoStageChanges]
        : stageAdvances.map((item) {
            final m = item as Map? ?? {};
            final evId = m['event_id']?.toString() ?? '?';
            final prev = m['prev_stage'];
            final curr = m['curr_stage'];
            return l10n.gameDebugStageTransition(resolveEvent(evId), '$prev', '$curr');
          }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      maxChildSize: 0.92,
      minChildSize: 0.35,
      expand: false,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Text(
              AppLocalizations.of(context).gameDebugTitle,
              style: TextStyle(
                color: context.colors.info,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _debugSection(
            context,
            AppLocalizations.of(context).gameDebugTimePlaceSection,
            [
              l10n.gameDebugTimeLine(timeStr.isEmpty ? l10n.gameDebugUnset : timeStr),
              l10n.gameDebugPlaceLine([region, place].where((s) => s.isNotEmpty).join(' > ').isEmpty
                  ? l10n.gameDebugUnset
                  : [region, place].where((s) => s.isNotEmpty).join(' > ')),
            ],
          ),
          const SizedBox(height: 10),
          _debugSection(context, l10n.gameDebugReferencedSceneSection, [
            l10n.gameDebugSceneIdLine(referencedSceneId ?? l10n.none),
            if (referencedScenePosition != null)
              l10n.gameDebugScenePositionLine(
                  (referencedScenePosition * 100).toStringAsFixed(1)),
          ]),
          const SizedBox(height: 10),
          _debugSection(context, l10n.gameDebugPromptCharsSection, () {
            final canonical = List<String>.from(
              debugState['canonical_characters'] ?? [],
            );
            final charsToShow = List<String>.from(
              debugState['chars_to_show'] ?? [],
            );
            return [
              'canonical: ${canonical.isEmpty ? l10n.none : canonical.map((n) => replaceIdsWithNames(n)).join(', ')}',
              'chars_to_show: ${charsToShow.isEmpty ? l10n.none : charsToShow.map((id) => resolveChar(id)).join(', ')}',
            ];
          }()),
          const SizedBox(height: 10),
          _debugSection(
            context,
            AppLocalizations.of(context).gameDebugEventsSection,
            () {
              final activeEntries = eventsState.entries
                  .where((e) => activeIds.contains(e.key))
                  .toList();
              if (activeEntries.isEmpty) return [l10n.gameDebugNoActiveEvents];
              return [
                for (final entry in activeEntries)
                  () {
                    final ev = entry.value as Map? ?? {};
                    final evStageRaw = (ev['stage'] as num?)?.toDouble() ?? 0.0;
                    final evStageIdx = evStageRaw.floor().clamp(
                      0,
                      stageNames.length - 1,
                    );
                    final evStageName = stageNames[evStageIdx];
                    final stageSummary = replaceIdsWithNames(
                      ev['stage_summary']?.toString() ?? '',
                    );
                    final similarity = (ev['similarity'] as num?)?.toDouble();
                    final simStr = similarity != null
                        ? ' ${l10n.gameDebugSimilarityLine(similarity.toStringAsFixed(2))}'
                        : '';
                    final summaryStr = stageSummary.isNotEmpty
                        ? ' "$stageSummary"'
                        : '';
                    return '🟡 ${resolveEvent(entry.key)} $evStageName(${evStageRaw.toStringAsFixed(1)})$simStr$summaryStr';
                  }(),
              ];
            }(),
          ),
          const SizedBox(height: 10),
          _debugSection(
            context,
            AppLocalizations.of(context).gameDebugCharSection,
            () {
              final changedEntries = charStates.entries
                  .where((e) => scCharStates.containsKey(e.key))
                  .toList();
              if (changedEntries.isEmpty) return [l10n.gameDebugNoStateChanges];
              return [
                for (final entry in changedEntries)
                  () {
                    final cs = entry.value as Map? ?? {};
                    final emotion = cs['emotion'] as Map? ?? {};
                    final energy = cs['energy'] as Map? ?? {};
                    final impairment = cs['impairment'] as Map? ?? {};
                    final location = cs['location'] as Map?;
                    final emoStr = emotion.entries
                        .map((e) => '${e.key}:${e.value}')
                        .join('/');
                    final enStr = energy.entries
                        .map((e) => '${e.key}:${e.value}')
                        .join('/');
                    final impStr = impairment.entries
                        .map((e) => '${e.key}:${e.value}')
                        .join('/');
                    final locStr = location != null
                        ? [location['region'], location['place']]
                              .where(
                                (v) => v != null && v.toString().isNotEmpty,
                              )
                              .join(' > ')
                        : '';
                    final parts = [
                      if (emoStr.isNotEmpty) l10n.gameDebugParenLine(l10n.gameDebugEmotionLabel, emoStr),
                      if (enStr.isNotEmpty) l10n.gameDebugParenLine(l10n.gameDebugEnergyLabel, enStr),
                      if (impStr.isNotEmpty) l10n.gameDebugParenLine(l10n.gameDebugImpairmentLabel, impStr),
                      if (locStr.isNotEmpty) l10n.gameDebugParenLine(l10n.gameDebugLocationLabel, locStr),
                    ];
                    return '${resolveChar(entry.key, cs)}: ${parts.join(' / ')}';
                  }(),
              ];
            }(),
          ),
          const SizedBox(height: 10),
          _debugSection(context, l10n.gameDebugRelationshipsSection, () {
            final lines = <String>[];
            for (final charEntry in charStates.entries) {
              final cs = charEntry.value as Map? ?? {};
              final rels = cs['relationships'] as Map? ?? {};
              final charName = resolveChar(charEntry.key, cs);
              final csChange = scCharStates[charEntry.key] is Map
                  ? Map<String, dynamic>.from(
                      scCharStates[charEntry.key] as Map,
                    )
                  : <String, dynamic>{};
              final rawRelD = csChange['relationship_delta'];
              final relDeltaMap = rawRelD is List
                  ? {
                      for (final r in rawRelD)
                        if (r is Map && r['character_id'] != null)
                          r['character_id'] as String: r,
                    }
                  : rawRelD is Map
                  ? Map<String, dynamic>.from(rawRelD)
                  : <String, dynamic>{};
              for (final relEntry in rels.entries) {
                final delta = relDeltaMap[relEntry.key] is Map
                    ? Map<String, dynamic>.from(
                        relDeltaMap[relEntry.key] as Map,
                      )
                    : <String, dynamic>{};
                final hasChange = delta.entries.any(
                  (e) => (num.tryParse(e.value.toString()) ?? 0) != 0,
                );
                if (!hasChange) continue;
                final rv = relEntry.value as Map? ?? {};
                final parts = <String>[];
                final affection = rv['호의'] ?? rv['affection'];
                final hostility = rv['악의'] ?? rv['hostility'];
                final trust = rv['신뢰'] ?? rv['trust'];
                final fear = rv['두려움'] ?? rv['fear'];
                if (affection != null) parts.add('${l10n.ugcTriggerRelationAffection}$affection');
                if (hostility != null) parts.add('${l10n.ugcTriggerRelationHostility}$hostility');
                if (trust != null) parts.add('${l10n.ugcTriggerRelationTrust}$trust');
                if (fear != null) parts.add('${l10n.ugcTriggerRelationFear}$fear');
                if (parts.isNotEmpty) {
                  final targetName = resolveChar(relEntry.key);
                  lines.add('$charName→$targetName: ${parts.join(' ')}');
                }
              }
            }
            return lines.isEmpty ? [l10n.gameDebugNoRelationshipChanges] : lines;
          }()),
          const SizedBox(height: 10),
          _debugSection(
            context,
            AppLocalizations.of(context).gameDebugAudioSection,
            [
              () {
                final bgm = debugState['bgm_hint'] as Map?;
                if (bgm == null) return l10n.gameDebugBgmNone;
                final trackType = bgm['track_type'] ?? 'unknown';
                final url = bgm['url'] as String? ?? '';
                final shortUrl = url.length > 30
                    ? '...${url.substring(url.length - 30)}'
                    : url;
                final action = bgm['action'] ?? 'play';
                return l10n.gameDebugBgmLine('$trackType', shortUrl, '$action');
              }(),
              () {
                final sfx = (debugState['sfx_hints'] as List? ?? []);
                return l10n.gameDebugSfxLine(sfx.isEmpty ? l10n.none : sfx.join(", "));
              }(),
              () {
                final tts = (debugState['tts_configs'] as List? ?? []);
                if (tts.isEmpty) return l10n.gameDebugTtsNone;
                return tts
                    .map((t) {
                      final charId = t['character_id'] ?? '';
                      final vp = t['voice_profile'] as Map?;
                      if (vp == null) return l10n.gameDebugTtsDefault('$charId');
                      return '🗣 TTS: $charId tone=${vp['tone']} pitch=${vp['pitch']} speed=${vp['speed']}';
                    })
                    .join('\n');
              }(),
            ],
          ),
          const SizedBox(height: 10),
          _debugSection(context, l10n.gameDebugRawStateChangesSection, scLines),
          const SizedBox(height: 10),
          _debugSection(context, l10n.gameDebugStageChangesSection, saLines),
        ],
      ),
    );
  }

  Widget _debugSection(BuildContext context, String title, List<String> lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: context.colors.textSecondary,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.colors.textPrimary.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: context.colors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: lines
                .map(
                  (l) => Text(
                    l,
                    style: TextStyle(
                      color: context.colors.textTertiary,
                      fontSize: 12,
                      height: 1.6,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }
}
