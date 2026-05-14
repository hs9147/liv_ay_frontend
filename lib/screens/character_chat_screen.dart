import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';

/// 해금된 캐릭터와 1:1 대화 화면
/// - 게임 진행 중 unlocked_characters 에 등록된 캐릭터만 진입 가능
/// - 백엔드: POST /game/chat/{character_id}
/// - 응답: {character_id, reply, character_mood}
class CharacterChatScreen extends StatefulWidget {
  final String contentId;
  final String characterId;
  final String? characterName;

  const CharacterChatScreen({
    super.key,
    required this.contentId,
    required this.characterId,
    this.characterName,
  });

  @override
  State<CharacterChatScreen> createState() => _CharacterChatScreenState();
}

class _CharacterChatScreenState extends State<CharacterChatScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isLoading = false;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _isLoading) return;

    setState(() {
      _messages.add(_ChatMessage(text: text, isMine: true));
      _isLoading = true;
    });
    _inputCtrl.clear();
    _scrollToBottom();

    try {
      final res = await apiClient.chatWithCharacter(
        widget.characterId,
        widget.contentId,
        text,
      );
      final reply = res['reply'] as String? ?? '';
      final mood = res['character_mood'] as String? ?? 'neutral';

      if (mounted) {
        setState(() {
          _messages.add(_ChatMessage(text: reply, isMine: false, mood: mood));
        });
        _scrollToBottom();
      }
    } on DioException catch (e) {
      String msg = '캐릭터가 응답하지 않습니다.';
      int? code;
      if (e.error is ApiException) {
        final apiErr = e.error as ApiException;
        msg = apiErr.message;
        code = apiErr.statusCode;
      }
      if (mounted) {
        if (code == 403) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('아직 해금되지 않은 캐릭터입니다.')),
          );
          Navigator.pop(context);
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final displayName = widget.characterName ?? widget.characterId;
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(displayName,
            style: const TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        '대화를 시작해 보세요.\n게임 진행에는 영향을 주지 않습니다.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white38, fontSize: 13),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (ctx, i) => _buildBubble(_messages[i]),
                  ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.purpleAccent),
                  ),
                  SizedBox(width: 8),
                  Text('생각 중...',
                      style: TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
            ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildBubble(_ChatMessage msg) {
    final isMine = msg.isMine;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        decoration: BoxDecoration(
          color: isMine
              ? Colors.purpleAccent.withValues(alpha: 0.6)
              : const Color(0xFF1E1E2C),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(12),
            topRight: const Radius.circular(12),
            bottomLeft: Radius.circular(isMine ? 12 : 2),
            bottomRight: Radius.circular(isMine ? 2 : 12),
          ),
          border: isMine
              ? null
              : Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              msg.text,
              style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
            ),
            if (!isMine && msg.mood != null && msg.mood != 'neutral')
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '(${_moodLabel(msg.mood!)})',
                  style: const TextStyle(
                      color: Colors.white38, fontSize: 11, fontStyle: FontStyle.italic),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _inputCtrl,
              enabled: !_isLoading,
              maxLength: 200,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: '메시지 입력 (최대 200자)',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                counterText: '',
                filled: true,
                fillColor: Colors.white10,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (_) => _sendMessage(),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: _isLoading
                  ? Colors.white10
                  : Colors.purpleAccent.withValues(alpha: 0.4),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(Icons.send,
                  color: _isLoading ? Colors.white24 : Colors.purpleAccent),
              onPressed: _isLoading ? null : _sendMessage,
            ),
          ),
        ],
      ),
    );
  }

  String _moodLabel(String mood) {
    switch (mood) {
      case 'angry':
        return '화남';
      case 'sad':
      case 'gloomy':
        return '슬픔';
      case 'happy':
        return '기쁨';
      case 'surprised':
        return '놀람';
      case 'shy':
        return '수줍음';
      case 'suspicious':
        return '의심';
      default:
        return mood;
    }
  }
}

class _ChatMessage {
  final String text;
  final bool isMine;
  final String? mood;

  _ChatMessage({required this.text, required this.isMine, this.mood});
}
