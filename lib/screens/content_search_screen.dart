import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/content_summary.dart';
import '../providers/home_provider.dart';
import '../widgets/empty_state.dart';
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

const _kRecentSearchKey = 'recent_search_history';
const _kMaxHistory = 10;

class ContentSearchScreen extends ConsumerStatefulWidget {
  final void Function(String contentId) onPlay;

  const ContentSearchScreen({super.key, required this.onPlay});

  @override
  ConsumerState<ContentSearchScreen> createState() =>
      _ContentSearchScreenState();
}

class _ContentSearchScreenState extends ConsumerState<ContentSearchScreen> {
  final _ctrl = TextEditingController();
  String _query = '';
  List<String> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _ctrl.addListener(() {
      final q = _ctrl.text.trim();
      if (q != _query) setState(() => _query = q);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kRecentSearchKey);
    if (raw != null) {
      final list = (jsonDecode(raw) as List).cast<String>();
      if (mounted) setState(() => _history = list);
    }
  }

  Future<void> _saveHistory(String q) async {
    if (q.isEmpty) return;
    final updated = [q, ..._history.where((s) => s != q)]
        .take(_kMaxHistory)
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRecentSearchKey, jsonEncode(updated));
    if (mounted) setState(() => _history = updated);
  }

  Future<void> _removeHistory(String q) async {
    final updated = _history.where((s) => s != q).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRecentSearchKey, jsonEncode(updated));
    if (mounted) setState(() => _history = updated);
  }

  Future<void> _clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kRecentSearchKey);
    if (mounted) setState(() => _history = []);
  }

  void _submitSearch(String q) {
    final trimmed = q.trim();
    if (trimmed.isEmpty) return;
    _saveHistory(trimmed);
    _ctrl.text = trimmed;
    setState(() => _query = trimmed);
  }

  void _onPlay(ContentSummary content) {
    _saveHistory(_query.isNotEmpty ? _query : content.title);
    widget.onPlay(content.contentId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.colors.appBarBg,
        title: Text(AppLocalizations.of(context).searchAppbarTitle,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: _query.isEmpty ? _buildIdleView() : _buildSearchResults(),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: context.colors.cardBgElevated,
                border: Border(top: BorderSide(color: context.colors.divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: context.colors.inputBg,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: _ctrl,
                        autofocus: true,
                        style: TextStyle(color: context.colors.textPrimary, fontSize: 14),
                        textInputAction: TextInputAction.search,
                        onSubmitted: _submitSearch,
                        decoration: InputDecoration(
                          hintText: AppLocalizations.of(context).searchHint,
                          hintStyle: TextStyle(color: context.colors.textDisabled, fontSize: 13),
                          border: InputBorder.none,
                          icon: Icon(Icons.search, color: context.colors.textDisabled, size: 20),
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  icon: Icon(Icons.close, color: context.colors.textDisabled, size: 18),
                                  onPressed: () {
                                    _ctrl.clear();
                                    setState(() => _query = '');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 검색어 없을 때: 이력 + 좌우 분할 인기 검색어 / 인기 작가 ────

  Widget _buildIdleView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_history.isNotEmpty) _buildHistorySection(),
        // 좌우 분할 헤더
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(Icons.trending_up,
                        color: context.colors.accent, size: 16),
                    const SizedBox(width: 6),
                    Text(AppLocalizations.of(context).searchTrendingQueries,
                        style: TextStyle(
                            color: context.colors.textSecondary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13)),
                  ],
                ),
              ),
              Container(width: 1, height: 16, color: context.colors.divider),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    children: [
                      Icon(Icons.person_pin_outlined,
                          color: context.colors.accent, size: 16),
                      const SizedBox(width: 6),
                      Text(AppLocalizations.of(context).searchTrendingAuthors,
                          style: TextStyle(
                              color: context.colors.textSecondary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Divider(color: context.colors.divider, height: 1),
        // 좌우 분할 리스트 (각각 독립 스크롤)
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _buildTrendingSearchesList()),
              VerticalDivider(
                  color: context.colors.divider, width: 1, thickness: 1),
              Expanded(child: _buildTrendingAuthorsList()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHistorySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Text(AppLocalizations.of(context).searchRecentSearches,
                  style: TextStyle(
                      color: context.colors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
              const Spacer(),
              TextButton(
                onPressed: _clearHistory,
                child: Text(AppLocalizations.of(context).searchClearAll,
                    style:
                        TextStyle(color: context.colors.textDisabled, fontSize: 12)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: _history
                .map((s) => _HistoryChip(
                      label: s,
                      onTap: () => _submitSearch(s),
                      onDelete: () => _removeHistory(s),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        Divider(color: context.colors.divider, height: 1),
      ],
    );
  }

  Widget _buildTrendingSearchesList() {
    final async = ref.watch(trendingSearchesProvider);
    return async.when(
      loading: () => Center(
          child: SizedBox(
              width: 20,
              height: 20,
              child:
                  CircularProgressIndicator(strokeWidth: 2, color: context.colors.textHint))),
      error: (_, __) => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) {
          return Center(
              child: Text(AppLocalizations.of(context).searchNoData,
                  style: TextStyle(color: context.colors.textDisabled, fontSize: 12)));
        }
        return ListView.builder(
          padding: const EdgeInsets.only(top: 4, bottom: 16),
          itemCount: list.length,
          itemBuilder: (context, i) {
            final rank = i + 1;
            final query = list[i];
            return InkWell(
              onTap: () => _submitSearch(query),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    _RankBadge(rank),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(query,
                          style: TextStyle(
                              color: context.colors.textPrimary, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTrendingAuthorsList() {
    final async = ref.watch(trendingAuthorsProvider);
    return async.when(
      loading: () => Center(
          child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: context.colors.textHint))),
      error: (_, __) => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) {
          return Center(
              child: Text(AppLocalizations.of(context).searchNoData,
                  style: TextStyle(color: context.colors.textDisabled, fontSize: 12)));
        }
        return ListView.builder(
          padding: const EdgeInsets.only(top: 4, bottom: 16),
          itemCount: list.length,
          itemBuilder: (context, i) {
            final rank = i + 1;
            final author = list[i];
            final nickname = author['nickname'] as String? ??
                author['uid'] as String? ??
                '-';
            final playCount = author['total_play_count'] as int? ?? 0;
            final avatarUrl = author['avatar_url'] as String?;
            return InkWell(
              onTap: () => _submitSearch(nickname),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    _RankBadge(rank),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: context.colors.cardBgElevated,
                      backgroundImage: avatarUrl != null
                          ? CachedNetworkImageProvider(avatarUrl)
                          : null,
                      child: avatarUrl == null
                          ? Text(
                              nickname.isNotEmpty
                                  ? nickname[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                  color: context.colors.accent,
                                  fontSize: 12),
                            )
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(nickname,
                              style: TextStyle(
                                  color: context.colors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          Text(
                              '$playCount${AppLocalizations.of(context).homeTrendingPlays}',
                              style: TextStyle(
                                  color: context.colors.textDisabled, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ── 검색 결과 ──────────────────────────────────────────────────

  Widget _buildSearchResults() {
    final async = ref.watch(contentSearchProvider(_query));
    return async.when(
      loading: () => Center(
          child: CircularProgressIndicator(color: context.colors.accent)),
      error: (_, __) => ErrorState(
        message: AppLocalizations.of(context).searchError,
        onRetry: () => ref.invalidate(contentSearchProvider(_query)),
      ),
      data: (list) {
        if (list.isEmpty) {
          return EmptyState(
            icon: Icons.search_off,
            message: AppLocalizations.of(context).searchNoResults,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: list.length,
          separatorBuilder: (_, __) =>
              Divider(color: context.colors.divider),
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
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) =>
                            const _PlaceholderIcon(),
                      ),
                    )
                  : const _PlaceholderIcon(),
              title: Row(
                children: [
                  Expanded(
                    child: Text(content.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: context.colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.bold)),
                  ),
                  if (content.isMultiplayer) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.people,
                        color: context.colors.textDisabled, size: 14),
                    const SizedBox(width: 2),
                    Text('${content.maxPlayers}',
                        style: TextStyle(
                            color: context.colors.textDisabled, fontSize: 12)),
                  ],
                ],
              ),
              subtitle: Text(
                content.synopsis,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style:
                    TextStyle(color: context.colors.textTertiary, fontSize: 12),
              ),
              trailing: Icon(Icons.play_arrow,
                  color: context.colors.accent),
              onTap: () => _onPlay(content),
            );
          },
        );
      },
    );
  }
}

// ── 공통 위젯 ─────────────────────────────────────────────────────

class _RankBadge extends StatelessWidget {
  final int rank;
  const _RankBadge(this.rank);

  @override
  Widget build(BuildContext context) {
    final color = rank <= 3 ? context.colors.accent : context.colors.textDisabled;
    return SizedBox(
      width: 22,
      child: Text(
        '$rank',
        textAlign: TextAlign.center,
        style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _HistoryChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _HistoryChip(
      {required this.label,
      required this.onTap,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(left: 12, right: 4, top: 6, bottom: 6),
        decoration: BoxDecoration(
          color: context.colors.cardBgElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.colors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style:
                    TextStyle(color: context.colors.textSecondary, fontSize: 13)),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onDelete,
              child: Icon(Icons.close,
                  color: context.colors.textDisabled, size: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderIcon extends StatelessWidget {
  const _PlaceholderIcon();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: Icon(Icons.image, color: context.colors.textHint, size: 32),
    );
  }
}
