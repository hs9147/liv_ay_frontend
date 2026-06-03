import 'package:flutter/material.dart';
import '../models/multi_instance.dart';

class PartyStatusBar extends StatelessWidget {
  final Party party;
  final MultiInstance room;
  final String myUid;
  /// 파티원 아바타 롱프레스 시 호출 (추방 투표 발의용)
  final void Function(String memberUid)? onMemberLongPress;

  const PartyStatusBar({
    super.key,
    required this.party,
    required this.room,
    required this.myUid,
    this.onMemberLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final activeCount = party.activeMembers.length;
    final submittedCount =
        party.activeMembers.where((m) => m.actionSubmitted).length;
    final showSubmitCount = activeCount > 1;

    return Container(
      height: 52,
      color: const Color(0xFF12122A),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          ...party.members.values
              .map((m) => _buildAvatar(m)),
          const Spacer(),
          if (showSubmitCount) ...[
            Text(
              '$submittedCount/$activeCount',
              style: TextStyle(
                color: submittedCount == activeCount
                    ? Colors.greenAccent
                    : Colors.white38,
                fontSize: 11,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            '턴 ${party.turnCount}',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(PartyMember member) {
    final player = room.roomPlayers[member.uid];
    final name = player?.nickname.isNotEmpty == true
        ? player!.nickname.substring(0, 1).toUpperCase()
        : member.uid.substring(0, 1).toUpperCase();
    final isMe = member.uid == myUid;

    Color border = isMe ? const Color(0xFF7B2FBE) : Colors.transparent;
    Widget overlay = const SizedBox.shrink();

    switch (member.status) {
      case MemberStatus.solo:
        overlay = const Positioned(
          right: 0,
          bottom: 0,
          child: Icon(Icons.person, color: Colors.orangeAccent, size: 12),
        );
      case MemberStatus.aiControlled:
        overlay = const Positioned(
          right: 0,
          bottom: 0,
          child: Icon(Icons.smart_toy, color: Colors.blueAccent, size: 12),
        );
      case MemberStatus.left:
      case MemberStatus.expelled:
        border = Colors.red;
      default:
        if (member.actionSubmitted) {
          overlay = const Positioned(
            right: 0,
            bottom: 0,
            child: Icon(Icons.check_circle,
                color: Colors.greenAccent, size: 12),
          );
        } else {
          overlay = const Positioned(
            right: 0,
            bottom: 0,
            child: Icon(Icons.hourglass_empty,
                color: Colors.white38, size: 12),
          );
        }
    }

    final avatar = Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isMe ? const Color(0xFF3A1F6B) : Colors.white12,
              border: Border.all(color: border, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              name,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
          overlay,
        ],
      ),
    );

    if (onMemberLongPress != null && !isMe) {
      return GestureDetector(
        onLongPress: () => onMemberLongPress!(member.uid),
        child: avatar,
      );
    }
    return avatar;
  }
}
