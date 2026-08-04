import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_client.dart';
import '../core/app_colors.dart';
import '../core/auth_guard.dart';
import '../l10n/app_localizations.dart';
import '../providers/user_provider.dart';
import '../providers/home_provider.dart';
import '../providers/locale_provider.dart';
import '../models/content_summary.dart';
import '../services/deep_link_service.dart';
import '../widgets/empty_state.dart';
import '../widgets/mission_sheet.dart';
import '../widgets/common_app_bar_actions.dart';
import '../widgets/game_starting_overlay.dart';
import 'gameplay_screen.dart';
import 'media_library_screen.dart';
import 'multi_gameplay_screen.dart';
import 'multi_lobby_screen.dart';
import '../providers/multi_game_provider.dart';
import 'report_screen.dart';
import 'store_screen.dart';
import 'ugc_creation_screen.dart';
import 'content_search_screen.dart';
import 'notice_list_screen.dart';
import 'notice_detail_screen.dart';

part 'home_badges.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _claimedKstDate;
  bool _claimingDailyCoin = false;
  Timer? _midnightTimer;
  Map<String, dynamic>? _latestNotice;
  bool _loadingNotice = true;

  static String _todayKst() {
    final now = DateTime.now().toUtc().add(const Duration(hours: 9));
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  bool _isDailyClaimed(UserState user) {
    if (_claimedKstDate == _todayKst()) return true;
    final lastAt = user.lastAttendanceAt;
    if (lastAt == null) return false;
    final lastKst = lastAt.toUtc().add(const Duration(hours: 9));
    final today = DateTime.now().toUtc().add(const Duration(hours: 9));
    return lastKst.year == today.year && lastKst.month == today.month && lastKst.day == today.day;
  }

  void _markClaimedAndScheduleReset() {
    _claimedKstDate = _todayKst();
    _midnightTimer?.cancel();
    final now = DateTime.now().toUtc().add(const Duration(hours: 9));
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(nextMidnight.difference(now), () {
      if (mounted) setState(() => _claimedKstDate = null);
    });
  }
  List<Map<String, dynamic>> _myRegisteredWorks = [];
  bool _myWorksLoading = false;
  String? _deletingSessionId;

  // 각 홈 섹션에서 "자세히" 배지로 선택된 항목의 content_id. 섹션별로 최대
  // 1개만 선택 상태를 유지하며(직전 선택 항목만 제목 자동 스크롤이 동작),
  // 새 항목을 선택하면 이전 선택은 자동으로 해제된다.
  String? _selectedFeaturedId;
  String? _selectedTrendingId;
  String? _selectedMyWorkId;
  String? _selectedRecentId;

  void _showWorkIntroDialog({
    required String title,
    required String synopsis,
    required Future<void> Function() onPlay,
    String? thumbnailUrl,
    String era = '',
    String genre = '',
    bool isAdult = false,
    int maxPlayers = 1,
  }) {
    final l10n = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: context.colors.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                child: AspectRatio(
                  aspectRatio: 2 / 3,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (thumbnailUrl != null)
                        CachedNetworkImage(
                          imageUrl: thumbnailUrl,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => Container(
                            color: context.colors.cardBgElevated,
                            child: Icon(Icons.auto_stories,
                                size: 64, color: context.colors.textHint),
                          ),
                        )
                      else
                        Container(
                          color: context.colors.cardBgElevated,
                          child: Icon(Icons.auto_stories,
                              size: 64, color: context.colors.textHint),
                        ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withOpacity(0.85),
                              ],
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (era.isNotEmpty || genre.isNotEmpty || isAdult || maxPlayers > 1) ...[
                                 const SizedBox(height: 6),
                                 Wrap(
                                   spacing: 6,
                                   runSpacing: 4,
                                   crossAxisAlignment: WrapCrossAlignment.center,
                                   children: [
                                     if (genre.isNotEmpty) _GenreBadge(genre),
                                     if (era.isNotEmpty) _EraBadge(era),
                                     if (isAdult) const _AdultBadge(),
                                     if (maxPlayers > 1) _MultiplayerBadge(maxPlayers),
                                   ],
                                 ),
                               ],
                              const SizedBox(height: 8),
                              Text(
                                synopsis,
                                maxLines: 6,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.9),
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withOpacity(0.4),
                            shape: const CircleBorder(),
                          ),
                          onPressed: () => Navigator.pop(dialogContext),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.colors.accent,
                    ),
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      _runGameStart(onPlay);
                    },
                    child: Text(
                      l10n.homeWorkIntroPlayButton,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 게임 시작 진행 중 — 화면 비활성화 + 로딩 표시
  bool _starting = false;
  // 이어하기 삭제 진행 중 — 개별 슬롯에 로딩 스피너 표시
  /// 게임 시작/이어하기 등 진입 동작을 감싸 화면을 즉시 비활성화하고
  /// 로딩을 표시한다. 진행 중 중복 탭은 무시한다.
  Future<void> _runGameStart(Future<void> Function() action) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _loadLatestNotice() async {
    try {
      final res = await apiClient.getLatestNotice(lang: ref.read(localeProvider).languageCode);
      if (mounted) {
        setState(() {
          _latestNotice = res['notice'];
          _loadingNotice = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingNotice = false);
    }
  }

  bool _updateDialogShown = false;

  /// 안드로이드 앱 업데이트 확인: 백엔드에 설정된 최신/최소 버전과 비교해
  /// 업데이트가 필요하면 안내 다이얼로그를 띄운다. 세션당 1회만 표시한다.
  Future<void> _checkAndroidUpdate() async {
    if (_updateDialogShown || kIsWeb || !Platform.isAndroid) return;
    try {
      final config = await apiClient.getAndroidVersionConfig();
      final minVersion = config['min_version'] as String?;
      final latestVersion = config['latest_version'] as String?;
      if (minVersion == null && latestVersion == null) return;

      final info = await PackageInfo.fromPlatform();
      final current = info.version;
      final forced = minVersion != null && _isVersionLower(current, minVersion);
      final available = latestVersion != null && _isVersionLower(current, latestVersion);
      if (!forced && !available) return;
      if (!mounted) return;

      _updateDialogShown = true;
      final storeUrl = (config['store_url'] as String?) ??
          'https://play.google.com/store/apps/details?id=${info.packageName}';
      await _showUpdateDialog(forced: forced, storeUrl: storeUrl);
    } catch (_) {
      // best-effort; skip silently on failure
    }
  }

  /// 점으로 구분된 버전 문자열(예: "1.2.3")을 비교한다. current < target이면 true.
  bool _isVersionLower(String current, String target) {
    final c = current.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    final t = target.split('.').map((s) => int.tryParse(s) ?? 0).toList();
    for (var i = 0; i < c.length || i < t.length; i++) {
      final cv = i < c.length ? c[i] : 0;
      final tv = i < t.length ? t[i] : 0;
      if (cv != tv) return cv < tv;
    }
    return false;
  }

  Future<void> _showUpdateDialog({required bool forced, required String storeUrl}) {
    final l10n = AppLocalizations.of(context);
    return showDialog<void>(
      context: context,
      barrierDismissible: !forced,
      builder: (ctx) => PopScope(
        canPop: !forced,
        child: AlertDialog(
          backgroundColor: ctx.colors.dialogBg,
          title: Text(
            l10n.homeUpdateAvailableTitle,
            style: TextStyle(color: ctx.colors.textPrimary),
          ),
          content: Text(
            forced ? l10n.homeUpdateRequiredBody : l10n.homeUpdateAvailableBody,
            style: TextStyle(color: ctx.colors.textSecondary),
          ),
          actions: [
            if (!forced)
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  l10n.homeUpdateLaterButton,
                  style: TextStyle(color: ctx.colors.textTertiary),
                ),
              ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: ctx.colors.accent),
              onPressed: () async {
                final uri = Uri.parse(storeUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
                if (!forced && ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(
                l10n.homeUpdateNowButton,
                style: TextStyle(color: ctx.colors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 홈 데이터 전체 새로고침: 기대작/인기작/최신작/세션 + 유저 + 등록 작품.
  /// 모든 로딩이 끝날 때까지 대기한다. (당겨서 새로고침에서도 재사용)
  Future<void> _fullRefresh() async {
    invalidateFeaturedIfStale(ref);
    invalidateTrendingIfStale(ref);
    invalidateRecentIfStale(ref);
    ref.invalidate(gameSessionsProvider);
    Future<void> ignoreErr(Future<dynamic> f) async {
      try {
        await f;
      } catch (_) {}
    }
    await Future.wait([
      ignoreErr(ref.read(userProvider.notifier).fetchMe()),
      ignoreErr(_loadRegisteredWorks()),
      ignoreErr(ref.read(featuredContentsProvider.future)),
      ignoreErr(ref.read(trendingContentsProvider.future)),
      ignoreErr(ref.read(recentContentsProvider.future)),
      ignoreErr(ref.read(gameSessionsProvider.future)),
      ignoreErr(_loadLatestNotice()),
    ]);
  }

  String _searchQuery = '';
  bool _searchFocused = false;
  List<String> _recentSearches = [];
  late TextEditingController _searchController;
  late FocusNode _searchFocus;
  StreamSubscription<String>? _deepLinkSub;
  StreamSubscription<ContentLink>? _contentLinkSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fullRefresh());
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAndroidUpdate());
    _searchController = TextEditingController();
    _searchFocus = FocusNode()
      ..addListener(() {
        setState(() => _searchFocused = _searchFocus.hasFocus);
      });
    _initDeepLink();
  }

  void _initDeepLink() {
    final initial = DeepLinkService.instance.initialRoomCode;
    if (initial != null) {
      DeepLinkService.instance.consumeInitial();
      WidgetsBinding.instance.addPostFrameCallback((_) => _joinByDeepLink(initial));
    }
    _deepLinkSub = DeepLinkService.instance.onRoomCode.listen(_joinByDeepLink);

    final initialContent = DeepLinkService.instance.initialContentLink;
    if (initialContent != null) {
      DeepLinkService.instance.consumeInitialContentLink();
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _openByContentLink(initialContent));
    }
    _contentLinkSub =
        DeepLinkService.instance.onContentLink.listen(_openByContentLink);
  }

  Future<void> _openByContentLink(ContentLink link) async {
    if (!mounted) return;
    if (link.mode == 'multi') {
      await _startMultiGame(link.contentId, '');
    } else {
      await _startNewGame(link.contentId);
    }
  }

  Future<void> _joinByDeepLink(String roomCode) async {
    if (!mounted) return;
    if (!await ensureLoggedIn()) return;
    if (!mounted) return;
    ref.read(multiGameProvider.notifier).reset();
    // 참여 여부를 미리 확인하지 않고 로비 화면으로 바로 전환해, 참여 처리는
    // MultiLobbyScreen 안에서(화면 전환 후) 로딩 표시와 함께 진행한다.
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MultiLobbyScreen(contentId: '', roomCode: roomCode),
      ),
    );
    await _fullRefresh();
  }

  Future<void> _loadRegisteredWorks() async {
    if (!isLoggedIn()) return;
    setState(() => _myWorksLoading = true);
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
    } catch (_) {
    } finally {
      if (mounted) setState(() => _myWorksLoading = false);
    }
  }

  @override
  void dispose() {
    _deepLinkSub?.cancel();
    _contentLinkSub?.cancel();
    _midnightTimer?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _submitSearch(String q) {
    final query = q.trim();
    if (query.isEmpty) return;
    setState(() {
      _searchQuery = query;
      _searchController.text = query;
      if (!_recentSearches.contains(query)) {
        _recentSearches = [query, ..._recentSearches].take(10).toList();
      }
    });
    _searchFocus.unfocus();
  }

  void _clearRecentSearches() => setState(() => _recentSearches = []);

  void _removeRecentSearch(String q) => setState(
    () => _recentSearches = _recentSearches.where((s) => s != q).toList(),
  );

  // ── 멀티플레이어 ──────────────────────────────────────────────

  /// 콘텐츠 탭 시 진입 방식 결정.
  /// max_players == 1: 혼자 플레이, max_players >= 2: 멀티 로비로 이동.
  Future<void> _handleContentTap(ContentSummary content) async {
    if (content.isMultiplayer) {
      await _startMultiGame(content.contentId, content.title);
    } else {
      await _startNewGame(content.contentId, coverImageUrl: content.thumbnailUrl ?? '');
    }
  }

  /// 내 작품 플레이(테스트 플레이) — 콘텐츠 상세에서 max_players를 확인해
  /// 2명 이상이면 멀티 로비로, 그 외에는 단일 플레이로 진입.
  Future<void> _handleMyWorkPlay(String contentId, String title) async {
    String coverImageUrl = '';
    try {
      final detail = await apiClient.getMyContentDetail(contentId);
      final maxPlayers = (detail['max_players'] as int?) ?? 1;
      coverImageUrl = detail['thumbnail_url'] as String? ?? '';
      if (maxPlayers > 1) {
        await _startMultiGame(contentId, title);
        return;
      }
    } catch (_) {}
    await _startNewGame(contentId, isMyContent: true, coverImageUrl: coverImageUrl);
  }

  /// 멀티 세션 생성 (호스트) — 로비 화면에서 방 생성 처리
  Future<void> _startMultiGame(String contentId, String contentTitle) async {
    if (!await ensureLoggedIn()) return;
    if (!mounted) return;
    ref.read(multiGameProvider.notifier).reset();
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MultiLobbyScreen(contentId: contentId)),
    );
    await _fullRefresh();
  }

  /// 방 코드 입력으로 참여 (참여자)
  Future<void> _showJoinSessionDialog() async {
    final controller = TextEditingController();
    final roomCode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).homeMultiSessionJoinTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: context.colors.textPrimary),
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).homeSessionIdHint,
            hintStyle: TextStyle(color: context.colors.textDisabled),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: context.colors.border),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: context.colors.accent),
            ),
          ),
          onSubmitted: (v) =>
              Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.accent,
            ),
            onPressed: () {
              final v = controller.text.trim();
              Navigator.pop(ctx, v.isEmpty ? null : v);
            },
            child: Text(
              AppLocalizations.of(context).homeJoinButton,
              style: TextStyle(color: context.colors.textPrimary),
            ),
          ),
        ],
      ),
    );
    controller.dispose();

    if (roomCode == null || !mounted) return;

    ref.read(multiGameProvider.notifier).reset();
    // 참여 여부를 미리 확인하지 않고 로비 화면으로 바로 전환해, 참여 처리는
    // MultiLobbyScreen 안에서(화면 전환 후) 로딩 표시와 함께 진행한다.
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MultiLobbyScreen(contentId: '', roomCode: roomCode),
      ),
    );
    await _fullRefresh();
  }

  /// 싱글플레이 시작 시 부를 이름 선택 다이얼로그.
  /// 기본 선택은 닉네임. "닫기"를 누르거나 뒤로가기로 닫으면 choice: 'cancel'을
  /// 반환하며(barrierDismissible: false라 배경 탭으로는 안 닫힘), 호출부는 이때
  /// 게임 시작 요청 자체를 보내지 않는다.
  Future<({String choice, String? customName})> _showNameChoiceDialog(
    String nickname,
  ) async {
    String selected = 'nickname';
    final customCtrl = TextEditingController();
    final result = await showDialog<({String choice, String? customName})>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: context.colors.cardBg,
          title: Text(
            AppLocalizations.of(context).homeNameChoiceTitle,
            style: TextStyle(color: context.colors.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'nickname',
                groupValue: selected,
                activeColor: context.colors.accent,
                onChanged: (v) =>
                    setDialogState(() => selected = v ?? 'nickname'),
                title: Text(
                  nickname.isEmpty
                      ? AppLocalizations.of(context).homeNameChoiceNickname
                      : '${AppLocalizations.of(context).homeNameChoiceNickname} ($nickname)',
                  style: TextStyle(color: context.colors.textPrimary),
                ),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'character',
                groupValue: selected,
                activeColor: context.colors.accent,
                onChanged: (v) =>
                    setDialogState(() => selected = v ?? 'character'),
                title: Text(
                  AppLocalizations.of(context).homeNameChoiceCharacter,
                  style: TextStyle(color: context.colors.textPrimary),
                ),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: 'custom',
                groupValue: selected,
                activeColor: context.colors.accent,
                onChanged: (v) =>
                    setDialogState(() => selected = v ?? 'custom'),
                title: Text(
                  '${AppLocalizations.of(context).homeNameChoiceCustom} '
                  '(${AppLocalizations.of(context).homeNameChoiceCustomGemNotice})',
                  style: TextStyle(color: context.colors.textPrimary),
                ),
              ),
              if (selected == 'custom')
                Padding(
                  padding: const EdgeInsets.only(left: 12, right: 12, top: 4),
                  child: TextField(
                    controller: customCtrl,
                    autofocus: true,
                    maxLength: 20,
                    style: TextStyle(color: context.colors.textPrimary),
                    decoration: InputDecoration(
                      hintText:
                          AppLocalizations.of(context).homeNameChoiceCustomHint,
                      hintStyle: TextStyle(color: context.colors.textDisabled),
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx, (
                  choice: 'cancel',
                  customName: null as String?,
                ));
              },
              child: Text(
                AppLocalizations.of(context).close,
                style: TextStyle(color: context.colors.textSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: context.colors.accent,
              ),
              onPressed: () {
                if (selected == 'custom' && customCtrl.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(ctx, (
                  choice: selected,
                  customName:
                      selected == 'custom' ? customCtrl.text.trim() : null,
                ));
              },
              child: Text(
                AppLocalizations.of(context).confirm,
                style: TextStyle(color: context.colors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
    customCtrl.dispose();
    return result ?? (choice: 'cancel', customName: null);
  }

  /// 새 게임 시작 — 항상 새 세션 생성
  Future<void> _startNewGame(
    String contentId, {
    bool isMyContent = false,
    String coverImageUrl = '',
  }) async {
    if (!await ensureLoggedIn()) return;
    if (!mounted) return;
    bool startingScreenPushed = false;
    try {
      // 이름 선택을 먼저 확정한 뒤에만 게임 시작(세션 생성)을 호출한다.
      // 팝업을 닫으면(취소) 아직 아무 요청도 나가지 않았으므로 되돌릴 것도 없다.
      final nickname = ref.read(userProvider).nickname;
      final nameChoice = await _showNameChoiceDialog(nickname);
      if (nameChoice.choice == 'cancel') return;

      // 이름 선택 직후 곧바로 화면 전환 — 커버 이미지 위에 첫 장면 준비 메시지를
      // 보여주고, 실제 세션 생성/장면 생성은 그 뒤에서 진행한다.
      if (!mounted) return;
      startingScreenPushed = true;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GameStartingScreen(coverImageUrl: coverImageUrl),
        ),
      ).ignore();

      // REST API로 게임 시작
      final result = await apiClient.startGame(
        contentId,
        1,
        isMyContent: isMyContent,
      );

      final sessionId = result['session_id'] as String?;
      var firstScene = result['first_scene'] as Map<String, dynamic>?;

      if (sessionId == null || sessionId.isEmpty) {
        throw Exception('Session ID not received');
      }

      if (!mounted) return;

      // 기본값(닉네임)과 다른 이름을 선택한 경우에만 표시용 장면을 다시 반영한다.
      if (nameChoice.choice != 'nickname') {
        try {
          final nameRes = await apiClient.setPlayerName(
            sessionId,
            nameChoice.choice,
            customName: nameChoice.customName,
          );
          if (nameRes['first_scene'] is Map) {
            firstScene = Map<String, dynamic>.from(nameRes['first_scene'] as Map);
          }
        } on DioException catch (e) {
          if (!mounted) return;
          if (e.error is ApiException &&
              (e.error as ApiException).statusCode == 402) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppLocalizations.of(context).homeNameChoiceGemInsufficient,
                ),
              ),
            );
          }
          // 이름 반영 실패는 게임 시작 자체를 막지 않고 기본 장면으로 계속 진행한다.
        }
      }

      if (!mounted) return;
      Navigator.pop(context); // 첫 장면 준비 화면 제거
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GameplayScreen(
            contentId: contentId,
            sessionId: sessionId,
            initialScene: firstScene,
            isMyContent: isMyContent,
          ),
        ),
      );
      await _fullRefresh();
    } on DioException catch (e) {
      if (!mounted) return;
      if (startingScreenPushed) Navigator.pop(context);
      if (e.error is ApiException) {
        final code = (e.error as ApiException).statusCode;
        if (code == 402) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const StoreScreen()),
          );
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
                ? (e.error as ApiException).localizedMessage(context)
                : AppLocalizations.of(context).homeGameStartFailed,
          ),
        ),
      );
    }
  }

  /// 이어하기 — /start 재호출 없이 session_id로 직접 이동.
  /// instanceId가 있으면 멀티플레이 세션. 이미 게임이 시작된 방(파티 확정)이면
  /// 로비를 거치지 않고 바로 이전 플레이 장면으로 복귀하고, 아직 대기 중인
  /// 방이면 로비로 이동한다.
  Future<void> _resumeWithSession(
    String sessionId,
    String contentId, {
    bool isMyContent = false,
    String? instanceId,
    String? partyId,
    String? roomStatus,
    String? coverImageUrl,
  }) async {
    if (instanceId != null && instanceId.isNotEmpty) {
      ref.read(multiGameProvider.notifier).reset();
      if (partyId != null && partyId.isNotEmpty && roomStatus != 'waiting') {
        final joined = await ref
            .read(multiGameProvider.notifier)
            .joinRoomById(instanceId);
        if (joined && mounted) {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MultiGameplayScreen(
                instanceId: instanceId,
                partyId: partyId,
                thumbnailUrl: coverImageUrl ?? '',
              ),
            ),
          );
          await _fullRefresh();
          return;
        }
        // joinRoomById 실패 시 로비에서 오류를 보여주도록 폴백한다.
      }
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              MultiLobbyScreen(contentId: contentId, instanceId: instanceId),
        ),
      );
      await _fullRefresh();
      return;
    }

    // 이어하기 로딩 화면 표시 (커버 이미지 없이)
    bool startingScreenPushed = false;
    if (mounted) {
      startingScreenPushed = true;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const GameStartingScreen(
            isResume: true,  // 이어하기 모드
          ),
        ),
      ).ignore();
    }

    // 최소 1초 로딩 연출
    await Future.delayed(const Duration(milliseconds: 1000));

    if (startingScreenPushed && mounted) {
      Navigator.pop(context); // 로딩 화면 닫기
    }

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameplayScreen(
          contentId: contentId,
          sessionId: sessionId,
          isMyContent: isMyContent,
        ),
      ),
    );
    await _fullRefresh();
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
        SnackBar(
          content: Text(
            AppLocalizations.of(context).homeGameSessionsLoadFailed,
          ),
        ),
      );
      return;
    }

    if (!mounted) return;
    final selectedSessionId = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).homeGameSlotFullTitle,
          style: TextStyle(color: context.colors.textPrimary, fontSize: 16),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).homeGameSlotFullContent,
                style: TextStyle(color: context.colors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...sessions.map((session) {
                        final sId = session['session_id'] as String? ?? '';
                        final title =
                            session['content_title'] as String? ??
                            session['title'] as String? ??
                            sId;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            title,
                            style: TextStyle(color: context.colors.textPrimary, fontSize: 14),
                          ),
                          subtitle: Text(
                            '${AppLocalizations.of(context).homeGameSlotLabel} ${session['slot'] ?? '-'}',
                            style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
                          ),
                          trailing: Icon(
                            Icons.delete_outline,
                            color: context.colors.error,
                          ),
                          onTap: () => Navigator.pop(ctx, sId),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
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
        SnackBar(
          content: Text(AppLocalizations.of(context).homeGameStartFailed),
        ),
      );
      return;
    }

    if (mounted) await _startNewGame(contentId);
  }

  Future<void> _confirmDeleteSession(String sessionId, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).homeGameDeleteTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).homeGameDeleteConfirm(title),
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).delete,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _deletingSessionId = sessionId;
    });
    try {
      await apiClient.deleteGameSession(sessionId);
      if (mounted) ref.invalidate(gameSessionsProvider);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).homeGameDeleteFailed),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _deletingSessionId = null;
        });
      }
    }
  }

  Future<void> _confirmDeleteMultiSession(String instanceId, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.cardBg,
        title: Text(
          AppLocalizations.of(context).homeGameDeleteTitle,
          style: TextStyle(color: context.colors.textPrimary),
        ),
        content: Text(
          AppLocalizations.of(context).homeGameDeleteConfirm(title),
          style: TextStyle(color: context.colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: TextStyle(color: context.colors.textTertiary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              AppLocalizations.of(context).delete,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _deletingSessionId = instanceId;
    });
    try {
      await apiClient.endMultiGame(instanceId);
      if (mounted) ref.invalidate(gameSessionsProvider);
    } catch (_) {
      // 인스턴스가 이미 없는 경우에도 목록 새로고침
      if (mounted) ref.invalidate(gameSessionsProvider);
    } finally {
      if (mounted) {
        setState(() {
          _deletingSessionId = null;
        });
      }
    }
  }

  Future<void> _blockContentOrAuthor(
    ContentSummary content, {
    required bool blockAuthor,
  }) async {
    if (!await ensureLoggedIn()) return;
    if (!mounted) return;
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
          blockAuthor ? l10n.blockUserConfirmDesc : l10n.blockContentConfirmDesc,
          style: TextStyle(color: context.colors.textSecondary),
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
      if (blockAuthor) {
        await apiClient.blockUser(content.authorUid);
        ref.read(userProvider.notifier).setUserBlocked(content.authorUid, true);
      } else {
        await apiClient.blockContent(content.contentId);
      }
      ref.invalidate(featuredContentsProvider);
      ref.invalidate(trendingContentsProvider);
      ref.invalidate(recentContentsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.blockSuccessMessage)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.blockFailed)),
        );
      }
    }
  }

  void _showContentOptions(BuildContext context, ContentSummary content) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.colors.cardBg,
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
                color: context.colors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Text(
                content.title,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 13,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Divider(color: context.colors.divider),
            if (!content.isMultiplayer)
              ListTile(
                leading: Icon(Icons.play_arrow, color: context.colors.accent),
                title: Text(
                  AppLocalizations.of(context).homeContentPlayAlone,
                  style: TextStyle(color: context.colors.textPrimary),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _runGameStart(() => _startNewGame(
                        content.contentId,
                        coverImageUrl: content.thumbnailUrl ?? '',
                      ));
                },
              ),
            ListTile(
              leading: Icon(Icons.group, color: context.colors.info),
              title: Text(
                AppLocalizations.of(context).homeContentPlayMulti,
                style: TextStyle(color: context.colors.textPrimary),
              ),
              subtitle: Text(
                AppLocalizations.of(context).homeContentPlayMultiSubtitle,
                style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(context);
                _runGameStart(
                    () => _startMultiGame(content.contentId, content.title));
              },
            ),
            ListTile(
              leading: Icon(Icons.flag_outlined, color: context.colors.error),
              title: Text(
                AppLocalizations.of(context).homeContentReport,
                style: TextStyle(color: context.colors.error),
              ),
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
            ListTile(
              leading: Icon(Icons.block, color: context.colors.error),
              title: Text(
                AppLocalizations.of(context).blockContentAction,
                style: TextStyle(color: context.colors.error),
              ),
              onTap: () {
                Navigator.pop(context);
                _blockContentOrAuthor(content, blockAuthor: false);
              },
            ),
            ListTile(
              leading: Icon(Icons.person_off_outlined, color: context.colors.error),
              title: Text(
                AppLocalizations.of(context).blockAuthorAction,
                style: TextStyle(color: context.colors.error),
              ),
              onTap: () {
                Navigator.pop(context);
                _blockContentOrAuthor(content, blockAuthor: true);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  /// 첫 진입 로딩인지. 아직 한 번도 값을 받지 못한 상태만 해당한다.
  ///
  /// - 당겨서 새로고침·재조회는 hasValue가 남아 있어 오버레이를 다시 띄우지 않는다
  ///   (기존 화면 위에 전체 로딩이 덮이면 새로고침 표시와 겹쳐 어색하다).
  /// - 오류로 끝난 프로바이더는 로딩이 아니므로 오버레이가 걷힌다. 유저 정보는
  ///   조건에 넣지 않는다 — 비로그인이거나 fetchMe가 실패하면 값이 영영 안 채워져
  ///   오버레이가 새로고침을 덮은 채 갇힌다.
  bool _isInitialLoading(
    AsyncValue featured,
    AsyncValue trending,
    AsyncValue sessions,
  ) {
    if (_searchQuery.isNotEmpty || _searchFocused) return false;
    bool pending(AsyncValue v) => v.isLoading && !v.hasValue;
    return pending(featured) || pending(trending) || pending(sessions);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final featuredAsync = ref.watch(featuredContentsProvider);
    final trendingAsync = ref.watch(trendingContentsProvider);
    final sessionsAsync = ref.watch(gameSessionsProvider);
    final initialLoading =
        _isInitialLoading(featuredAsync, trendingAsync, sessionsAsync);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).homeAppbarTitle),
        leadingWidth: 96,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.photo_library_outlined),
              tooltip: AppLocalizations.of(context).mediaLibraryTooltip,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MediaLibraryScreen()),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.group_add_outlined),
              tooltip: AppLocalizations.of(context).homeJoinSessionTooltip,
              onPressed: _showJoinSessionDialog,
            ),
          ],
        ),
        actions: const [CommonAppBarActions(showLibraryIcon: false)],
      ),
      // 크리에이터 스튜디오와 같은 구조다. 로딩 중 자식 폭이 0에 가까우면
      // Stack이 그만큼 줄어 오버레이가 좁게 나온다 — 여기서도 expand로 고정한다.
      body: Stack(
        fit: StackFit.expand,
        children: [
          RefreshIndicator(
            color: context.colors.accent,
            backgroundColor: context.colors.dialogBg,
            onRefresh: _fullRefresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_searchQuery.isNotEmpty)
                    _buildSearchResults(_searchQuery)
                  else if (_searchFocused || _recentSearches.isNotEmpty)
                    _buildSearchLanding()
                  else ...[
                    _buildLatestNoticeSection(),
                    _buildBanners(context, ref, user),
                    const SizedBox(height: 16),
                    _buildResumeSection(sessionsAsync),
                    _buildMyWorksSection(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Text(
                        AppLocalizations.of(context).homeFeaturedTitle,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: context.colors.info,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildFeaturedSection(context, featuredAsync),
                    const SizedBox(height: 32),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Text(
                        AppLocalizations.of(context).homeTrendingTitle,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: context.colors.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildTrendingSection(context, trendingAsync),
                    _buildRecentSection(),
                  ],
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: _buildSearchBar(),
                  ),
                ],
              ),
            ),
          ),
          // 첫 진입 로딩 — 섹션별 스켈레톤이 조각조각 뜨는 대신 전체 화면으로 덮는다.
          if (initialLoading)
            Positioned.fill(
              child: ColoredBox(
                color: context.colors.scaffoldBg,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: context.colors.accent),
                      const SizedBox(height: 16),
                      Text(
                        AppLocalizations.of(context).homeInitialLoading,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.colors.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // 게임 시작 진행 중 — 로딩 표시 (상단바)
          if (_starting)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: LinearProgressIndicator(
                  color: context.colors.accent,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // =========================================================================

  Widget _buildSearchBar() {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ContentSearchScreen(
            onPlay: (contentId) =>
                _runGameStart(() => _startNewGame(contentId)),
          ),
        ),
      ),
      child: AbsorbPointer(
        child: TextField(
          style: TextStyle(color: context.colors.textPrimary),
          decoration: InputDecoration(
            hintText: AppLocalizations.of(context).homeSearchPlaceholder,
            hintStyle: TextStyle(color: context.colors.textDisabled),
            prefixIcon: Icon(Icons.search, color: context.colors.textDisabled),
            filled: true,
            fillColor: context.colors.cardBgElevated,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            contentPadding: const EdgeInsets.symmetric(vertical: 0),
          ),
        ),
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
                Text(
                  AppLocalizations.of(context).homeRecentSearchesTitle,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton(
                  onPressed: _clearRecentSearches,
                  child: Text(
                    AppLocalizations.of(context).homeRecentSearchesClearAll,
                    style: TextStyle(color: context.colors.textDisabled, fontSize: 12),
                  ),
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
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.colors.cardBgElevated,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          q,
                          style: TextStyle(
                            color: context.colors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: () => _removeRecentSearch(q),
                          child: Icon(
                            Icons.close,
                            size: 14,
                            color: context.colors.textDisabled,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
          ],
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildResumeSection(
    AsyncValue<List<Map<String, dynamic>>> sessionsAsync,
  ) {
    if (!isLoggedIn()) return const SizedBox.shrink();
    final maxSlots = ref.read(userProvider).gameSlotLimit;
    final unreadAsync = ref.watch(multiUnreadCountsProvider);
    final unreadCounts = unreadAsync.value ?? <String, int>{};
    return sessionsAsync.when(
      loading: () => _buildResumeLoading(),
      error: (_, _) => const SizedBox.shrink(),
      data: (sessions) {
        // 게임 종료(룸 종료)된 멀티플레이 세션은 이어하기 목록에서 제외
        final visible = sessions.where((s) {
          final status =
              s['status'] as String? ?? s['room_status'] as String? ?? '';
          return status != 'ended';
        }).toList();
        return _buildResumeShell(visible.take(maxSlots).toList(), maxSlots, unreadCounts);
      },
    );
  }

  Widget _buildResumeLoading() {
    final maxSlots = ref.read(userProvider).gameSlotLimit;
    final slotCount = maxSlots > 0 ? maxSlots : 3;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Text(
            AppLocalizations.of(context).homeResumeSectionTitle,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.colors.warning.withValues(alpha: 0.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 90,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: slotCount,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) => Container(
              width: 200,
              decoration: BoxDecoration(
                color: context.colors.cardBgElevated.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.colors.divider.withValues(alpha: 0.3)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildResumeShell(List<Map<String, dynamic>> sessions, int maxSlots, Map<String, int> unreadCounts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Text(
            AppLocalizations.of(context).homeResumeSectionTitle,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.colors.warning,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 90,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: maxSlots,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              if (i < sessions.length) {
                return _buildResumeCard(sessions[i], unreadCounts);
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

  Widget _buildResumeCard(Map<String, dynamic> session, Map<String, int> unreadCounts) {
    final sessionId = session['session_id'] as String? ?? '';
    final contentId = session['content_id'] as String? ?? '';
    final isMyContent = session['is_my_content'] as bool? ?? false;
    final instanceId = session['instance_id'] as String?;
    final partyId = session['party_id'] as String?;
    final roomStatus = session['status'] as String?;
    final title =
        session['content_title'] as String? ??
        session['title'] as String? ??
        contentId;
    final turns =
        session['turn_count'] as int? ?? session['total_turns'] as int? ?? 0;
    final unread = instanceId != null ? (unreadCounts[instanceId] ?? 0) : 0;
    final hasRated = session['has_rated'] as bool? ?? true;
    final showReviewIcon = !hasRated && turns >= 10;
    final coverImageUrl = (session['cover_image_url'] ?? session['thumbnail_url']) as String?;

    return Container(
        width: 200,
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: context.colors.cardBgElevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: context.colors.warning.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => _runGameStart(() => _resumeWithSession(
                sessionId,
                contentId,
                isMyContent: isMyContent,
                instanceId: instanceId,
                partyId: partyId,
                roomStatus: roomStatus,
                coverImageUrl: coverImageUrl,
              )),
              child: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  instanceId != null ? Icons.groups : Icons.play_circle_filled,
                  color: context.colors.warning,
                  size: 32,
                ),
                if (unread > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: context.colors.error,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text(
                        unread > 99 ? '99+' : '$unread',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.colors.textPrimary, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
            ),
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
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '$turns ${AppLocalizations.of(context).homeTurnsProgress}',
                        style: TextStyle(color: context.colors.textTertiary, fontSize: 11),
                      ),
                      if (showReviewIcon) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.rate_review_outlined, color: context.colors.warning, size: 14),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => instanceId != null && instanceId.isNotEmpty
                  ? _confirmDeleteMultiSession(instanceId, title)
                  : _confirmDeleteSession(sessionId, title),
              child: Padding(
                padding: const EdgeInsets.all(4.0),
                child: (_deletingSessionId == sessionId || (instanceId != null && _deletingSessionId == instanceId))
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.colors.error,
                        ),
                      )
                    : Icon(Icons.close, color: context.colors.textDisabled, size: 18),
              ),
            ),
          ],
        ),
    );
  }

  Widget _buildEmptySlotCard(int slotNumber) {
    return Container(
      width: 200,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.colors.divider),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_circle_outline, color: context.colors.textHint, size: 28),
          const SizedBox(height: 4),
          Text(
            '${AppLocalizations.of(context).homeEmptySlotLabel} $slotNumber',
            style: TextStyle(color: context.colors.textHint, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(String q) {
    final searchAsync = ref.watch(contentSearchProvider(q));
    return searchAsync.when(
      loading: () => SizedBox(
        height: 200,
        child: Center(
          child: CircularProgressIndicator(color: context.colors.accent),
        ),
      ),
      error: (_, _) => SizedBox(
        height: 200,
        child: ErrorState(
          message: AppLocalizations.of(context).homeSearchResultsError,
          onRetry: () => ref.invalidate(contentSearchProvider(q)),
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return SizedBox(
            height: 200,
            child: EmptyState(
              icon: Icons.search_off,
              message: AppLocalizations.of(context).homeSearchResultsEmpty,
            ),
          );
        }
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: list.length,
          separatorBuilder: (_, _) => Divider(color: context.colors.divider),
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
                        errorWidget: (_, __, ___) => Icon(
                          Icons.broken_image,
                          color: context.colors.textHint,
                          size: 48,
                        ),
                      ),
                    )
                  : Icon(Icons.image, color: context.colors.textHint, size: 48),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      content.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.colors.textPrimary, fontSize: 14),
                    ),
                  ),
                  if (content.authorNickname.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Text(
                      '@${content.authorNickname}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.colors.textDisabled, fontSize: 11),
                    ),
                  ],
                ],
              ),
              subtitle: Text(
                content.synopsis,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.colors.textTertiary, fontSize: 12),
              ),
              trailing: Icon(
                Icons.play_arrow,
                color: context.colors.accent,
              ),
              onTap: () => _runGameStart(() => _handleContentTap(content)),
              onLongPress: () => _showContentOptions(context, content),
            );
          },
        );
      },
    );
  }

  Widget _buildDailyRewardBanner(BuildContext context, WidgetRef ref, UserState user) {
    final isClaimed = _isDailyClaimed(user);
    final canClaim = !isClaimed && !_claimingDailyCoin;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.accent.withValues(alpha: isClaimed ? 0.08 : 0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isClaimed ? context.colors.divider : context.colors.accent),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppLocalizations.of(context).homeDailyRewardTitle,
            style: TextStyle(
              fontSize: 16,
              color: isClaimed ? context.colors.textSecondary : context.colors.textPrimary,
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isClaimed ? context.colors.cardBgElevated : context.colors.accent,
              disabledBackgroundColor: context.colors.cardBgElevated,
            ),
            onPressed: canClaim
                ? () async {
                    setState(() => _claimingDailyCoin = true);
                    String? errorMessage;
                    try {
                      final res = await apiClient.getDailyCoin();
                      final notifier = ref.read(userProvider.notifier);
                      if (res['coin_balance'] != null) {
                        notifier.syncBalance(res['coin_balance'] as int);
                      }
                      notifier.markAttendanceClaimed();
                      // _claimedKstDate는 build()가 읽는 필드이므로 setState 안에서
                      // 갱신해야 배너가 즉시 다시 그려진다(수동 새로고침 없이 반영).
                      if (mounted) setState(_markClaimedAndScheduleReset);
                    } on DioException catch (e) {
                      final api = e.error is ApiException
                          ? e.error as ApiException
                          : null;
                      if (api != null && api.statusCode == 429) {
                        // 서버 기준 이미 수령 완료 — 배너를 완료 상태로 맞춘다.
                        ref.read(userProvider.notifier).markAttendanceClaimed();
                        if (mounted) setState(_markClaimedAndScheduleReset);
                      } else if (context.mounted) {
                        // 수령 실패 — 배너는 미수령 상태로 남겨 재시도할 수 있게 한다.
                        errorMessage = api?.localizedMessage(context);
                      }
                    } finally {
                      // setState는 State.mounted, context 사용은 해당 BuildContext의
                      // mounted로 각각 확인한다(여기 context는 State.context가 아닌
                      // 빌더 파라미터라 State.mounted가 올바른 가드가 아니다).
                      if (mounted) {
                        setState(() => _claimingDailyCoin = false);
                      }
                      if (errorMessage != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(errorMessage)),
                        );
                      }
                    }
                  }
                : null,
            child: _claimingDailyCoin
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    isClaimed
                        ? AppLocalizations.of(context).homeDailyRewardClaimed
                        : AppLocalizations.of(context).homeDailyRewardButton,
                    style: TextStyle(
                      color: isClaimed ? context.colors.textDisabled : Colors.white,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMissionBanner(BuildContext context) {
    return GestureDetector(
      onTap: () => showMissionSheet(context),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.colors.info.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.colors.info),
        ),
        child: Row(
          children: [
            Icon(Icons.flag, color: context.colors.info),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppLocalizations.of(context).homeMissionBanner,
                style: TextStyle(
                  fontSize: 14,
                  color: context.colors.textPrimary,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: context.colors.info,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBanners(BuildContext context, WidgetRef ref, UserState user) {
    // 기본값은 끄기 (유저 정보가 로드되기 전에는 모든 배너를 숨김)
    if (user.nickname.isEmpty) {
      return const SizedBox.shrink();
    }

    final activeBanners = <Widget>[];

    // 출석 체크 배너는 보상 수령 전까지만 노출하고, 수령 후에는 숨긴다.
    if (!_isDailyClaimed(user)) {
      activeBanners.add(_buildDailyRewardBanner(context, ref, user));
    }

    // 나머지 미션(플레이·광고·첫 콘텐츠·90점·전화 인증)은 미션 시트로 통합.
    activeBanners.add(_buildMissionBanner(context));

    if (activeBanners.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        children: [
          ...activeBanners.expand((banner) => [banner, const SizedBox(height: 10)]).toList()..removeLast()
        ],
      ),
    );
  }

  Widget _buildLatestNoticeSection() {
    if (_loadingNotice || _latestNotice == null) return const SizedBox.shrink();
    final isPinned = _latestNotice!['is_pinned'] as bool? ?? false;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NoticeDetailScreen(notice: _latestNotice!),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: context.colors.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isPinned
                  ? context.colors.error.withValues(alpha: 0.3)
                  : context.colors.divider,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isPinned ? Icons.campaign : Icons.notifications_none,
                color: isPinned ? context.colors.error : context.colors.accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _latestNotice!['title'] as String? ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isPinned ? FontWeight.bold : FontWeight.normal,
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NoticeListScreen(),
                    ),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppLocalizations.of(context).seeMore,
                      style: TextStyle(
                        fontSize: 11,
                        color: context.colors.textDisabled,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 14,
                      color: context.colors.textDisabled,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMyWorksSection() {
    if (!isLoggedIn()) return const SizedBox.shrink();

    final maxSlots = ref.read(userProvider).writingSlotLimit;

    // 로딩 중
    if (_myWorksLoading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              AppLocalizations.of(context).homeMyWorksSectionTitle,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: context.colors.info.withValues(alpha: 0.5),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 170,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              scrollDirection: Axis.horizontal,
              itemCount: maxSlots > 0 ? maxSlots : 3,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => Container(
                width: 140,
                decoration: BoxDecoration(
                  color: context.colors.cardBgElevated.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colors.divider.withValues(alpha: 0.3)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      );
    }

    // 데이터 로드 완료 - 빈 슬롯 포함해서 표시
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Text(
            AppLocalizations.of(context).homeMyWorksSectionTitle,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: context.colors.info,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 170,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: maxSlots,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              if (i < _myRegisteredWorks.length) {
                return _buildMyWorkCard(_myRegisteredWorks[i]);
              } else {
                return _buildEmptyWorkSlotCard(i + 1);
              }
            },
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
    final synopsis = work['synopsis'] as String? ?? '';
    final era = work['era'] as String? ?? '';
    final genre = work['genre'] as String? ?? '';
    final thumbnailUrl = work['thumbnail_url'] as String?;
    final isAdult = work['is_adult'] as bool? ?? false;
    final maxPlayers = (work['max_players'] as num?)?.toInt() ?? 1;
    final isPublished = (work['is_published'] as bool? ?? false) ||
        (work['status'] as String? ?? '') == 'published';
    final avgRating = (work['avg_rating'] as num?)?.toDouble() ?? 0.0;
    final ratingCount = (work['rating_count'] as num?)?.toInt() ?? 0;

    return Container(
      width: 140,
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.info.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(11),
              ),
              child: Stack(
                children: [
                  thumbnailUrl != null
                      ? CachedNetworkImage(
                          imageUrl: thumbnailUrl,
                          cacheKey: '${contentId}_thumb',
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          errorWidget: (_, __, ___) => Container(
                            width: double.infinity,
                            height: double.infinity,
                            color: context.colors.cardBgElevated,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.auto_stories,
                              color: context.colors.textHint,
                              size: 40,
                            ),
                          ),
                        )
                      : Container(
                          width: double.infinity,
                          height: double.infinity,
                          color: context.colors.cardBgElevated,
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.auto_stories,
                            color: context.colors.textHint,
                            size: 40,
                          ),
                        ),
                  if (isAdult)
                    const Positioned(
                      top: 6,
                      left: 6,
                      child: _AdultBadge(),
                    ),
                  if (maxPlayers > 1)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: _MultiplayerBadge(maxPlayers),
                    ),
                  if (!isPublished)
                    Positioned(
                      bottom: 6,
                      left: 6,
                      child: _PrivateBadge(),
                    ),
                  if (synopsis.isNotEmpty)
                    Positioned(
                      bottom: 6,
                      right: 6,
                      child: _DetailsBadge(
                        onTap: () {
                          setState(() => _selectedMyWorkId = contentId);
                          _showWorkIntroDialog(
                            title: title,
                            synopsis: synopsis,
                            onPlay: () => _handleMyWorkPlay(contentId, title),
                            thumbnailUrl: thumbnailUrl,
                            era: era,
                            genre: genre,
                            isAdult: isAdult,
                            maxPlayers: maxPlayers,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
            child: _AutoScrollTitle(
              text: title,
              active: _selectedMyWorkId == contentId,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (ratingCount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Icon(Icons.star, color: context.colors.warning, size: 12),
                  const SizedBox(width: 2),
                  Text(
                    '${avgRating.toStringAsFixed(1)} ($ratingCount)',
                    style: TextStyle(color: context.colors.textTertiary, fontSize: 10),
                  ),
                ],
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
                      builder: (_) => UGCCreationScreen(contentId: contentId),
                    ),
                  ).then((_) => _loadRegisteredWorks()),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: context.colors.info.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.edit_outlined,
                      color: context.colors.info,
                      size: 18,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => _runGameStart(
                      () => _handleMyWorkPlay(contentId, title)),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: context.colors.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.play_arrow,
                      color: context.colors.accent,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyWorkSlotCard(int slotNumber) {
    return Container(
      width: 140,
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.divider),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_circle_outline, color: context.colors.textHint, size: 32),
          const SizedBox(height: 8),
          Text(
            '${AppLocalizations.of(context).homeEmptySlotLabel} $slotNumber',
            style: TextStyle(color: context.colors.textHint, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturedSection(
    BuildContext context,
    AsyncValue<List<ContentSummary>> asyncValue,
  ) {
    return asyncValue.when(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Container(
          height: 220,
          decoration: BoxDecoration(
            color: context.colors.cardBgElevated.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.colors.divider.withValues(alpha: 0.3)),
          ),
        ),
      ),
      error: (err, _) => SizedBox(
        height: 220,
        child: ErrorState(
          message: AppLocalizations.of(context).homeFeaturedLoadFailed,
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: EmptyState(
              icon: Icons.auto_awesome,
              message: AppLocalizations.of(context).homeFeaturedNoData,
            ),
          );
        }

        final content = list.first;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: GestureDetector(
            onTap: () => _runGameStart(() => _handleContentTap(content)),
            onLongPress: () => _showContentOptions(context, content),
            child: Stack(
              children: [
                Container(
                  height: 220,
                  decoration: BoxDecoration(
                    color: context.colors.cardBgElevated,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.colors.info, width: 2),
                    image: content.thumbnailUrl != null
                        ? DecorationImage(
                            image: NetworkImage(content.thumbnailUrl!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      if (content.thumbnailUrl == null)
                        Center(
                          child: Icon(Icons.auto_stories, color: context.colors.textHint, size: 64),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _AutoScrollTitle(
                                text: content.title,
                                active: _selectedFeaturedId == content.contentId,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: context.colors.textPrimary,
                                  shadows: const [Shadow(color: Colors.black, blurRadius: 10)],
                                ),
                              ),
                              if (content.authorNickname.isNotEmpty)
                                Text(
                                  '@${content.authorNickname}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.colors.textSecondary,
                                    shadows: const [Shadow(color: Colors.black, blurRadius: 6)],
                                  ),
                                ),
                              const SizedBox(height: 4),
                              Text(
                                '${AppLocalizations.of(context).homeFeaturedEvalScore} ${content.evalScore}',
                                style: TextStyle(
                                  color: context.colors.info,
                                  fontWeight: FontWeight.bold,
                                  shadows: const [Shadow(color: Colors.black, blurRadius: 5)],
                                ),
                              ),
                              if (content.authorIsProCreator && content.ratingCount > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Row(
                                    children: [
                                      Icon(Icons.star, color: context.colors.warning, size: 14),
                                      const SizedBox(width: 3),
                                      Text(
                                        '${content.avgRating.toStringAsFixed(1)} (${content.ratingCount})',
                                        style: TextStyle(
                                          color: context.colors.textSecondary,
                                          fontSize: 11,
                                          shadows: const [Shadow(color: Colors.black, blurRadius: 6)],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (content.isAdult)
                  const Positioned(
                    top: 10,
                    left: 10,
                    child: _AdultBadge(),
                  ),
                if (content.isMultiplayer)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _MultiplayerBadge(content.maxPlayers),
                  ),
                if (content.synopsis.isNotEmpty)
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: _DetailsBadge(
                      onTap: () {
                        setState(() => _selectedFeaturedId = content.contentId);
                        _showWorkIntroDialog(
                          title: content.title,
                          synopsis: content.synopsis,
                          onPlay: () => _handleContentTap(content),
                          thumbnailUrl: content.thumbnailUrl,
                          era: content.era,
                          genre: content.genre,
                          isAdult: content.isAdult,
                          maxPlayers: content.maxPlayers,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTrendingSection(
    BuildContext context,
    AsyncValue<List<ContentSummary>> asyncValue,
  ) {
    return asyncValue.when(
      loading: () => SizedBox(
        height: 170,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          scrollDirection: Axis.horizontal,
          itemCount: 4,
          separatorBuilder: (_, _) => const SizedBox(width: 16),
          itemBuilder: (context, i) => Container(
            width: 140,
            decoration: BoxDecoration(
              color: context.colors.cardBgElevated.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.colors.divider.withValues(alpha: 0.3)),
            ),
          ),
        ),
      ),
      error: (_, _) => SizedBox(
        height: 170,
        child: ErrorState(
          message: AppLocalizations.of(context).homeTrendingLoadFailed,
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: EmptyState(
              icon: Icons.local_fire_department,
              message: AppLocalizations.of(context).homeTrendingNoData,
            ),
          );
        }

        return SizedBox(
          height: 170,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            scrollDirection: Axis.horizontal,
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final content = list[index];
              return GestureDetector(
                onTap: () => _runGameStart(() => _handleContentTap(content)),
                onLongPress: () => _showContentOptions(context, content),
                child: Container(
                  width: 140,
                  decoration: BoxDecoration(
                    color: context.colors.cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.colors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: context.colors.cardBgElevated,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(11),
                                ),
                                image: content.thumbnailUrl != null
                                    ? DecorationImage(
                                        image: NetworkImage(content.thumbnailUrl!),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                              ),
                              child: content.thumbnailUrl == null
                                  ? Center(
                                      child: Icon(Icons.auto_stories, color: context.colors.textHint, size: 40),
                                    )
                                  : null,
                            ),
                            if (content.isAdult)
                              const Positioned(
                                top: 6,
                                left: 6,
                                child: _AdultBadge(),
                              ),
                            if (content.isMultiplayer)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: _MultiplayerBadge(content.maxPlayers),
                              ),
                            if (content.synopsis.isNotEmpty)
                              Positioned(
                                bottom: 6,
                                right: 6,
                                child: _DetailsBadge(
                                  onTap: () {
                                    setState(() => _selectedTrendingId = content.contentId);
                                    _showWorkIntroDialog(
                                      title: content.title,
                                      synopsis: content.synopsis,
                                      onPlay: () => _handleContentTap(content),
                                      thumbnailUrl: content.thumbnailUrl,
                                      era: content.era,
                                      genre: content.genre,
                                      isAdult: content.isAdult,
                                      maxPlayers: content.maxPlayers,
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _AutoScrollTitle(
                              text: content.title,
                              active: _selectedTrendingId == content.contentId,
                              style: TextStyle(
                                color: context.colors.textPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            if (content.authorNickname.isNotEmpty)
                              Text(
                                '@${content.authorNickname}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.colors.textDisabled,
                                  fontSize: 11,
                                ),
                              ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(
                                  Icons.play_arrow,
                                  color: context.colors.accent,
                                  size: 14,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${content.playCount}${AppLocalizations.of(context).homeTrendingPlays}',
                                  style: TextStyle(
                                    color: context.colors.textTertiary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                            if (content.authorIsProCreator && content.ratingCount > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Row(
                                  children: [
                                    Icon(Icons.star, color: context.colors.warning, size: 14),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${content.avgRating.toStringAsFixed(1)} (${content.ratingCount})',
                                      style: TextStyle(color: context.colors.textTertiary, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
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

  Widget _buildRecentSection() {
    final recentAsync = ref.watch(recentContentsProvider);
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              '🆕 ${AppLocalizations.of(context).homeRecentContentsTitle}',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: context.colors.info,
              ),
            ),
          ),
          const SizedBox(height: 12),
          recentAsync.when(
            loading: () => SizedBox(
              height: 170,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                scrollDirection: Axis.horizontal,
                itemCount: 4,
                separatorBuilder: (_, _) => const SizedBox(width: 16),
                itemBuilder: (context, i) => Container(
                  width: 140,
                  decoration: BoxDecoration(
                    color: context.colors.cardBgElevated.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.colors.divider.withValues(alpha: 0.3)),
                  ),
                ),
              ),
            ),
            error: (_, _) => SizedBox(
              height: 170,
              child: ErrorState(
                message: AppLocalizations.of(context).homeRecentLoadFailed,
              ),
            ),
            data: (list) {
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: EmptyState(
                    icon: Icons.new_releases_outlined,
                    message: AppLocalizations.of(context).homeRecentNoData,
                  ),
                );
              }

              return SizedBox(
                height: 170,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  scrollDirection: Axis.horizontal,
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (context, index) {
                    final content = list[index];
                    return GestureDetector(
                      onTap: () =>
                          _runGameStart(() => _handleContentTap(content)),
                      onLongPress: () => _showContentOptions(context, content),
                      child: Container(
                        width: 140,
                        decoration: BoxDecoration(
                          color: context.colors.cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.colors.divider),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(11),
                                    ),
                                    child: content.thumbnailUrl != null
                                        ? CachedNetworkImage(
                                            imageUrl: content.thumbnailUrl!,
                                            width: double.infinity,
                                            height: double.infinity,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, _, _) => Container(
                                              color: context.colors.cardBgElevated,
                                              alignment: Alignment.center,
                                              child: Icon(
                                                Icons.auto_stories,
                                                color: context.colors.textHint,
                                                size: 40,
                                              ),
                                            ),
                                          )
                                        : Container(
                                            width: double.infinity,
                                            height: double.infinity,
                                            color: context.colors.cardBgElevated,
                                            alignment: Alignment.center,
                                            child: Icon(
                                              Icons.auto_stories,
                                              color: context.colors.textHint,
                                              size: 40,
                                            ),
                                          ),
                                  ),
                                  if (content.isAdult)
                                    const Positioned(
                                      top: 6,
                                      left: 6,
                                      child: _AdultBadge(),
                                    ),
                                  if (content.isMultiplayer)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: _MultiplayerBadge(content.maxPlayers),
                                    ),
                                  if (content.synopsis.isNotEmpty)
                                    Positioned(
                                      bottom: 6,
                                      right: 6,
                                      child: _DetailsBadge(
                                        onTap: () {
                                          setState(() => _selectedRecentId = content.contentId);
                                          _showWorkIntroDialog(
                                            title: content.title,
                                            synopsis: content.synopsis,
                                            onPlay: () => _handleContentTap(content),
                                            thumbnailUrl: content.thumbnailUrl,
                                            era: content.era,
                                            genre: content.genre,
                                            isAdult: content.isAdult,
                                            maxPlayers: content.maxPlayers,
                                          );
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _AutoScrollTitle(
                                    text: content.title,
                                    active: _selectedRecentId == content.contentId,
                                    style: TextStyle(
                                      color: context.colors.textPrimary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  if (content.authorNickname.isNotEmpty)
                                    Text(
                                      '@${content.authorNickname}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.colors.textDisabled,
                                        fontSize: 11,
                                      ),
                                    ),
                                  if (content.authorIsProCreator && content.ratingCount > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Row(
                                        children: [
                                          Icon(Icons.star, color: context.colors.warning, size: 14),
                                          const SizedBox(width: 3),
                                          Text(
                                            '${content.avgRating.toStringAsFixed(1)} (${content.ratingCount})',
                                            style: TextStyle(color: context.colors.textTertiary, fontSize: 11),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
