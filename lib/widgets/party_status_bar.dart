import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/app_colors.dart';
import '../models/multi_instance.dart';

class PartyStatusBar extends StatelessWidget {
  final Party party;
  final MultiInstance room;
  final String myUid;
  /// character_id → 캐릭터 이미지 URL (아바타 채움용)
  final Map<String, String> characterImages;
  /// 파티원 아바타 롱프레스 시 호출 (추방 투표 발의용)
  final void Function(String memberUid)? onMemberLongPress;

  const PartyStatusBar({
    super.key,
    required this.party,
    required this.room,
    required this.myUid,
    this.characterImages = const {},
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
      color: context.colors.scaffoldBg,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          ...party.members.values
              .map((m) => _buildAvatar(context, m)),
          const Spacer(),
          if (showSubmitCount) ...[
            Text(
              '$submittedCount/$activeCount',
              style: TextStyle(
                color: submittedCount == activeCount
                    ? context.colors.success
                    : context.colors.textDisabled,
                fontSize: 11,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            '턴 ${party.turnCount}',
            style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(BuildContext context, PartyMember member) {
    final player = room.roomPlayers[member.uid];
    final name = player?.nickname.isNotEmpty == true
        ? player!.nickname.substring(0, 1).toUpperCase()
        : member.uid.substring(0, 1).toUpperCase();
    final isMe = member.uid == myUid;

    Color border = isMe ? context.colors.accent : Colors.transparent;
    Widget overlay = const SizedBox.shrink();

    switch (member.status) {
      case MemberStatus.solo:
        overlay = Positioned(
          right: 0,
          bottom: 0,
          child: Icon(Icons.person, color: context.colors.warning, size: 12),
        );
      case MemberStatus.aiControlled:
        overlay = Positioned(
          right: 0,
          bottom: 0,
          child: Icon(Icons.smart_toy, color: context.colors.info, size: 12),
        );
      case MemberStatus.left:
      case MemberStatus.expelled:
        border = context.colors.error;
      default:
        if (member.actionSubmitted) {
          overlay = Positioned(
            right: 0,
            bottom: 0,
            child: Icon(Icons.check_circle,
                color: context.colors.success, size: 12),
          );
        } else {
          overlay = Positioned(
            right: 0,
            bottom: 0,
            child: Icon(Icons.hourglass_empty,
                color: context.colors.textDisabled, size: 12),
          );
        }
    }

    final charImage =
        member.characterId != null ? characterImages[member.characterId] : null;
    final hasImage = charImage != null && charImage.isNotEmpty;

    final avatar = Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Stack(
        children: [
          Container(
            width: 36,
            height: 36,
            clipBehavior: hasImage ? Clip.antiAlias : Clip.none,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isMe ? context.colors.accentSurface : context.colors.divider,
              border: Border.all(color: border, width: 2),
            ),
            alignment: Alignment.center,
            child: hasImage
                ? CachedNetworkImage(
                    imageUrl: charImage,
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Text(
                      name,
                      style: TextStyle(
                          color: context.colors.textPrimary, fontSize: 13),
                    ),
                  )
                : Text(
                    name,
                    style: TextStyle(
                        color: context.colors.textPrimary, fontSize: 13),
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
