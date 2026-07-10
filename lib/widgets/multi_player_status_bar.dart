import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

/// 멀티플레이어 게임 중 상단에 표시되는 플레이어 제출 현황 바.
class MultiPlayerStatusBar extends StatelessWidget {
  final List<String> players;
  final List<String> actionQueue; // 이미 제출한 플레이어 uid
  final String myUid;

  const MultiPlayerStatusBar({
    super.key,
    required this.players,
    required this.actionQueue,
    required this.myUid,
  });

  @override
  Widget build(BuildContext context) {
    final submitted = actionQueue.length;
    final total = players.length;

    return Container(
      height: 40,
      color: context.colors.scaffoldBg.withValues(alpha: 0.7),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          ...players.take(8).map((uid) => _buildAvatar(context, uid)),
          const Spacer(),
          Text(
            AppLocalizations.of(context)
                .multiSubmittedCount(submitted.toString(), total.toString()),
            style: TextStyle(
              color: submitted == total
                  ? context.colors.success
                  : context.colors.textTertiary,
              fontSize: 11,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.group,
            color: context.colors.textDisabled,
            size: 14,
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(BuildContext context, String uid) {
    final isMe = uid == myUid;
    final hasSubmitted = actionQueue.contains(uid);
    final initial =
        uid.isNotEmpty ? uid.substring(0, 1).toUpperCase() : '?';

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isMe
                  ? context.colors.accent.withValues(alpha: 0.4)
                  : context.colors.divider,
              border: Border.all(
                color: isMe ? context.colors.accent : context.colors.border,
                width: isMe ? 1.5 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: TextStyle(color: context.colors.textPrimary, fontSize: 11),
            ),
          ),
          if (hasSubmitted)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: context.colors.success,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check, size: 7, color: context.colors.scaffoldBg),
              ),
            )
          else
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: context.colors.scaffoldBg,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.colors.border, width: 0.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
