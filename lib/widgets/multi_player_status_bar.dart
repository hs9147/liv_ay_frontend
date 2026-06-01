import 'package:flutter/material.dart';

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
      color: Colors.black.withValues(alpha: 0.7),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          ...players.take(8).map((uid) => _buildAvatar(uid)),
          const Spacer(),
          Text(
            '$submitted/$total명 제출',
            style: TextStyle(
              color: submitted == total
                  ? Colors.greenAccent
                  : Colors.white54,
              fontSize: 11,
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.group,
            color: Colors.white38,
            size: 14,
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(String uid) {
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
                  ? Colors.purpleAccent.withValues(alpha: 0.4)
                  : Colors.white12,
              border: Border.all(
                color: isMe ? Colors.purpleAccent : Colors.white24,
                width: isMe ? 1.5 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ),
          if (hasSubmitted)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: Colors.greenAccent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check, size: 7, color: Colors.black),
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
                  color: Colors.black54,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24, width: 0.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
