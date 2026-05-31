import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';
import 'store_screen.dart';

/// AI 이미지 생성 화면
/// - 캐릭터 이미지: 1보석 (characterId != null)
/// - 커버 이미지: 1보석 (isCover == true)
/// - 배경 이미지: 1보석 (characterId == null, isCover == false)
class ImageGenerationScreen extends ConsumerStatefulWidget {
  final String contentId;
  final String? characterId;
  final String? defaultPrompt;
  final bool isCover;
  /// 커버 모드: 선택 가능한 캐릭터 목록. 각 항목: {id, name, imageUrl?}
  final List<Map<String, dynamic>> coverCharacters;

  const ImageGenerationScreen({
    super.key,
    required this.contentId,
    this.characterId,
    this.defaultPrompt,
    this.isCover = false,
    this.coverCharacters = const [],
  });

  @override
  ConsumerState<ImageGenerationScreen> createState() =>
      _ImageGenerationScreenState();
}

class _ImageGenerationScreenState extends ConsumerState<ImageGenerationScreen> {
  final TextEditingController _promptCtrl = TextEditingController();
  String _style = 'anime';
  bool _isLoading = false;
  bool _isLoadingPrompt = false;
  Map<String, dynamic>? _result;
  List<Map<String, dynamic>> _styles = const [];

  /// 커버 모드: 선택된 캐릭터 ID 순서 목록 (순서 = 중요도)
  final List<String> _selectedCharIds = [];

  @override
  void initState() {
    super.initState();
    _promptCtrl.text = widget.defaultPrompt ?? '';
    _promptCtrl.addListener(_onPromptChanged);
    _loadStyles();
    _loadDefaultPrompt();
  }

  @override
  void dispose() {
    _promptCtrl.removeListener(_onPromptChanged);
    _promptCtrl.dispose();
    super.dispose();
  }

  void _onPromptChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDefaultPrompt() async {
    // 호출자가 이미 프롬프트를 전달했으면 덮어쓰지 않음
    if (widget.defaultPrompt != null && widget.defaultPrompt!.isNotEmpty) return;
    setState(() => _isLoadingPrompt = true);
    try {
      final type = widget.isCover
          ? 'cover'
          : (widget.characterId != null ? 'character' : 'background');
      final res = await apiClient.getSuggestedPrompt(
        type: type,
        contentId: widget.contentId,
        characterId: widget.characterId,
      );
      final prompt = res['prompt'] as String? ?? '';
      // 사용자가 아직 아무것도 입력하지 않은 경우에만 기본값 적용
      if (mounted && _promptCtrl.text.isEmpty && prompt.isNotEmpty) {
        _promptCtrl.text = prompt;
      }
    } catch (_) {
      // 실패해도 무시 — 사용자가 직접 입력 가능
    } finally {
      if (mounted) setState(() => _isLoadingPrompt = false);
    }
  }

  Future<void> _loadStyles() async {
    try {
      final res = await apiClient.getImageStyles();
      final list = (res['styles'] as List?) ?? [];
      if (mounted) {
        setState(() => _styles = list.cast<Map<String, dynamic>>());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _styles = const [
          {'id': 'anime', 'label': '애니'},
          {'id': 'webtoon', 'label': '웹툰'},
          {'id': 'semi_realistic', 'label': '세미리얼'},
          {'id': 'realistic', 'label': '리얼'},
        ]);
      }
    }
  }

  Future<void> _generate() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _result = null;
    });

    try {
      Map<String, dynamic> res;
      if (widget.isCover) {
        res = await apiClient.generateCoverImage(
          widget.contentId,
          characterIds: _selectedCharIds,
          style: _style,
          promptOverride: _promptCtrl.text.trim().isEmpty
              ? null
              : _promptCtrl.text.trim(),
        );
        final url =
            res['thumbnail_url'] as String? ?? res['image_url'] as String? ?? '';
        res = {...res, 'image_url': url};
      } else {
        final isCharacter =
            widget.characterId != null && widget.characterId!.isNotEmpty;
        final payload = <String, dynamic>{
          'content_id': widget.contentId,
          'target': isCharacter ? 'character' : 'background',
          'style': _style,
          if (isCharacter) 'character_id': widget.characterId,
          if (_promptCtrl.text.trim().isNotEmpty)
            'prompt_override': _promptCtrl.text.trim(),
        };
        res = await apiClient.generateImage(payload);
      }

      ref.read(userProvider.notifier).fetchMe();
      if (mounted) setState(() => _result = res);
    } on DioException catch (e) {
      if (!mounted) return;
      String msg = '이미지 생성에 실패했습니다.';
      int? code;
      if (e.error is ApiException) {
        final apiErr = e.error as ApiException;
        msg = apiErr.message;
        code = apiErr.statusCode;
      }
      if (code == 402) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF1E1E1E),
            title: const Text('보석이 부족합니다',
                style: TextStyle(color: Colors.white)),
            content: const Text(
              '이미지 생성에는 1보석이 필요합니다. 상점에서 충전해 주세요.',
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('취소', style: TextStyle(color: Colors.white54)),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const StoreScreen()));
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purpleAccent),
                child: const Text('충전하기'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final isCharacter = widget.characterId != null;
    final String title = widget.isCover
        ? '커버 이미지 생성'
        : isCharacter
            ? '캐릭터 이미지 생성'
            : '배경 이미지 생성';

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(title, style: const TextStyle(color: Colors.white)),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('💎 ${user.gems}',
                  style: const TextStyle(
                      color: Colors.cyanAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 14)),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 화풍 선택 ──────────────────────────────────────
            const Text('화풍 선택',
                style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _styles.map((s) {
                final id = s['id'] as String? ?? '';
                final label = s['label'] as String? ?? id;
                final isSelected = _style == id;
                return ChoiceChip(
                  label: Text(label),
                  selected: isSelected,
                  selectedColor: Colors.purpleAccent,
                  backgroundColor: const Color(0xFF1E1E2C),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Colors.white70,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                  onSelected: (_) => setState(() => _style = id),
                );
              }).toList(),
            ),

            // ── 커버 캐릭터 선택 ───────────────────────────────
            if (widget.isCover && widget.coverCharacters.isNotEmpty) ...[
              const SizedBox(height: 24),
              Row(
                children: [
                  const Text('캐릭터 선택',
                      style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.bold)),
                  const Text(' (최대 3명)',
                      style:
                          TextStyle(color: Colors.white38, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                '선택 순서가 중심 캐릭터 우선순위에 반영됩니다. 선택 없으면 배경 위주 생성.',
                style: TextStyle(color: Colors.white38, fontSize: 11),
              ),
              const SizedBox(height: 6),
              ...widget.coverCharacters
                  .map((c) => _buildCharRow(c))
                  .toList(),
            ],

            // ── 프롬프트 ───────────────────────────────────────
            const SizedBox(height: 24),
            Row(
              children: [
                Text(
                  widget.isCover ? '배경/분위기 직접 입력' : '프롬프트',
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.bold),
                ),
                const Text(' (선택)',
                    style:
                        TextStyle(color: Colors.white38, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              widget.isCover
                  ? '비워두면 선택 캐릭터 외형과 콘텐츠 정보로 자동 생성됩니다.'
                  : '비워두면 캐릭터 정보를 기반으로 자동 생성됩니다.',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
            if (widget.isCover &&
                _promptCtrl.text.isNotEmpty &&
                _selectedCharIds.isNotEmpty) ...[
              const SizedBox(height: 4),
              const Text(
                '⚠️ 직접 입력 시 캐릭터 설정은 무시됩니다.',
                style:
                    TextStyle(color: Colors.orangeAccent, fontSize: 11),
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _promptCtrl,
              maxLength: 500,
              maxLines: 3,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: _isLoadingPrompt
                    ? 'AI가 프롬프트를 생성 중...'
                    : widget.isCover
                        ? '예: 달빛 아래 고성, 안개 낀 숲 속 탐험가'
                        : isCharacter
                            ? '예: 빨간 머리, 검은 눈동자, 검은 망토'
                            : '예: 황량한 사막, 일몰',
                hintStyle:
                    const TextStyle(color: Colors.white24, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF1E1E1E),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffix: _isLoadingPrompt
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white38),
                      )
                    : null,
              ),
            ),

            // ── 생성 버튼 ──────────────────────────────────────
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _generate,
                icon: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.auto_awesome, color: Colors.white),
                label: Text(
                  _isLoading ? '생성 중... (10~30초)' : '이미지 생성 (💎 1)',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purpleAccent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (_result != null) _buildResult(),
          ],
        ),
      ),
    );
  }

  Widget _buildCharRow(Map<String, dynamic> c) {
    final id = c['id'] as String? ?? '';
    final name = c['name'] as String? ?? '';
    final imageUrl = c['imageUrl'] as String?;
    final orderIdx = _selectedCharIds.indexOf(id);
    final isSelected = orderIdx >= 0;
    final maxReached = !isSelected && _selectedCharIds.length >= 3;

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: imageUrl != null && imageUrl.isNotEmpty
                ? CachedNetworkImage(
                    imageUrl: imageUrl,
                    cacheKey: id,
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _charPlaceholder(),
                  )
                : _charPlaceholder(),
          ),
          if (isSelected)
            Positioned(
              right: -4,
              top: -4,
              child: Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  color: Colors.purpleAccent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${orderIdx + 1}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
      title: Text(
        name,
        style: TextStyle(
          color: maxReached ? Colors.white24 : Colors.white,
          fontSize: 14,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle, color: Colors.purpleAccent)
          : Icon(Icons.radio_button_unchecked,
              color: maxReached ? Colors.white12 : Colors.white38),
      onTap: maxReached
          ? null
          : () => setState(() {
                if (isSelected) {
                  _selectedCharIds.remove(id);
                } else {
                  _selectedCharIds.add(id);
                }
              }),
    );
  }

  Widget _charPlaceholder() => Container(
        width: 40,
        height: 40,
        color: Colors.white12,
        child:
            const Icon(Icons.person, color: Colors.white38, size: 24),
      );

  Widget _buildResult() {
    final imageUrl = _result?['image_url'] as String? ?? '';
    final isCached = _result?['is_cached'] == true;
    final gemBalance = _result?['gem_balance'] as int?;
    final aspectRatio =
        widget.characterId != null ? 832.0 / 1216.0 : 1216.0 / 832.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isCached ? '✨ 캐시 힌트 (보석 차감 없음)' : '✅ 새로 생성됨 (1💎 차감)',
          style: TextStyle(
            color: isCached ? Colors.cyanAccent : Colors.greenAccent,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (gemBalance != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('현재 잔액: 💎 $gemBalance',
                style: const TextStyle(
                    color: Colors.white54, fontSize: 12)),
          ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: imageUrl.isEmpty
                ? Container(
                    color: Colors.black26,
                    child: const Center(
                      child: Icon(Icons.broken_image,
                          color: Colors.white38, size: 64),
                    ),
                  )
                : CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      color: Colors.black26,
                      child: const Center(
                        child: CircularProgressIndicator(
                            color: Colors.purpleAccent),
                      ),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      color: Colors.black26,
                      child: const Center(
                        child: Icon(Icons.error_outline,
                            color: Colors.redAccent, size: 64),
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _generate,
                icon: const Icon(Icons.refresh, color: Colors.white70),
                label: const Text('다시 생성',
                    style: TextStyle(color: Colors.white70)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.white24),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pop(context, imageUrl),
                icon: const Icon(Icons.check),
                label: const Text('이 이미지 사용'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purpleAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
