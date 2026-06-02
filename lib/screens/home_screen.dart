import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../core/api_client.dart';
import '../models/multi_session.dart';
import '../providers/user_provider.dart';
import '../providers/home_provider.dart';
import '../models/content_summary.dart';
import '../widgets/empty_state.dart';
import '../widgets/common_app_bar_actions.dart';
import 'gameplay_screen.dart';
import 'media_library_screen.dart';
import 'multi_session_lobby_screen.dart';
import 'report_screen.dart';
import 'store_screen.dart';
import 'ugc_creation_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _searchQuery = '';
  bool _searchFocused = false;
  bool _dailyClaimed = false;
  List<Map<String, dynamic>> _myRegisteredWorks = [];
  List<String> _recentSearches = [];
  int _searchTab = 0; // 0: 인기 검색어, 1: 작가 순위

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final q = _searchController.text.trim();
      if (q != _searchQuery) setState(() => _searchQuery = q);
    });
    _searchFocus.addListener(() {
      setState(() => _searchFocused = _searchFocus.hasFocus);
    });
    _loadRegisteredWorks();
    _loadRecentSearches();
  }

  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _recentSearches = prefs.getStringList('recent_searches') ?? [];
      });
    }
  }

  Future<void> _addRecentSearch(String q) async {
    if (q.trim().isEmpty) return;
    final updated =
        [q, ..._recentSearches.where((s) => s != q)].take(10).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('recent_searches', updated);
    if (mounted) setState(() => _recentSearches = updated);
  }

  Future<void> _removeRecentSearch(String q) async {
    final updated = _recentSearches.where((s) => s != q).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('recent_searches', updated);
    if (mounted) setState(() => _recentSearches = updated);
  }

  Future<void> _clearRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('recent_searches');
    if (mounted) setState(() => _recentSearches = []);
  }

  void _submitSearch(String q) {
    if (q.trim().isEmpty) return;
    _searchFocus.unfocus();
    setState(() => _searchQuery = q.trim());
    _searchController.text = q.trim();
    _addRecentSearch(q.trim());
  }

  Future<void> _loadRegisteredWorks() async {
    try {
      final res = await apiClient.getMyContents();
      final items = List<Map<String, dynamic>>.from(res['items'] ?? []);
      final registered = items.where((item) {
        final status = item['status'] as String? ?? '';
        final isPublished = item['is_published'] as bool? ?? false;
        final isRegistered = item['is_registered'] as bool? ?? false;
        return status == 'registered' ||
            status == 'published' ||
            isPublished ||
            isRegistered;
      }).toList();
      if (mounted) setState(() => _myRegisteredWorks = registered);
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ── 멀티플레이어 ──────────────────────────────────────────────

  /// 멀티 세션 생성 (호스트)
  Future<void> _startMultiGame(
      String contentId, String contentTitle) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Colors.purpleAccent),
      ),
    );
    try {
      final res = await apiClient.startGame(contentId, 1, isMulti: true);
      if (!mounted) return;
      Navigator.pop(context);

      final lobbyStatus = res['lobby_status'] as String?;
      if (lobbyStatus == 'lobby') {
        final session = MultiSessionInfo.fromJson({
          ...res,
          'content_id': contentId,
          'content_title': contentTitle,
        });
        final myUid = FirebaseAuth.instance.currentUser?.uid;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MultiSessionLobbyScreen(
              session: session,
              contentId: contentId,
              myUid: myUid,
            ),
          ),
        );
      } else {
        // 즉시 시작 (lobby_status가 'playing'이면 first_scene 있음)
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => GameplayScreen(
              contentId: contentId,
              sessionId: res['session_id'] as String? ?? '',
              initialScene:
                  res['first_scene'] as Map<String, dynamic>?,
            ),
          ),
        );
      }
      if (mounted) ref.invalidate(gameSessionsProvider);
    } on DioException catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '멀티 세션 생성에 실패했습니다.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  /// 세션 ID 입력으로 참여 (참여자)
  Future<void> _showJoinSessionDialog() async {
    final controller = TextEditingController();
    final sessionId = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('멀티 세션 참여',
            style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: '세션 ID를 입력하세요',
            hintStyle: TextStyle(color: Colors.white38),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.white24),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.purpleAccent),
            ),
          ),
          onSubmitted: (v) =>
              Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('취소',
                style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent),
            onPressed: () {
              final v = controller.text.trim();
              Navigator.pop(ctx, v.isEmpty ? null : v);
            },
            child:
                const Text('참여', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    controller.dispose();

    if (sessionId == null || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Colors.purpleAccent),
      ),
    );
    try {
      final res = await apiClient.joinGame(sessionId);
      if (!mounted) return;
      Navigator.pop(context);

      final session = MultiSessionInfo.fromJson(res);
      final myUid = FirebaseAuth.instance.currentUser?.uid;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MultiSessionLobbyScreen(
            session: session,
            contentId: session.contentId ?? '',
            myUid: myUid,
          ),
        ),
      );
      if (mounted) ref.invalidate(gameSessionsProvider);
    } on DioException catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '세션 참여에 실패했습니다.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  /// 새 게임 시작 — 항상 새 세션 생성
  Future<void> _startNewGame(String contentId) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: CircularProgressIndicator(color: Colors.purpleAccent),
      ),
    );

    try {
      final res = await apiClient.startGame(contentId, 1);
      final sessionId = res['session_id'] as String? ?? '';

      if (!mounted) return;
      Navigator.pop(context);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GameplayScreen(
            contentId: contentId,
            sessionId: sessionId,
            initialScene: res['first_scene'] as Map<String, dynamic>?,
            initialUnlockedCharacters:
                List<String>.from(res['unlocked_characters'] ?? []),
          ),
        ),
      );
      if (mounted) ref.invalidate(gameSessionsProvider);
    } on DioException catch (e) {
      if (!mounted) return;
      Navigator.pop(context);

      if (e.error is ApiException) {
        final code = (e.error as ApiException).statusCode;
        if (code == 402) {
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const StoreScreen()));
          return;
        }
        if (code == 409) {
          await _showSlotFullDialog(contentId);
          return;
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (e.error is ApiException)
                ? (e.error as ApiException).message
                : '게임 시작에 실패했습니다. 잠시 후 다시 시도해 주세요.',
          ),
        ),
      );
    }
  }

  /// 이어하기 — /start 재호출 없이 session_id로 직접 이동
  Future<void> _resumeWithSession(String sessionId, String contentId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameplayScreen(
          contentId: contentId,
          sessionId: sessionId,
        ),
      ),
    );
    if (mounted) ref.invalidate(gameSessionsProvider);
  }

  Future<void> _showSlotFullDialog(String contentId) async {
    List<Map<String, dynamic>> sessions = [];
    try {
      final res = await apiClient.getGameSessions();
      final raw = res['sessions'] ?? res['data'] ?? res;
      if (raw is List) {
        sessions = raw.cast<Map<String, dynamic>>();
      } else if (raw is Map) {
        sessions = (raw.values.toList()).cast<Map<String, dynamic>>();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('진행 중인 게임 목록을 불러오지 못했습니다.')),
      );
      return;
    }

    if (!mounted) return;
    final selectedSessionId = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text(
          '게임 슬롯이 가득 찼습니다',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '삭제할 게임을 선택해 주세요.',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            ...sessions.map((session) {
              final sId = session['session_id'] as String? ?? '';
              final title = session['content_title'] as String? ??
                  session['title'] as String? ??
                  sId;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(title,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 14)),
                subtitle: Text('슬롯 ${session['slot'] ?? '-'}',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 12)),
                trailing: const Icon(Icons.delete_outline,
                    color: Colors.redAccent),
                onTap: () => Navigator.pop(ctx, sId),
              );
            }),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child:
                const Text('취소', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );

    if (selectedSessionId == null || !mounted) return;

    try {
      await apiClient.deleteGameSession(selectedSessionId);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('게임 삭제에 실패했습니다. 다시 시도해 주세요.')),
      );
      return;
    }

    if (mounted) await _startNewGame(contentId);
  }

  Future<void> _confirmDeleteSession(
      String sessionId, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2C),
        title: const Text('게임 삭제',
            style: TextStyle(color: Colors.white)),
        content: Text(
          '"$title" 게임을 삭제하시겠습니까?\n진행 내용이 모두 사라집니다.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('취소',
                style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('삭제',
                style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await apiClient.deleteGameSession(sessionId);
      if (mounted) ref.invalidate(gameSessionsProvider);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('삭제에 실패했습니다.')),
      );
    }
  }

  void _showContentOptions(
      BuildContext context, ContentSummary content) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2C),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                content.title,
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontStyle: FontStyle.italic),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading:
                  const Icon(Icons.play_arrow, color: Colors.purpleAccent),
              title: const Text('혼자 플레이',
                  style: TextStyle(color: Colors.white)),
              onTap: () {
                Navigator.pop(context);
                _startNewGame(content.contentId);
              },
            ),
            ListTile(
              leading: const Icon(Icons.group, color: Colors.cyanAccent),
              title: const Text('함께 플레이 (멀티)',
                  style: TextStyle(color: Colors.white)),
              subtitle: const Text('최대 10인 실시간 동반 플레이',
                  style: TextStyle(color: Colors.white38, fontSize: 12)),
              onTap: () {
                Navigator.pop(context);
                _startMultiGame(content.contentId, content.title);
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined,
                  color: Colors.redAccent),
              title: const Text('신고하기',
                  style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReportScreen(
                      contentId: content.contentId,
                      contentTitle: content.title,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final featuredAsync = ref.watch(featuredContentsProvider);
    final trendingAsync = ref.watch(trendingContentsProvider);
    final sessionsAsync = ref.watch(gameSessionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liv_ay 로비'),
        leadingWidth: 96,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.photo_library_outlined),
              tooltip: '미디어 보관함',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MediaLibraryScreen()),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.group_add_outlined),
              tooltip: '멀티 세션 참여',
              onPressed: _showJoinSessionDialog,
            ),
          ],
        ),
        actions: const [
          CommonAppBarActions(showLibraryIcon: false),
        ],
      ),
      body: RefreshIndicator(
        color: Colors.purpleAccent,
        backgroundColor: const Color(0xFF1E1E1E),
        onRefresh: () async {
          ref.invalidate(featuredContentsProvider);
          ref.invalidate(trendingContentsProvider);
          ref.invalidate(gameSessionsProvider);
          await Future.wait([
            ref.read(userProvider.notifier).fetchMe(),
            _loadRegisteredWorks(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: _buildSearchBar(),
              ),
              const SizedBox(height: 16),
              if (_searchQuery.isNotEmpty)
                _buildSearchResults(_searchQuery)
              else if (_searchFocused || _recentSearches.isNotEmpty)
                _buildSearchLanding()
              else ...[
                _buildBanners(context, ref, user),
                const SizedBox(height: 16),
                _buildResumeSection(sessionsAsync),
                _buildMyWorksSection(),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    '🏆 오늘의 기대작',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.cyanAccent),
                  ),
                ),
                const SizedBox(height: 12),
                _buildFeaturedSection(context, featuredAsync),
                const SizedBox(height: 32),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    '🔥 최신 인기작',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.purpleAccent),
                  ),
                ),
                const SizedBox(height: 12),
                _buildTrendingSection(context, trendingAsync),
                const SizedBox(height: 40),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================================

  Widget _searchTabButton(int index, String label) {
    final selected = _searchTab == index;
    return GestureDetector(
      onTap: () => setState(() => _searchTab = index),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? Colors.purpleAccent.withOpacity(0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? Colors.purpleAccent : Colors.white24,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.purpleAccent : Colors.white54,
            fontSize: 13,
            fontWeight:
                selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      controller: _searchController,
      focusNode: _searchFocus,
      style: const TextStyle(color: Colors.white),
      textInputAction: TextInputAction.search,
      onSubmitted: _submitSearch,
      decoration: InputDecoration(
        hintText: '콘텐츠 검색...',
        hintStyle: const TextStyle(color: Colors.white38),
        prefixIcon: const Icon(Icons.search, color: Colors.white38),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close, color: Colors.white38),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
        filled: true,
        fillColor: const Color(0xFF2A2A3E),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 0),
      ),
    );
  }

  Widget _buildSearchLanding() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 최근 검색어 ──────────────────────────────────────────
          if (_recentSearches.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('최근 검색어',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.bold)),
                TextButton(
                  onPressed: _clearRecentSearches,
                  child: const Text('전체 삭제',
                      style:
                          TextStyle(color: Colors.white38, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _recentSearches.map((q) {
                return InkWell(
                  onTap: () => _submitSearch(q),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A2A3E),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(q,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13)),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => _removeRecentSearch(q),
                          child: const Icon(Icons.close,
                              size: 14, color: Colors.white38),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
          ],
          // ── 인기 검색어 순위 / 작가 순위 탭 ──────────────────────
          Row(
            children: [
              _searchTabButton(0, '인기 검색어 순위'),
              const SizedBox(width: 8),
              _searchTabButton(1, '작가 순위'),
            ],
          ),
          const SizedBox(height: 12),
          if (_searchTab == 0)
            Consumer(builder: (ctx, cref, _) {
              final async = cref.watch(popularKeywordsProvider);
              return async.when(
                loading: () => const SizedBox(
                    height: 40,
                    child: Center(
                        child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.purpleAccent)))),
                error: (_, __) => const SizedBox.shrink(),
                data: (keywords) {
                  if (keywords.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('인기 검색어 정보가 없습니다.',
                          style: TextStyle(
                              color: Colors.white38, fontSize: 13)),
                    );
                  }
                  return Column(
                    children: List.generate(keywords.length, (i) {
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Text('${i + 1}',
                            style: TextStyle(
                                color: i < 3
                                    ? Colors.purpleAccent
                                    : Colors.white38,
                                fontWeight: FontWeight.bold,
                                fontSize: 14)),
                        title: Text(keywords[i],
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14)),
                        onTap: () => _submitSearch(keywords[i]),
                      );
                    }),
                  );
                },
              );
            })
          else
            Consumer(builder: (ctx, cref, _) {
              final async = cref.watch(authorRankingsProvider);
              return async.when(
                loading: () => const SizedBox(
                    height: 40,
                    child: Center(
                        child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.purpleAccent)))),
                error: (_, __) => const SizedBox.shrink(),
                data: (authors) {
                  if (authors.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('작가 순위 정보가 없습니다.',
                          style: TextStyle(
                              color: Colors.white38, fontSize: 13)),
                    );
                  }
                  return Column(
                    children: List.generate(authors.length, (i) {
                      final a = authors[i];
                      final name = a['nickname'] as String? ??
                          a['name'] as String? ?? '';
                      final count = a['content_count'] as int? ?? 0;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Text('${i + 1}',
                            style: TextStyle(
                                color: i < 3
                                    ? Colors.cyanAccent
                                    : Colors.white38,
                                fontWeight: FontWeight.bold,
                                fontSize: 14)),
                        title: Text(name,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 14)),
                        trailing: Text('작품 $count개',
                            style: const TextStyle(
                                color: Colors.white38, fontSize: 12)),
                        onTap: () => _submitSearch(name),
                      );
                    }),
                  );
                },
              );
            }),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildResumeSection(
      AsyncValue<List<Map<String, dynamic>>> sessionsAsync) {
    final maxSlots = ref.read(userProvider).gameSlotLimit;
    return sessionsAsync.when(
      loading: () => _buildResumeShell([], maxSlots),
      error: (_, __) => const SizedBox.shrink(),
      data: (sessions) =>
          _buildResumeShell(sessions.take(maxSlots).toList(), maxSlots),
    );
  }

  Widget _buildResumeShell(
      List<Map<String, dynamic>> sessions, int maxSlots) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0),
          child: Text(
            '▶ 이어하기',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.orangeAccent),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 90,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: maxSlots,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              if (i < sessions.length) {
                return _buildResumeCard(sessions[i]);
              } else {
                return _buildEmptySlotCard(i + 1);
              }
            },
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildResumeCard(Map<String, dynamic> session) {
    final sessionId = session['session_id'] as String? ?? '';
    final contentId = session['content_id'] as String? ?? '';
    final title = session['content_title'] as String? ??
        session['title'] as String? ??
        contentId;
    final turns = session['turn_count'] as int? ??
        session['total_turns'] as int? ??
        0;

    return GestureDetector(
      onTap: () => _resumeWithSession(sessionId, contentId),
      child: Container(
        width: 200,
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A3E),
          borderRadius: BorderRadius.circular(10),
          border:
              Border.all(color: Colors.orangeAccent.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            const Icon(Icons.play_circle_filled,
                color: Colors.orangeAccent, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$turns 턴 진행',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => _confirmDeleteSession(sessionId, title),
              child: const Padding(
                padding: EdgeInsets.all(4.0),
                child: Icon(Icons.close, color: Colors.white38, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySlotCard(int slotNumber) {
    return Container(
      width: 200,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_circle_outline,
              color: Colors.white24, size: 28),
          const SizedBox(height: 4),
          Text('빈 슬롯 $slotNumber',
              style:
                  const TextStyle(color: Colors.white24, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _buildSearchResults(String q) {
    final searchAsync = ref.watch(contentSearchProvider(q));
    return searchAsync.when(
      loading: () => const SizedBox(
          height: 200,
          child: Center(
              child: CircularProgressIndicator(
                  color: Colors.purpleAccent))),
      error: (_, __) => SizedBox(
          height: 200,
          child: ErrorState(
            message: '검색 중 오류가 발생했습니다.',
            onRetry: () => ref.invalidate(contentSearchProvider(q)),
          )),
      data: (list) {
        if (list.isEmpty) {
          return const SizedBox(
              height: 200,
              child: EmptyState(
                icon: Icons.search_off,
                message: '검색 결과가 없습니다.',
              ));
        }
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: list.length,
          separatorBuilder: (_, __) =>
              const Divider(color: Colors.white12),
          itemBuilder: (context, index) {
            final content = list[index];
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: content.thumbnailUrl != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: CachedNetworkImage(
                        imageUrl: content.thumbnailUrl!,
                        cacheKey: '${content.contentId}_thumb',
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const Icon(
                            Icons.broken_image,
                            color: Colors.white24,
                            size: 48),
                      ),
                    )
                  : const Icon(Icons.image,
                      color: Colors.white24, size: 48),
              title: Text(content.title,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 14)),
              subtitle: Text(
                content.synopsis,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white54, fontSize: 12),
              ),
              trailing: const Icon(Icons.play_arrow,
                  color: Colors.purpleAccent),
              onTap: () => _startNewGame(content.contentId),
              onLongPress: () => _showContentOptions(context, content),
            );
          },
        );
      },
    );
  }

  Widget _buildBanners(
      BuildContext context, WidgetRef ref, UserState user) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        children: [
          if (!_dailyClaimed)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.purple.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.purpleAccent),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('오늘의 출석 보상',
                      style: TextStyle(fontSize: 16, color: Colors.white)),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purpleAccent),
                    onPressed: () async {
                      try {
                        final res = await apiClient.getDailyCoin();
                        if (res['coin_balance'] != null) {
                          ref
                              .read(userProvider.notifier)
                              .syncBalance(res['coin_balance'] as int);
                        }
                        if (context.mounted) {
                          setState(() => _dailyClaimed = true);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text(
                                    res['message'] ?? '50 코인을 받았습니다!')),
                          );
                        }
                      } on DioException catch (e) {
                        if (e.error is ApiException &&
                            (e.error as ApiException).statusCode == 429) {
                          if (context.mounted) {
                            setState(() => _dailyClaimed = true);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('이미 오늘 출석 보상을 수령하셨습니다.')),
                            );
                          }
                        }
                      }
                    },
                    child: const Text('50 코인 받기',
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),
          if (!user.firstContentPosted) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const UGCCreationScreen()),
              ).then((_) => _loadRegisteredWorks()),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.teal.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.tealAccent),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.edit_note, color: Colors.tealAccent),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '첫 콘텐츠를 게시하고 100 코인을 받아보세요!',
                        style: TextStyle(fontSize: 14, color: Colors.white),
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios,
                        size: 14, color: Colors.tealAccent),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMyWorksSection() {
    if (_myRegisteredWorks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.0),
          child: Text(
            '✏️ 나의 작품',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.tealAccent),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 170,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: _myRegisteredWorks.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, i) =>
                _buildMyWorkCard(_myRegisteredWorks[i]),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildMyWorkCard(Map<String, dynamic> work) {
    final contentId =
        work['content_id'] as String? ?? work['id'] as String? ?? '';
    final title = work['title'] as String? ?? '';
    final thumbnailUrl = work['thumbnail_url'] as String?;

    return Container(
      width: 140,
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2C),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.tealAccent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(11)),
              child: thumbnailUrl != null
                  ? CachedNetworkImage(
                      imageUrl: thumbnailUrl,
                      cacheKey: '${contentId}_thumb',
                      fit: BoxFit.cover,
                      width: double.infinity,
                      errorWidget: (_, __, ___) => Container(
                        color: const Color(0xFF2A2A3E),
                        child: const Icon(Icons.image,
                            color: Colors.white24, size: 40),
                      ),
                    )
                  : Container(
                      color: const Color(0xFF2A2A3E),
                      child: const Icon(Icons.auto_stories,
                          color: Colors.white24, size: 40),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          UGCCreationScreen(contentId: contentId),
                    ),
                  ).then((_) => _loadRegisteredWorks()),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.tealAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(Icons.edit_outlined,
                        color: Colors.tealAccent, size: 18),
                  ),
                ),
                GestureDetector(
                  onTap: () => _startNewGame(contentId),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.purpleAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(Icons.play_arrow,
                        color: Colors.purpleAccent, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedSection(
      BuildContext context,
      AsyncValue<List<ContentSummary>> asyncValue) {
    return asyncValue.when(
      loading: () => const SizedBox(
          height: 220,
          child: Center(
              child: CircularProgressIndicator(
                  color: Colors.cyanAccent))),
      error: (err, _) => const SizedBox(
          height: 220,
          child: ErrorState(message: '데이터를 불러오지 못했습니다.')),
      data: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: EmptyState(
              icon: Icons.auto_awesome,
              message: '현재 등록된 기대작이 없습니다.',
            ),
          );
        }

        final content = list.first;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: GestureDetector(
            onTap: () => _startNewGame(content.contentId),
            onLongPress: () => _showContentOptions(context, content),
            child: Container(
              height: 220,
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A3E),
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: Colors.cyanAccent, width: 2),
                image: DecorationImage(
                  image: NetworkImage(content.thumbnailUrl ??
                      'https://via.placeholder.com/800x400/1E1E2C/FFFFFF?text=No+Image'),
                  fit: BoxFit.cover,
                ),
              ),
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    content.title,
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                              color: Colors.black, blurRadius: 10)
                        ]),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '★ AI 기대치: ${content.evalScore}점',
                    style: const TextStyle(
                        color: Colors.cyanAccent,
                        fontWeight: FontWeight.bold,
                        shadows: [
                          Shadow(
                              color: Colors.black, blurRadius: 5)
                        ]),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTrendingSection(
      BuildContext context,
      AsyncValue<List<ContentSummary>> asyncValue) {
    return asyncValue.when(
      loading: () => const SizedBox(
          height: 160,
          child: Center(
              child: CircularProgressIndicator(
                  color: Colors.purpleAccent))),
      error: (_, __) => const SizedBox(
          height: 160,
          child: ErrorState(message: '인기작을 불러오지 못했습니다.')),
      data: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: EmptyState(
              icon: Icons.local_fire_department,
              message: '현재 핫한 인기작이 없습니다.',
            ),
          );
        }

        return SizedBox(
          height: 170,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final content = list[index];
              return GestureDetector(
                onTap: () => _startNewGame(content.contentId),
                onLongPress: () =>
                    _showContentOptions(context, content),
                child: Container(
                  width: 140,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2C),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(11)),
                            image: DecorationImage(
                              image: NetworkImage(content.thumbnailUrl ??
                                  'https://via.placeholder.com/300x300/2A2A3E/FFFFFF?text=Trending'),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              content.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.play_arrow,
                                    color: Colors.purpleAccent,
                                    size: 14),
                                const SizedBox(width: 4),
                                Text('${content.playCount}회',
                                    style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 12)),
                              ],
                            ),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
