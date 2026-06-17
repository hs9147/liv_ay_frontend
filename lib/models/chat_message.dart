import 'package:cloud_firestore/cloud_firestore.dart';

enum ChatType { party, dm, system }

class ChatMessage {
  final String messageId;
  final String senderUid;
  final String senderNickname;
  final String? senderCharacterName;
  final String content;
  final ChatType type;
  final String? partyId;
  final String? targetUid;
  final DateTime? sentAt;

  const ChatMessage({
    required this.messageId,
    required this.senderUid,
    required this.senderNickname,
    this.senderCharacterName,
    required this.content,
    required this.type,
    this.partyId,
    this.targetUid,
    this.sentAt,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawType = json['type'] as String? ?? 'party';
    final type = switch (rawType) {
      'dm' => ChatType.dm,
      'system' => ChatType.system,
      _ => ChatType.party,
    };
    final rawTime = json['sent_at'];
    DateTime? sentAt;
    if (rawTime is String) {
      sentAt = DateTime.tryParse(rawTime)?.toLocal();
    } else if (rawTime is Timestamp) {
      sentAt = rawTime.toDate().toLocal();
    }
    return ChatMessage(
      messageId: json['message_id'] as String? ?? '',
      senderUid: json['sender_uid'] as String? ?? '',
      senderNickname: json['sender_nickname'] as String? ?? '',
      senderCharacterName: json['sender_character_name'] as String?,
      content: json['content'] as String? ?? '',
      type: type,
      partyId: json['party_id'] as String?,
      targetUid: json['target_uid'] as String?,
      sentAt: sentAt,
    );
  }

  /// Firestore `messages` sub-collection 문서에서 직접 생성 (실시간 리스너용).
  /// `message_id` 필드가 없는 문서는 문서 ID로 대체한다.
  factory ChatMessage.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final msg = ChatMessage.fromJson(data);
    if (msg.messageId.isNotEmpty) return msg;
    return ChatMessage(
      messageId: doc.id,
      senderUid: msg.senderUid,
      senderNickname: msg.senderNickname,
      senderCharacterName: msg.senderCharacterName,
      content: msg.content,
      type: msg.type,
      partyId: msg.partyId,
      targetUid: msg.targetUid,
      sentAt: msg.sentAt,
    );
  }
}
