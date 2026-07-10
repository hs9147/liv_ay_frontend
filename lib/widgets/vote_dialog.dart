import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/multi_instance.dart';

class VoteDialog extends StatelessWidget {
  final PartyVote vote;
  final String myUid;
  final void Function(String response) onRespond;

  const VoteDialog({
    super.key,
    required this.vote,
    required this.myUid,
    required this.onRespond,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isExpel = vote.type == VoteType.expel;
    final title = isExpel ? l10n.voteExpelTitle : l10n.voteJoinRequestTitle;
    final targetUid = vote.targetUid.substring(0, 8);
    final message = isExpel
        ? l10n.voteExpelMessage(targetUid)
        : l10n.voteJoinMessage(targetUid);

    final pending = vote.responses.values
        .where((r) => r == VoteResponseValue.pending)
        .length;
    final agree = vote.responses.values
        .where((r) => r == VoteResponseValue.agree)
        .length;
    final reject = vote.responses.values
        .where((r) => r == VoteResponseValue.reject)
        .length;

    final myResponse = vote.responses[myUid];
    final alreadyVoted =
        myResponse != null && myResponse != VoteResponseValue.pending;

    return Dialog(
      backgroundColor: context.colors.dialogBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(color: context.colors.textSecondary, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _VoteCount(
                  icon: Icons.check,
                  color: context.colors.success,
                  count: agree,
                ),
                const SizedBox(width: 16),
                _VoteCount(
                  icon: Icons.close,
                  color: context.colors.error,
                  count: reject,
                ),
                const SizedBox(width: 16),
                _VoteCount(
                  icon: Icons.hourglass_empty,
                  color: context.colors.textDisabled,
                  count: pending,
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (alreadyVoted)
              Text(
                l10n.voteCompletedLabel(_responseLabel(l10n, myResponse)),
                style: TextStyle(color: context.colors.textTertiary),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => onRespond('reject'),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: context.colors.error),
                        foregroundColor: context.colors.error,
                      ),
                      child: Text(l10n.voteReject),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => onRespond('agree'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.colors.accent,
                      ),
                      child: Text(l10n.voteAgree),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            if (!alreadyVoted)
              TextButton(
                onPressed: () => onRespond('abstain'),
                child: Text(
                  l10n.voteAbstain,
                  style: TextStyle(color: context.colors.textDisabled),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _responseLabel(AppLocalizations l10n, VoteResponseValue r) {
    return switch (r) {
      VoteResponseValue.agree => l10n.voteAgree,
      VoteResponseValue.reject => l10n.voteReject,
      VoteResponseValue.abstain => l10n.voteAbstain,
      VoteResponseValue.pending => l10n.votePending,
    };
  }
}

class _VoteCount extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int count;

  const _VoteCount({
    required this.icon,
    required this.color,
    required this.count,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(width: 4),
      Text('$count', style: TextStyle(color: color)),
    ],
  );
}
