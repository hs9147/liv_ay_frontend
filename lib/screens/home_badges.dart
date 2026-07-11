part of 'home_screen.dart';

// ─────────────────────────────────────────────────────────────────────────
// 콘텐츠 카드 뱃지 + 자동 스크롤 타이틀 위젯
// home_screen.dart 에서 그대로 분리 (동작 변경 없음)
// ─────────────────────────────────────────────────────────────────────────

/// 성인용(`is_adult`) 콘텐츠 썸네일에 표시하는 뱃지.
class _AdultBadge extends StatelessWidget {
  const _AdultBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: context.colors.error.withOpacity(0.85),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'R',
        style: TextStyle(
          color: AppColors.dark.textPrimary,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 비공개 콘텐츠 썸네일에 표시하는 뱃지.
class _PrivateBadge extends StatelessWidget {
  const _PrivateBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: context.colors.appBarBg.withOpacity(0.75),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        AppLocalizations.of(context).private,
        style: TextStyle(
          color: context.colors.textSecondary,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 멀티플레이 콘텐츠(`max_players > 1`) 썸네일에 표시하는 인원수 뱃지.
class _MultiplayerBadge extends StatelessWidget {
  final int maxPlayers;

  const _MultiplayerBadge(this.maxPlayers);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: context.colors.appBarBg.withOpacity(0.54),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.people, color: context.colors.textPrimary, size: 11),
          const SizedBox(width: 2),
          Text(
            '$maxPlayers',
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// 콘텐츠 자세히 팝업에 표시하는 시대배경(era) 뱃지.
class _EraBadge extends StatelessWidget {
  final String era;

  const _EraBadge(this.era);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: context.colors.appBarBg.withOpacity(0.54),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        era,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 콘텐츠 자세히 팝업에 표시하는 장르(genre) 뱃지.
class _GenreBadge extends StatelessWidget {
  final String genre;

  const _GenreBadge(this.genre);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: context.colors.accent.withOpacity(0.3),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        genre,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 콘텐츠 썸네일 우하단에 표시하는 "자세히" 뱃지. 탭하면 해당 항목을
/// 선택 상태로 만들고(제목 자동 스크롤 대상) 작품 소개 팝업을 띄운다.
class _DetailsBadge extends StatelessWidget {
  final VoidCallback onTap;

  const _DetailsBadge({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: context.colors.appBarBg.withOpacity(0.7),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.info_outline, color: context.colors.textPrimary, size: 11),
            const SizedBox(width: 2),
            Text(
              AppLocalizations.of(context).homeDetailsBadge,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 평소에는 1줄 말줄임으로 표시하다가, [active]가 true이고 텍스트가 넘칠 때만
/// 좌우로 자동 스크롤(마퀴)한다. 넘치지 않으면 [active] 여부와 상관없이
/// 정적으로 표시된다.
class _AutoScrollTitle extends StatefulWidget {
  final String text;
  final TextStyle style;
  final bool active;

  const _AutoScrollTitle({
    required this.text,
    required this.style,
    required this.active,
  });

  @override
  State<_AutoScrollTitle> createState() => _AutoScrollTitleState();
}

class _AutoScrollTitleState extends State<_AutoScrollTitle> {
  final _scrollController = ScrollController();
  int _loopToken = 0;

  @override
  void initState() {
    super.initState();
    if (widget.active) _startLoop();
  }

  @override
  void didUpdateWidget(covariant _AutoScrollTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _startLoop();
    } else if (!widget.active && oldWidget.active) {
      _loopToken++;
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    }
  }

  void _startLoop() {
    final token = ++_loopToken;
    WidgetsBinding.instance.addPostFrameCallback((_) => _runLoop(token));
  }

  Future<void> _runLoop(int token) async {
    if (!mounted || token != _loopToken || !_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return; // 넘치지 않으면 스크롤할 필요 없음

    await Future.delayed(const Duration(milliseconds: 700));
    while (mounted && token == _loopToken) {
      await _scrollController.animateTo(
        maxExtent,
        duration: Duration(milliseconds: (maxExtent * 25).clamp(800, 6000).round()),
        curve: Curves.linear,
      );
      if (!mounted || token != _loopToken) return;
      await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted || token != _loopToken) return;
      await _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
      );
      if (!mounted || token != _loopToken) return;
      await Future.delayed(const Duration(milliseconds: 900));
    }
  }

  @override
  void dispose() {
    _loopToken++;
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) {
      return Text(
        widget.text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: widget.style,
      );
    }
    return SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Text(widget.text, maxLines: 1, softWrap: false, style: widget.style),
    );
  }
}
