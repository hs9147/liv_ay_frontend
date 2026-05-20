import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api_client.dart';
import '../models/multi_instance.dart';
import '../models/chat_message.dart';

class PartyChatPanel extends ConsumerStatefulWidget {
  final String instanceId;
  final String partyId;
  final MultiInstance room;
  final String myUid;

  const PartyChatPanel({
    super.key,
    required this.instanceId,
    required this.partyId,
    required this.room,
    required this.myUid,
  });

  @override
  ConsumerState<PartyChatPanel> createState() => _PartyChatPanelState();
}

class _PartyChatPanelState extends ConsumerState<PartyChatPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _msgController = TextEditingController();
  final _scrollController = ScrollController();
  String? _selectedDmUid;

  List<ChatMessage> _partyMessages = [];
  List<ChatMessage> _dmMessages = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadPartyMessages();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadPartyMessages() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final msgs = await apiClient.getPartyChat(
        widget.instanceId,
        widget.partyId,
      );
      setState(() {
        _partyMessages =
            msgs.map((m) => ChatMessage.fromJson(m as Map<String, dynamic>)).toList();
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadDmMessages(String targetUid) async {
    setState(() => _loading = true);
    try {
      final msgs = await apiClient.getDm(widget.instanceId, targetUid);
      setState(() {
        _dmMessages =
            msgs.map((m) => ChatMessage.fromJson(m as Map<String, dynamic>)).toList();
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _sendPartyMessage() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    try {
      final msg = await apiClient.sendPartyChat(
        widget.instanceId,
        widget.partyId,
        text,
      );
      setState(() {
        _partyMessages.add(ChatMessage.fromJson(msg));
      });
      _scrollToBottom();
    } catch (_) {}
  }

  Future<void> _sendDm() async {
    final target = _selectedDmUid;
    if (target == null) return;
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    try {
      final msg = await apiClient.sendDm(widget.instanceId, target, text);
      setState(() {
        _dmMessages.add(ChatMessage.fromJson(msg));
      });
      _scrollToBottom();
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF12122A),
        border: Border(left: BorderSide(color: Colors.white12)),
      ),
      child: Column(
        children: [
          TabBar(
            controller: _tabController,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white38,
            indicatorColor: const Color(0xFF7B2FBE),
            tabs: const [
              Tab(text: '파티 채팅'),
              Tab(text: '1:1 DM'),
            ],
            onTap: (i) {
              if (i == 0) _loadPartyMessages();
            },
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildPartyChat(),
                _buildDmView(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPartyChat() => Column(
    children: [
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(8),
                itemCount: _partyMessages.length,
                itemBuilder: (_, i) =>
                    _buildMessage(_partyMessages[i]),
              ),
      ),
      _buildInput(_sendPartyMessage),
    ],
  );

  Widget _buildDmView() {
    if (_selectedDmUid == null) {
      // 대화 상대 선택
      final others = widget.room.roomPlayers.values
          .where((p) => p.uid != widget.myUid)
          .toList();
      return ListView(
        children: others
            .map(
              (p) => ListTile(
                title: Text(
                  p.nickname.isNotEmpty ? p.nickname : p.uid.substring(0, 8),
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () {
                  setState(() => _selectedDmUid = p.uid);
                  _loadDmMessages(p.uid);
                },
              ),
            )
            .toList(),
      );
    }

    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.arrow_back, color: Colors.white),
          title: Text(
            widget.room.roomPlayers[_selectedDmUid]?.nickname ?? _selectedDmUid!,
            style: const TextStyle(color: Colors.white),
          ),
          onTap: () => setState(() => _selectedDmUid = null),
        ),
        const Divider(color: Colors.white12, height: 1),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(8),
                  itemCount: _dmMessages.length,
                  itemBuilder: (_, i) =>
                      _buildMessage(_dmMessages[i]),
                ),
        ),
        _buildInput(_sendDm),
      ],
    );
  }

  Widget _buildMessage(ChatMessage msg) {
    final isMe = msg.senderUid == widget.myUid;
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.6,
        ),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFF3A1F6B) : Colors.white12,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Text(
                msg.senderNickname,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
            Text(
              msg.content,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInput(VoidCallback onSend) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: Colors.white12)),
    ),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _msgController,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: '메시지 입력...',
              hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
              filled: true,
              fillColor: Colors.white10,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onSubmitted: (_) => onSend(),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.send, color: Color(0xFF7B2FBE)),
          onPressed: onSend,
        ),
      ],
    ),
  );
}
