import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../providers/user_provider.dart';
import 'store_screen.dart';

/// AI 이미지 생성 화면
/// - 캐릭터 이미지: 1보석 (character_id != null)
/// - 커버 이미지: 1보석 (isCover == true)
/// - 배경 이미지: 1보석 (characterId == null, isCover == false)
class ImageGenerationScreen extends ConsumerStatefulWidget {
  final String contentId;
  final String? characterId;
  final String? defaultPrompt;
  final bool isCover;
  final List<String> coverCharacterIds;

  const ImageGenerationScreen({
    super.key,
    required this.contentId,
    this.characterId,
    this.defaultPrompt,
    this.isCover = false,
    this.coverCharacterIds = const [],
  });

  @override
  ConsumerState<ImageGenerationScreen> createState() =>
      _ImageGenerationScreenState();
}

class _ImageGenerationScreenState extends ConsumerState<ImageGenerationScreen> {
  final TextEditingController _promptCtrl = TextEditingController();
  String _style = 'anime';
  bool _isLoading = false;
  Map<String, dynamic>? _result;
  List<Map<String, dynamic>> _styles = const [];

  @override
  void initState() {
    super.initState();
    _promptCtrl.text = widget.defaultPrompt ?? '';
    _loadStyles();
  }

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStyles() async {
    try {
      final res = await apiClient.getImageStyles();
      final list = (res['styles'] as List?) ?? [];
      if (mounted) {
        setState(() {
          _styles = list.cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {
      _styles = const [
        {'id': 'anime', 'label': '애니메이션'},
        {'id': 'watercolor', 'label': '수채화'},
        {'id': 'sketch', 'label': '스케치'},
        {'id': 'realistic', 'label': '실사'},
      ];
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
          characterIds: widget.coverCharacterIds,
          style: _style,
          promptOverride: _promptCtrl.text.trim().isEmpty
              ? null
              : _promptCtrl.text.trim(),
        );
        final url = res['thumbnail_url'] as String? ?? res['image_url'] as String? ?? '';
        res = {...res, 'image_url': url};
      } else {
        final payload = <String, dynamic>{
          'content_id': widget.contentId,
          'target': widget.characterId != null ? 'character' : 'background',
          'style': _style,
          if (widget.characterId != null) 'character_id': widget.characterId,
          if (_promptCtrl.text.trim().isNotEmpty)
            'prompt_override': _promptCtrl.text.trim(),
        };
        res = await apiClient.generateImage(payload);
      }

      ref.read(userProvider.notifier).fetchMe();

      if (mounted) {
        setState(() => _result = res);
      }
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
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const StoreScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purpleAccent),
                child: const Text('충전하기'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final isCharacter = widget.characterId != null;
    final String title;
    if (widget.isCover) {
      title = '커버 이미지 생성';
    } else if (isCharacter) {
      title = '캐릭터 이미지 생성';
    } else {
      title = '배경 이미지 생성';
    }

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
            const SizedBox(height: 24),
            // 커버 모드: 선택된 캐릭터 수 표시
            if (widget.isCover) ...[
              Row(
                children: [
                  const Icon(Icons.people_outline, color: Colors.white38, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    widget.coverCharacterIds.isEmpty
                        ? '캐릭터 없이 생성'
                        : '선택된 캐릭터: ${widget.coverCharacterIds.length}명',
                    style: const TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            const Text('프롬프트 (선택)',
                style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              widget.isCover
                  ? '비워두면 콘텐츠 설정과 캐릭터 외형을 기반으로 자동 생성됩니다.'
                  : '비워두면 캐릭터 정보를 기반으로 자동 생성됩니다.',
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
            if (widget.isCover) ...[
              const SizedBox(height: 4),
              const Text(
                '⚠️ 프롬프트를 입력하면 캐릭터 선택이 무시됩니다.',
                style: TextStyle(color: Colors.orangeAccent, fontSize: 11),
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _promptCtrl,
              maxLength: 500,
              maxLines: 3,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: widget.isCover
                    ? '예: 달빛 아래 고성, 안개 낀 숲 속 탐험가'
                    : isCharacter
                        ? '예: 빨간 머리, 검은 눈동자, 검은 망토'
                        : '예: 황량한 사막, 일몰',
                hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                filled: true,
                fillColor: const Color(0xFF1E1E1E),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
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
                  _isLoading ? '생성 중...' : '이미지 생성 (💎 1)',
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

  Widget _buildResult() {
    final imageUrl = _result?['image_url'] as String? ?? '';
    final isCached = _result?['is_cached'] == true;
    final gemBalance = _result?['gem_balance'] as int?;
    final aspectRatio = widget.characterId != null ? 832.0 / 1216.0 : 1216.0 / 832.0;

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
                style: const TextStyle(color: Colors.white54, fontSize: 12)),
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