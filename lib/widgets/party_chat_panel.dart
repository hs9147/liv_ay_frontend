import 'dart:async';
import 'dart:developer' as dev;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../models/multi_instance.dart';
import '../models/chat_message.dart';
import '../providers/user_provider.dart';
import 'fullscreen_media_overlay.dart';

class PartyChatPanel extends ConsumerStatefulWidget {
  final String instanceId;
  final String partyId;
  final MultiInstance room;
  final String myUid;

  /// Called whenever new messages arrive (party or DM) — used for FAB badge.
  final VoidCallback? onNewMessage;
  final List<Map<String, dynamic>> sessionMedia;

  const PartyChatPanel({
    super.key,
    required this.instanceId,
    required this.partyId,
    required this.room,
    required this.myUid,
    this.onNewMessage,
    this.sessionMedia = const [],
  });

  @override
  ConsumerState<PartyChatPanel> createState() => _PartyChatPanelState();
}

class _PartyChatPanelState extends ConsumerState<PartyChatPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _msgController = TextEditingController();
  final _scrollController = ScrollController();

  // ── Party chat state ─────────────────────────────
  final List<ChatMessage> _partyMsgs = [];
  final Set<String> _seenParty = {};
  bool _loadingParty = false;
  bool _hasMoreParty = false;
  String? _oldestPartyId;

  // ── DM state ─────────────────────────────────────
  String? _selectedDmUid;
  final List<ChatMessage> _dmMsgs = [];
  final Set<String> _seenDm = {};
  bool _loadingDm = false;
  // DM 목록 미리보기: 상대 uid → 가장 최근 메시지
  Map<String, ChatMessage> _lastDmByPeer = {};

  // ── Unread ───────────────────────────────────────
  int _unreadDm = 0;

  // ── Pending (optimistic) ────────────────────────
  final Set<String> _pendingIds = {};

  // ── Party media gallery ─────────────────────────
  List<Map<String, dynamic>> _partyMedia = [];
  bool _loadingMedia = false;
  int _mediaSubTab = 0; // 0 = session, 1 = party shared

  // ── Firestore 실시간 리스너 ─────────────────────────
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _partyChatSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dmSub1;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dmSub2;
  // 아직 대화를 열지 않은 상대의 DM도 실시간으로 감지하기 위한 전체 수신함 리스너
  // (target_uid == 나). 열어둔 대화 표시용 _dmSub1/_dmSub2와는 별개.
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _dmInboxSub;
  final Set<String> _seenDmInbox = {};
  // 최초 스냅샷(과거 이력 일괄 전달)은 라이브 알림 대상에서 제외하기 위한 플래그
  bool _partyChatReady = false;
  bool _dmInboxReady = false;
  // 플레이 중 실시간으로 이미 본 메시지는 읽음 시각을 서버에 반영 — 매 메시지마다
  // 호출하지 않도록 짧게 디바운스한다.
  Timer? _partyReadDebounce;
  Timer? _dmReadDebounce;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabChanged);
    _loadPartyInitial();
    _subscribePartyChat();
    _subscribeDmInbox();
    _loadDmPreviews();
  }

  @override
  void dispose() {
    _partyChatSub?.cancel();
    _dmSub1?.cancel();
    _dmSub2?.cancel();
    _dmInboxSub?.cancel();
    _partyReadDebounce?.cancel();
    _dmReadDebounce?.cancel();
    _tabController.dispose();
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _showLiveMessageSnackBar(String senderNickname, String content) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$senderNickname: $content',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _scheduleMarkRead(String channel) {
    void call() {
      apiClient.markMessagesRead(widget.instanceId, channel).catchError((e) {
        dev.log('PartyChatPanel: mark read ($channel) failed: $e');
      });
    }

    if (channel == 'party') {
      _partyReadDebounce?.cancel();
      _partyReadDebounce = Timer(const Duration(milliseconds: 1500), call);
    } else {
      _dmReadDebounce?.cancel();
      _dmReadDebounce = Timer(const Duration(milliseconds: 1500), call);
    }
  }

  void _onTabChanged() {
    if (!mounted) return;
    if (_tabController.index == 1) {
      if (_unreadDm > 0) setState(() => _unreadDm = 0);
      _loadDmPreviews();
    }
    if (_tabController.index == 2 &&
        _mediaSubTab == 1 &&
        _partyMedia.isEmpty &&
        !_loadingMedia) {
      _loadPartyMedia();
    }
  }

  CollectionReference<Map<String, dynamic>> get _messagesCollection =>
      FirebaseFirestore.instance
          .collection('multiInstances')
          .doc(widget.instanceId)
          .collection('messages');

  void _subscribePartyChat() {
    _partyChatSub?.cancel();
    _partyChatSub = _messagesCollection
        .where('type', isEqualTo: 'party')
        .where('party_id', isEqualTo: widget.partyId)
        .orderBy('sent_at')
        .limitToLast(100)
        .snapshots()
        .listen(
          _onPartySnapshot,
          onError: (e) {
            dev.log('PartyChatPanel: Firestore party listener error: $e');
          },
        );
  }

  void _onPartySnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted) return;
    var added = false;
    final liveFromOthers = <ChatMessage>[];
    for (final change in snapshot.docChanges) {
      if (change.type != DocumentChangeType.added) continue;
      final m = ChatMessage.fromFirestore(change.doc);
      if (_seenParty.add(m.messageId)) {
        _partyMsgs.add(m);
        added = true;
        if (_partyChatReady && m.senderUid != widget.myUid) {
          liveFromOthers.add(m);
        }
      }
    }
    _partyChatReady = true;
    if (liveFromOthers.isNotEmpty) {
      for (final m in liveFromOthers) {
        _showLiveMessageSnackBar(m.senderNickname, m.content);
      }
      _scheduleMarkRead('party');
    }
    if (!added) return;
    setState(_sortParty);
    if (_partyMsgs.isNotEmpty) _oldestPartyId = _partyMsgs.first.messageId;
    widget.onNewMessage?.call();
    _scrollToBottom();
  }

  void _subscribeDmInbox() {
    _dmInboxSub = _messagesCollection
        .where('type', isEqualTo: 'dm')
        .where('target_uid', isEqualTo: widget.myUid)
        .snapshots()
        .listen(
          _onDmInboxSnapshot,
          onError: (e) {
            dev.log('PartyChatPanel: Firestore DM inbox listener error: $e');
          },
        );
  }

  /// 아직 대화를 열지 않은 상대의 DM도 실시간으로 감지하기 위한 전체 수신함
  /// 리스너 콜백. 목록 표시는 _onDmSnapshot(열어둔 대화)이 맡고, 여기서는
  /// 라이브 스낵바 + 읽음 처리만 담당한다.
  void _onDmInboxSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted) return;
    final liveMsgs = <ChatMessage>[];
    for (final change in snapshot.docChanges) {
      if (change.type != DocumentChangeType.added) continue;
      final m = ChatMessage.fromFirestore(change.doc);
      if (_seenDmInbox.add(m.messageId) && _dmInboxReady) {
        liveMsgs.add(m);
      }
    }
    _dmInboxReady = true;
    if (liveMsgs.isEmpty) return;
    widget.onNewMessage?.call();
    for (final m in liveMsgs) {
      _showLiveMessageSnackBar(m.senderNickname, m.content);
    }
    _scheduleMarkRead('dm');
  }

  Future<void> _loadPartyMedia() async {
    if (_loadingMedia) return;
    setState(() => _loadingMedia = true);
    try {
      final raw = await apiClient.getPartyMedia(
        widget.instanceId,
        widget.partyId,
      );
      if (!mounted) return;
      setState(() {
        _partyMedia = raw.cast<Map<String, dynamic>>();
      });
    } catch (e) {
      dev.log('PartyChatPanel: load party media error: $e');
    } finally {
      if (mounted) setState(() => _loadingMedia = false);
    }
  }

  void _subscribeDm(String targetUid) {
    _cancelDmSubs();
    // orderBy 미사용: 등식 필터만으로 복합 인덱스 없이 실시간 수신, 정렬은 _sortDm으로 메모리에서 처리
    _dmSub1 = _messagesCollection
        .where('type', isEqualTo: 'dm')
        .where('sender_uid', isEqualTo: widget.myUid)
        .where('target_uid', isEqualTo: targetUid)
        .snapshots()
        .listen(
          (s) => _onDmSnapshot(s, targetUid),
          onError: (e) {
            dev.log('PartyChatPanel: Firestore DM listener error: $e');
          },
        );
    _dmSub2 = _messagesCollection
        .where('type', isEqualTo: 'dm')
        .where('sender_uid', isEqualTo: targetUid)
        .where('target_uid', isEqualTo: widget.myUid)
        .snapshots()
        .listen(
          (s) => _onDmSnapshot(s, targetUid),
          onError: (e) {
            dev.log('PartyChatPanel: Firestore DM listener error: $e');
          },
        );
  }

  void _onDmSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String targetUid,
  ) {
    if (!mounted || _selectedDmUid != targetUid) return;
    var added = false;
    var newFromOther = 0;
    for (final change in snapshot.docChanges) {
      if (change.type != DocumentChangeType.added) continue;
      final m = ChatMessage.fromFirestore(change.doc);
      if (_seenDm.add(m.messageId)) {
        _dmMsgs.add(m);
        added = true;
        if (m.senderUid != widget.myUid) newFromOther++;
      }
    }
    if (!added) return;
    setState(() {
      _sortDm();
      if (_dmMsgs.isNotEmpty) _lastDmByPeer[targetUid] = _dmMsgs.last;
      if (_tabController.index != 1 && newFromOther > 0) {
        _unreadDm += newFromOther;
      }
    });
    widget.onNewMessage?.call();
    _scrollToBottom();
  }

  void _cancelDmSubs() {
    _dmSub1?.cancel();
    _dmSub1 = null;
    _dmSub2?.cancel();
    _dmSub2 = null;
  }

  /// DM 목록에 표시할 상대별 최근 메시지 로드 (등식 필터만 사용 → 복합 인덱스 불필요)
  Future<void> _loadDmPreviews() async {
    try {
      final snap = await _messagesCollection
          .where('type', isEqualTo: 'dm')
          .where(
            Filter.or(
              Filter('sender_uid', isEqualTo: widget.myUid),
              Filter('target_uid', isEqualTo: widget.myUid),
            ),
          )
          .get();
      final Map<String, ChatMessage> last = {};
      for (final doc in snap.docs) {
        final m = ChatMessage.fromFirestore(doc);
        final peer = m.senderUid == widget.myUid ? m.targetUid : m.senderUid;
        if (peer == null || peer.isEmpty) continue;
        final existing = last[peer];
        if (existing == null ||
            (m.sentAt ?? DateTime(0)).isAfter(existing.sentAt ?? DateTime(0))) {
          last[peer] = m;
        }
      }
      if (mounted) setState(() => _lastDmByPeer = last);
    } catch (e) {
      dev.log('PartyChatPanel: load DM previews error: $e');
    }
  }

  Future<void> _loadPartyInitial() async {
    if (_loadingParty) return;
    setState(() => _loadingParty = true);
    try {
      final raw = await apiClient.getPartyChat(
        widget.instanceId,
        widget.partyId,
      );
      final list = _parseMsgs(raw);
      setState(() {
        _addPartyMsgs(list);
        _hasMoreParty = list.length >= 50;
        _loadingParty = false;
      });
      _scrollToBottom();
    } catch (e) {
      dev.log('PartyChatPanel: loadParty error: $e');
      if (mounted) setState(() => _loadingParty = false);
    }
  }

  Future<void> _loadOlderParty() async {
    final before = _oldestPartyId;
    if (before == null || _loadingParty) return;
    setState(() => _loadingParty = true);
    try {
      final raw = await apiClient.getPartyChat(
        widget.instanceId,
        widget.partyId,
        beforeId: before,
        limit: 30,
      );
      final list = _parseMsgs(raw);
      setState(() {
        _addPartyMsgs(list);
        _hasMoreParty = list.length >= 30;
        _loadingParty = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingParty = false);
    }
  }

  Future<void> _loadDm(String targetUid) async {
    setState(() {
      _dmMsgs.clear();
      _seenDm.clear();
      _loadingDm = true;
      _unreadDm = 0;
    });
    try {
      final raw = await apiClient.getDm(widget.instanceId, targetUid);
      final list = _parseMsgs(raw);
      setState(() {
        _addDmMsgs(list);
        _loadingDm = false;
      });
      _scrollToBottom();
    } catch (e) {
      dev.log('PartyChatPanel: loadDm error: $e');
      if (mounted) setState(() => _loadingDm = false);
    }
    _subscribeDm(targetUid);
  }

  Future<void> _sendParty() async {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    final tempId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    final player = widget.room.roomPlayers[widget.myUid];
    final pending = ChatMessage(
      messageId: tempId,
      senderUid: widget.myUid,
      senderNickname: player?.nickname ?? '',
      content: text,
      type: ChatType.party,
      partyId: widget.partyId,
      sentAt: DateTime.now(),
    );
    setState(() {
      _pendingIds.add(tempId);
      _seenParty.add(tempId);
      _partyMsgs.add(pending);
    });
    _scrollToBottom();
    try {
      final msg = await apiClient.sendPartyChat(
        widget.instanceId,
        widget.partyId,
        text,
      );
      if (mounted) {
        final m = ChatMessage.fromJson(msg);
        setState(() {
          _pendingIds.remove(tempId);
          _seenParty.remove(tempId);
          _partyMsgs.removeWhere((e) => e.messageId == tempId);
          if (_seenParty.add(m.messageId)) {
            _partyMsgs.add(m);
            _sortParty();
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _pendingIds.remove(tempId);
          _partyMsgs.removeWhere((e) => e.messageId == tempId);
          _seenParty.remove(tempId);
        });
      }
    }
  }

  Future<void> _sendDm() async {
    final target = _selectedDmUid;
    if (target == null) return;
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    _msgController.clear();
    final tempId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    final player = widget.room.roomPlayers[widget.myUid];
    final pending = ChatMessage(
      messageId: tempId,
      senderUid: widget.myUid,
      senderNickname: player?.nickname ?? '',
      content: text,
      type: ChatType.dm,
      targetUid: target,
      sentAt: DateTime.now(),
    );
    setState(() {
      _pendingIds.add(tempId);
      _seenDm.add(tempId);
      _dmMsgs.add(pending);
    });
    _scrollToBottom();
    try {
      final msg = await apiClient.sendDm(widget.instanceId, target, text);
      if (mounted) {
        final m = ChatMessage.fromJson(msg);
        setState(() {
          _pendingIds.remove(tempId);
          _seenDm.remove(tempId);
          _dmMsgs.removeWhere((e) => e.messageId == tempId);
          if (_seenDm.add(m.messageId)) {
            _dmMsgs.add(m);
            _sortDm();
          }
          _lastDmByPeer[target] = m;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _pendingIds.remove(tempId);
          _dmMsgs.removeWhere((e) => e.messageId == tempId);
          _seenDm.remove(tempId);
        });
      }
    }
  }

  List<ChatMessage> _parseMsgs(List<dynamic> raw) =>
      raw.map((m) => ChatMessage.fromJson(m as Map<String, dynamic>)).toList();

  void _addPartyMsgs(List<ChatMessage> list) {
    for (final m in list) {
      if (_seenParty.add(m.messageId)) _partyMsgs.add(m);
    }
    _sortParty();
    if (_partyMsgs.isNotEmpty) _oldestPartyId = _partyMsgs.first.messageId;
  }

  void _addDmMsgs(List<ChatMessage> list) {
    for (final m in list) {
      if (_seenDm.add(m.messageId)) _dmMsgs.add(m);
    }
    _sortDm();
  }

  void _sortParty() => _partyMsgs.sort(
    (a, b) => (a.sentAt ?? DateTime(0)).compareTo(b.sentAt ?? DateTime(0)),
  );

  void _sortDm() => _dmMsgs.sort(
    (a, b) => (a.sentAt ?? DateTime(0)).compareTo(b.sentAt ?? DateTime(0)),
  );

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

  String _fmtTime(DateTime? dt) {
    if (dt == null) return '';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.scaffoldBg,
        border: Border(left: BorderSide(color: context.colors.divider)),
      ),
      child: Column(
        children: [
          _buildTabBar(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildPartyChat(),
                _buildDmView(),
                _buildMediaGallery(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return TabBar(
      controller: _tabController,
      labelColor: context.colors.textPrimary,
      unselectedLabelColor: context.colors.textDisabled,
      indicatorColor: context.colors.accent,
      tabs: [
        Tab(text: AppLocalizations.of(context).partyChatTabLabel),
        Tab(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('1:1 DM'),
              if (_unreadDm > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: context.colors.error,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$_unreadDm',
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const Tab(icon: Icon(Icons.photo_library_outlined, size: 18)),
      ],
    );
  }

  Widget _buildMemberList() {
    final party = widget.room.parties[widget.partyId];
    if (party == null) return const SizedBox.shrink();
    final members = party.activeMembers;
    if (members.isEmpty) return const SizedBox.shrink();

    final isRandom = widget.room.characterSelection == 'random';
    final labels = members.map((m) {
      final nick =
          widget.room.roomPlayers[m.uid]?.nickname ?? m.uid.substring(0, 8);
      if (isRandom) {
        return '$nick(${AppLocalizations.of(context).multiLobbyRandomCharLabel})';
      }
      final hasCharName = m.characterName != null && m.characterName!.isNotEmpty;
      final isMe = m.uid == widget.myUid;
      if ((widget.room.characterSelectionPublic || isMe) && hasCharName) {
        // 닉네임 공개거나 본인 자신: 캐릭터 이름(닉네임)
        return '${m.characterName}($nick)';
      }
      if (hasCharName) {
        // 닉네임 비공개(타인): 캐릭터 이름만 표시
        return m.characterName!;
      }
      return nick;
    }).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.colors.divider)),
      ),
      child: Text(
        labels.join(', '),
        style: TextStyle(color: context.colors.textTertiary, fontSize: 11),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildPartyChat() {
    return Column(
      children: [
        _buildMemberList(),
        Expanded(
          child: _loadingParty && _partyMsgs.isEmpty
              ? Center(
                  child: CircularProgressIndicator(
                    color: context.colors.textDisabled,
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  itemCount: _partyMsgs.length + (_hasMoreParty ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (_hasMoreParty && i == 0) {
                      return _buildLoadMoreButton();
                    }
                    final msgIndex = _hasMoreParty ? i - 1 : i;
                    return _buildBubble(_partyMsgs[msgIndex]);
                  },
                ),
        ),
        _buildInput(_sendParty),
      ],
    );
  }

  Widget _buildLoadMoreButton() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: _loadingParty
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.colors.textDisabled,
                ),
              )
            : TextButton(
                onPressed: _loadOlderParty,
                child: Text(
                  AppLocalizations.of(context).partyChatLoadOlderMessages,
                  style: TextStyle(
                    color: context.colors.textDisabled,
                    fontSize: 12,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildDmView() {
    if (_selectedDmUid == null) return _buildDmPicker();

    return Column(
      children: [
        _buildDmHeader(),
        Divider(color: context.colors.divider, height: 1),
        Expanded(
          child: _loadingDm
              ? Center(
                  child: CircularProgressIndicator(
                    color: context.colors.textDisabled,
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  itemCount: _dmMsgs.length,
                  itemBuilder: (_, i) => _buildBubble(_dmMsgs[i]),
                ),
        ),
        _buildInput(_sendDm),
      ],
    );
  }

  Widget _buildDmPicker() {
    final others = widget.room.roomPlayers.values
        .where((p) => p.uid != widget.myUid)
        .toList();

    if (others.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context).partyChatNoOtherPlayers,
          style: TextStyle(color: context.colors.textDisabled, fontSize: 13),
        ),
      );
    }

    // 최근 메시지가 있는 상대를 위로 정렬
    others.sort((a, b) {
      final ta = _lastDmByPeer[a.uid]?.sentAt ?? DateTime(0);
      final tb = _lastDmByPeer[b.uid]?.sentAt ?? DateTime(0);
      return tb.compareTo(ta);
    });

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: others.map((p) {
        final nick = p.nickname.isNotEmpty ? p.nickname : p.uid.substring(0, 8);

        // 캐릭터 이름 조회
        String displayName = nick;
        final partyId = p.partyId;
        if (partyId != null) {
          final party = widget.room.parties[partyId];
          final member = party?.members[p.uid];
          final charName = member?.characterName;
          if (charName != null && charName.isNotEmpty) {
            if (widget.room.characterSelectionPublic) {
              // 닉네임 공개: 캐릭터 이름(닉네임)
              displayName = '$charName($nick)';
            } else {
              // 닉네임 비공개: 캐릭터 이름만 표시
              displayName = charName;
            }
          }
        }

        final partyLabel = _partyLabelFor(p.uid);
        final last = _lastDmByPeer[p.uid];
        final preview = last == null
            ? null
            : '${last.senderUid == widget.myUid ? "${AppLocalizations.of(context).sessionMeBadge}: " : ''}${last.content}';
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: context.colors.divider,
            child: Text(
              nick.substring(0, 1).toUpperCase(),
              style: TextStyle(color: context.colors.textPrimary, fontSize: 13),
            ),
          ),
          title: Text(
            displayName,
            style: TextStyle(color: context.colors.textPrimary),
          ),
          subtitle: preview != null
              ? Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.colors.textTertiary,
                    fontSize: 12,
                  ),
                )
              : (partyLabel.isNotEmpty
                    ? Text(
                        partyLabel,
                        style: TextStyle(
                          color: context.colors.textDisabled,
                          fontSize: 11,
                        ),
                      )
                    : null),
          trailing: last?.sentAt != null
              ? Text(
                  _fmtTime(last!.sentAt),
                  style: TextStyle(
                    color: context.colors.textDisabled,
                    fontSize: 10,
                  ),
                )
              : null,
          onTap: () {
            setState(() => _selectedDmUid = p.uid);
            _loadDm(p.uid);
          },
        );
      }).toList(),
    );
  }

  Widget _buildDmHeader() {
    final uid = _selectedDmUid!;
    final player = widget.room.roomPlayers[uid];
    final nick = player?.nickname.isNotEmpty == true
        ? player!.nickname
        : uid.substring(0, 8);

    // 캐릭터 이름 조회
    String displayName = nick;
    final partyId = player?.partyId;
    if (partyId != null) {
      final party = widget.room.parties[partyId];
      final member = party?.members[uid];
      final charName = member?.characterName;
      if (charName != null && charName.isNotEmpty) {
        if (widget.room.characterSelectionPublic) {
          // 닉네임 공개: 캐릭터 이름(닉네임)
          displayName = '$charName($nick)';
        } else {
          // 닉네임 비공개: 캐릭터 이름만 표시
          displayName = charName;
        }
      }
    }

    return ListTile(
      dense: true,
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back,
          color: context.colors.textPrimary,
          size: 20,
        ),
        onPressed: () {
          _cancelDmSubs();
          setState(() {
            _selectedDmUid = null;
            _dmMsgs.clear();
            _seenDm.clear();
          });
          _loadDmPreviews();
        },
      ),
      title: Text(
        displayName,
        style: TextStyle(color: context.colors.textPrimary, fontSize: 14),
      ),
      subtitle: Text(
        _partyLabelFor(uid),
        style: TextStyle(color: context.colors.textDisabled, fontSize: 11),
      ),
    );
  }

  String _partyLabelFor(String uid) {
    final partyId = widget.room.roomPlayers[uid]?.partyId;
    if (partyId == null) return '';
    final party = widget.room.parties[partyId];
    if (party == null) return '';
    final firstNick = party.members.values
        .where((m) => m.isActive)
        .map((m) => widget.room.roomPlayers[m.uid]?.nickname ?? '')
        .where((n) => n.isNotEmpty)
        .firstOrNull;
    return firstNick != null
        ? AppLocalizations.of(context).partyChatPartyLabelWithNick(firstNick)
        : AppLocalizations.of(context).partyChatPartyLabel;
  }

  String _displayName(ChatMessage msg) {
    final nick = msg.senderNickname;
    final charName = msg.senderCharacterName;
    final hasCharName = charName != null && charName.isNotEmpty;
    if (widget.room.characterSelectionPublic && hasCharName) {
      // 닉네임 공개: 캐릭터 이름(닉네임)
      return '$charName($nick)';
    }
    if (hasCharName) {
      // 닉네임 비공개: 캐릭터 이름만 표시
      return charName;
    }
    return nick;
  }

  Widget _buildBubble(ChatMessage msg) {
    final isMe = msg.senderUid == widget.myUid;
    // 차단한 사용자의 메시지는 표시하지 않는다
    if (!isMe &&
        ref.watch(userProvider).blockedUids.contains(msg.senderUid)) {
      return const SizedBox.shrink();
    }
    final isPending = _pendingIds.contains(msg.messageId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (!isMe)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 2),
              child: Text(
                _displayName(msg),
                style: TextStyle(
                  color: context.colors.textTertiary,
                  fontSize: 11,
                ),
              ),
            ),
          Row(
            mainAxisAlignment: isMe
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (isMe)
                Padding(
                  padding: const EdgeInsets.only(right: 4, bottom: 2),
                  child: isPending
                      ? SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: context.colors.textDisabled,
                          ),
                        )
                      : Text(
                          _fmtTime(msg.sentAt),
                          style: TextStyle(
                            color: context.colors.textDisabled,
                            fontSize: 10,
                          ),
                        ),
                ),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isMe
                        ? context.colors.accentSurface
                        : context.colors.divider,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(12),
                      topRight: const Radius.circular(12),
                      bottomLeft: Radius.circular(isMe ? 12 : 2),
                      bottomRight: Radius.circular(isMe ? 2 : 12),
                    ),
                  ),
                  child: Text(
                    msg.content,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              if (!isMe) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 2),
                  child: Text(
                    _fmtTime(msg.sentAt),
                    style: TextStyle(
                      color: context.colors.textDisabled,
                      fontSize: 10,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => _reportUser(msg),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 2),
                    child: Icon(
                      Icons.flag_outlined,
                      size: 14,
                      color: context.colors.textDisabled,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => _blockUser(msg),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 2),
                    child: Icon(
                      Icons.block,
                      size: 14,
                      color: context.colors.textDisabled,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _blockUser(ChatMessage msg) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.blockConfirmTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          l10n.blockUserConfirmDesc,
          style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.blockConfirmTitle,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await apiClient.blockUser(msg.senderUid);
      ref.read(userProvider.notifier).setUserBlocked(msg.senderUid, true);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.blockSuccessMessage)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.blockFailed)));
      }
    }
  }

  Future<void> _reportUser(ChatMessage msg) async {
    final l10n = AppLocalizations.of(context);
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          l10n.reportUserTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.reportUserConfirm(_displayName(msg)),
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLength: 200,
              maxLines: 2,
              style: TextStyle(color: context.colors.textPrimary),
              decoration: InputDecoration(
                hintText: l10n.reportDetailPlaceholder,
                hintStyle: TextStyle(
                  color: context.colors.textDisabled,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              l10n.reportSubmitLabel,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final isDm = msg.type == ChatType.dm;
    final src = isDm ? _dmMsgs : _partyMsgs;
    final conversation = src
        .where(
          (m) => m.senderUid == msg.senderUid || m.senderUid == widget.myUid,
        )
        .map(
          (m) => <String, dynamic>{
            'sender_uid': m.senderUid,
            'sender_nickname': m.senderNickname,
            'content': m.content,
            'sent_at': m.sentAt?.toIso8601String(),
          },
        )
        .toList();
    try {
      await apiClient.reportMultiUser(
        widget.instanceId,
        msg.senderUid,
        messageType: isDm ? 'dm' : 'party',
        conversation: conversation,
        reason: reasonCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.reportSuccessWithNote)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.reportFailed)));
      }
    }
  }

  Widget _buildMediaGallery() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _mediaSubTab = 0),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _mediaSubTab == 0
                            ? context.colors.accent
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    AppLocalizations.of(context).partyChatMyMedia,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mediaSubTab == 0
                          ? context.colors.textPrimary
                          : context.colors.textDisabled,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() => _mediaSubTab = 1);
                  if (_partyMedia.isEmpty && !_loadingMedia) _loadPartyMedia();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _mediaSubTab == 1
                            ? context.colors.accent
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    AppLocalizations.of(context).mediaPartyShare,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _mediaSubTab == 1
                          ? context.colors.textPrimary
                          : context.colors.textDisabled,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        Expanded(
          child: _mediaSubTab == 0
              ? _buildSessionMediaGrid()
              : _buildPartyMediaGrid(),
        ),
      ],
    );
  }

  Widget _buildSessionMediaGrid() {
    final items = widget.sessionMedia;
    if (items.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context).partyChatNoGeneratedMedia,
          style: TextStyle(color: context.colors.textDisabled, fontSize: 13),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final item = items[items.length - 1 - i];
        return _buildMediaTile(item);
      },
    );
  }

  Widget _buildPartyMediaGrid() {
    if (_loadingMedia && _partyMedia.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: context.colors.textDisabled),
      );
    }
    if (_partyMedia.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context).partyChatNoSharedMedia,
          style: TextStyle(color: context.colors.textDisabled, fontSize: 13),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadPartyMedia,
      child: GridView.builder(
        padding: const EdgeInsets.all(4),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
        ),
        itemCount: _partyMedia.length,
        itemBuilder: (_, i) {
          final item = _partyMedia[i];
          return _buildMediaTile(item, showNickname: true);
        },
      ),
    );
  }

  Widget _buildMediaTile(
    Map<String, dynamic> item, {
    bool showNickname = false,
  }) {
    final url = item['url'] as String? ?? '';
    final thumbUrl = item['thumbnail_url'] as String? ?? '';
    final isVideo = item['type'] == 'video';
    final previewUrl = isVideo ? thumbUrl : url;

    return GestureDetector(
      onTap: () {
        FullscreenMediaOverlay.show(
          context: context,
          url: url,
          thumbnailUrl: thumbUrl,
          isVideo: isVideo,
        );
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (previewUrl.isNotEmpty)
            CachedNetworkImage(
              imageUrl: previewUrl,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(color: context.colors.divider),
              errorWidget: (_, __, ___) => Container(
                color: context.colors.divider,
                child: Icon(
                  Icons.broken_image,
                  color: context.colors.textDisabled,
                  size: 24,
                ),
              ),
            )
          else
            Container(
              color: context.colors.divider,
              child: Icon(
                isVideo ? Icons.videocam : Icons.image,
                color: context.colors.textDisabled,
                size: 24,
              ),
            ),
          if (isVideo)
            const Center(
              child: Icon(
                Icons.play_circle_outline,
                color: Colors.white70,
                size: 28,
              ),
            ),
          if (showNickname)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                color: Colors.black54,
                child: Text(
                  item['shared_by_nickname'] as String? ?? '',
                  style: const TextStyle(color: Colors.white70, fontSize: 9),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInput(VoidCallback onSend) {
    final bottomPad = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + bottomPad),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.colors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _msgController,
              style: TextStyle(color: context.colors.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                hintText: AppLocalizations.of(context).partyChatMessageHint,
                hintStyle: TextStyle(
                  color: context.colors.textHint,
                  fontSize: 13,
                ),
                filled: true,
                fillColor: context.colors.inputBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          IconButton(
            icon: Icon(Icons.send, color: context.colors.accent),
            onPressed: onSend,
          ),
        ],
      ),
    );
  }
}
