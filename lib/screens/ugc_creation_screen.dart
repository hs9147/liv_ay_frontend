import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import 'image_generation_screen.dart';

const _kContextMinLength = 50;
const _kSynopsisMinLength = 20;
const _kMaxCharacters = 5;

// 캐릭터 입력 데이터 모델
class _CharacterInput {
  String name;
  String personality;
  String speechStyle;
  String? imageDescription;
  String? imageUrl;       // 이미지 생성 결과
  String? characterId;    // 콘텐츠 생성 후 부여되는 ID

  _CharacterInput({
    this.name = '',
    this.personality = '',
    this.speechStyle = '',
    this.imageDescription,
    this.imageUrl,
    this.characterId,
  });
}

class UGCCreationScreen extends ConsumerStatefulWidget {
  const UGCCreationScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<UGCCreationScreen> createState() => _UGCCreationScreenState();
}

class _UGCCreationScreenState extends ConsumerState<UGCCreationScreen> {
  final _titleCtrl = TextEditingController();
  final _synopsisCtrl = TextEditingController();
  final _contextCtrl = TextEditingController();

  final List<_CharacterInput> _characters = [_CharacterInput()];

  bool _isLoading = false;
  String? _draftContentId;
  Map<String, dynamic>? _evalResult;

  @override
  void initState() {
    super.initState();
    _contextCtrl.addListener(() => setState(() {}));
    _synopsisCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _synopsisCtrl.dispose();
    _contextCtrl.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_titleCtrl.text.trim().isEmpty) return '콘텐츠 제목을 입력해 주세요.';
    for (int i = 0; i < _characters.length; i++) {
      if (_characters[i].name.trim().isEmpty) {
        return '캐릭터 ${i + 1}의 이름을 입력해 주세요.';
      }
    }
    if (_synopsisCtrl.text.trim().length < _kSynopsisMinLength) {
      return '시놉시스는 최소 $_kSynopsisMinLength자 이상 입력해 주세요. '
          '(현재 ${_synopsisCtrl.text.trim().length}자)';
    }
    if (_contextCtrl.text.trim().length < _kContextMinLength) {
      return '세계관 설정은 최소 $_kContextMinLength자 이상 입력해 주세요. '
          '(현재 ${_contextCtrl.text.trim().length}자)';
    }
    return null;
  }

  List<Map<String, dynamic>> _buildCharactersPayload() {
    return List.generate(_characters.length, (i) {
      final c = _characters[i];
      return {
        'external': {
          'name': c.name.trim(),
          'gender': 'other',
          'age': 20,
          'height': 170,
          'weight': 60,
          if (c.imageDescription != null &&
              c.imageDescription!.trim().isNotEmpty)
            'image_description': c.imageDescription!.trim(),
          if (c.imageUrl != null && c.imageUrl!.isNotEmpty)
            'image_url': c.imageUrl,
        },
        'internal': {
          'appearance': c.imageDescription?.trim() ?? '평범함',
          'body_type': '보통',
          'hair': '기본',
          'outfit': '기본',
          'mood': c.personality.trim().isNotEmpty ? c.personality.trim() : 'neutral',
          'physical_condition': 'healthy',
          'speech_style': c.speechStyle.trim(),
          'relationships': {},
        },
        'is_protagonist': i == 0,
      };
    });
  }

  /// 콘텐츠 초안을 생성하고 캐릭터 ID를 매핑
  Future<bool> _ensureDraftCreated() async {
    if (_draftContentId != null) return true;

    final validationError = _validate();
    if (validationError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(validationError)));
      return false;
    }

    try {
      final createRes = await apiClient.createContent({
        'title': _titleCtrl.text.trim(),
        'synopsis': _synopsisCtrl.text.trim(),
        'context': _contextCtrl.text.trim(),
        'background': {
          'era': 'modern',
          'time_of_day': 'midnight',
          'special': 'none',
          'description': '기본 배경',
        },
        'characters': _buildCharactersPayload(),
      });
      _draftContentId = createRes['content_id'] as String?;

      // 백엔드가 부여한 character_id를 클라이언트 입력 객체에 동기화
      // create_content 응답에 character_ids 배열이 없다면 detail 재조회
      try {
        final detail =
            await apiClient.getContentDetail(_draftContentId!);
        final chars =
            (detail['characters'] as List?)?.cast<Map<String, dynamic>>() ?? [];
        for (int i = 0; i < chars.length && i < _characters.length; i++) {
          _characters[i].characterId =
              chars[i]['character_id'] as String?;
        }
      } catch (_) {
        // detail 조회 실패해도 평가/퍼블리시는 가능. 이미지 생성만 영향 받음.
      }
      return true;
    } on DioException catch (e) {
      if (mounted) {
        final msg = (e.error is ApiException)
            ? (e.error as ApiException).message
            : '콘텐츠 생성에 실패했습니다.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
      return false;
    }
  }

  Future<void> _openImageGen(int index) async {
    final c = _characters[index];

    // 이미지 생성을 위해서는 콘텐츠 초안과 character_id가 필요
    setState(() => _isLoading = true);
    final ok = await _ensureDraftCreated();
    setState(() => _isLoading = false);
    if (!ok || !mounted) return;

    final charId = c.characterId;
    if (charId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('캐릭터 ID를 가져오지 못했습니다. 잠시 후 다시 시도해 주세요.')),
      );
      return;
    }

    final url = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ImageGenerationScreen(
          contentId: _draftContentId!,
          characterId: charId,
          defaultPrompt: c.imageDescription,
        ),
      ),
    );
    if (url != null && url.isNotEmpty) {
      setState(() => c.imageUrl = url);
    }
  }

Future<void> _requestEvaluation() async {
  if (_isLoading) return; // [1] 중복 호출 방지 (Debounce)

  setState(() => _isLoading = true);

  try {
    final ok = await _ensureDraftCreated();
    if (!ok) return; // [2] return 해도 finally는 반드시 실행됨

    final evalRes = await apiClient.evaluateContent(_draftContentId!);

    if (!mounted) return;
    setState(() => _evalResult = evalRes);

  } on DioException catch (e) {
    if (!mounted) return;

    // [3] 에러 정보 추출 및 통합
    final apiErr = e.error is ApiException ? e.error as ApiException : null;
    final statusCode = apiErr?.statusCode ?? e.response?.statusCode;
    final message = apiErr?.message ?? '네트워크 오류가 발생했습니다.';

    // [4] 429 전용 메시지 처리 (계산한 statusCode 활용)
    final displayMsg = statusCode == 429 
        ? '재평가는 1시간 후에 가능합니다.' 
        : message;

    // [5] SnackBar 체이닝 (애니메이션 충돌 방지 및 즉각 반응)
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(displayMsg)));

  } finally {
    // [6] 어떤 경로(성공, return, catch)로든 마지막에 딱 한 번 수행
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
}

  Future<void> _publishContent() async {
    if (_draftContentId == null) return;
    setState(() => _isLoading = true);
    try {
      await apiClient.publishContent(_draftContentId!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('축하합니다! 작품이 정식으로 퍼블리시되었습니다.')),
        );
        Navigator.pop(context);
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final msg = (e.error is ApiException)
          ? (e.error as ApiException).message
          : '퍼블리시에 실패했습니다. 잠시 후 다시 시도해 주세요.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contextLen = _contextCtrl.text.trim().length;
    final synopsisLen = _synopsisCtrl.text.trim().length;

    return Scaffold(
      appBar: AppBar(
          title: const Text('새로운 이야기 창조'),
          backgroundColor: Colors.black),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTextField(
              label: '콘텐츠 제목',
              hint: '예: 달빛 아래 검사',
              controller: _titleCtrl,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              label: '시놉시스 (한 줄 요약)',
              hint: '흥미를 유발할 짧은 설명을 입력해 주세요.',
              controller: _synopsisCtrl,
              counter: _buildCounter(synopsisLen, _kSynopsisMinLength),
            ),
            const SizedBox(height: 16),
            _buildTextField(
              label: '세계관 및 설정 (Context)',
              hint: '전체 이야기와 배경 설정을 자세히 적어주세요. '
                  'AI 평가의 핵심 데이터입니다. (최소 ${_kContextMinLength}자)',
              controller: _contextCtrl,
              maxLines: 6,
              counter: _buildCounter(contextLen, _kContextMinLength),
            ),
            const SizedBox(height: 24),

            // 캐릭터 섹션
            Row(
              children: [
                const Text('캐릭터',
                    style: TextStyle(
                        color: Colors.grey,
                        fontSize: 14,
                        fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('${_characters.length}/$_kMaxCharacters명',
                    style: const TextStyle(
                        color: Colors.white38, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 8),

            // 캐릭터 카드 목록
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _characters.length,
              itemBuilder: (ctx, i) => _buildCharacterCard(i),
            ),

            // 캐릭터 추가 버튼
            if (_characters.length < _kMaxCharacters)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton.icon(
                  icon: const Icon(Icons.add, color: Colors.purpleAccent),
                  label: Text(
                    '캐릭터 추가 (${_characters.length}/$_kMaxCharacters)',
                    style: const TextStyle(color: Colors.purpleAccent),
                  ),
                  onPressed: () =>
                      setState(() => _characters.add(_CharacterInput())),
                ),
              ),

            const SizedBox(height: 32),
            if (_evalResult == null)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _requestEvaluation,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purpleAccent),
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2))
                      : const Text('AI 흥행 기대치 평가받기',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                ),
              )
            else
              _buildResultCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildCharacterCard(int i) {
    final c = _characters[i];
    return Card(
      color: const Color(0xFF1E1E2C),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '캐릭터 ${i + 1}${i == 0 ? " (주인공)" : ""}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14),
                ),
                const Spacer(),
                if (_characters.length > 1)
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Colors.redAccent, size: 20),
                    tooltip: '캐릭터 삭제',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => setState(() => _characters.removeAt(i)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // 이미지 미리보기 + 생성 버튼
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 72,
                  height: 96,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A2A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: c.imageUrl == null || c.imageUrl!.isEmpty
                      ? const Center(
                          child: Icon(Icons.person,
                              color: Colors.white24, size: 36))
                      : Image.network(
                          c.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image,
                              color: Colors.white24,
                              size: 36),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _isLoading ? null : () => _openImageGen(i),
                        icon: const Icon(Icons.auto_awesome,
                            color: Colors.cyanAccent, size: 16),
                        label: Text(
                          c.imageUrl == null || c.imageUrl!.isEmpty
                              ? 'AI로 캐릭터 이미지 생성 (💎 1)'
                              : '이미지 다시 생성',
                          style: const TextStyle(
                              color: Colors.cyanAccent, fontSize: 12),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.cyanAccent),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          minimumSize: const Size(0, 32),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildInlineField(
              label: '이름 *',
              hint: '캐릭터 이름',
              initialValue: c.name,
              onChanged: (v) => c.name = v,
            ),
            const SizedBox(height: 8),
            _buildInlineField(
              label: '성격',
              hint: '예: 냉소하고 분석적, 따뜻하고 열정적',
              initialValue: c.personality,
              onChanged: (v) => c.personality = v,
            ),
            const SizedBox(height: 8),
            _buildInlineField(
              label: '말투',
              hint: '예: 존댓말, 반말, 전문용어 자주 사용',
              initialValue: c.speechStyle,
              onChanged: (v) => c.speechStyle = v,
            ),
            const SizedBox(height: 8),
            _buildInlineField(
              label: '외형 묘사 (선택)',
              hint: '예: 빨간 머리카락, 큰 키, 검은 눈동자',
              initialValue: c.imageDescription ?? '',
              onChanged: (v) =>
                  c.imageDescription = v.trim().isEmpty ? null : v,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineField({
    required String label,
    required String hint,
    required String initialValue,
    required ValueChanged<String> onChanged,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 80,
          child: Text(label,
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ),
        Expanded(
          child: TextFormField(
            initialValue: initialValue,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle:
                  const TextStyle(color: Colors.white24, fontSize: 12),
              filled: true,
              fillColor: const Color(0xFF2A2A2A),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildCounter(int current, int minimum) {
    final ok = current >= minimum;
    return Align(
      alignment: Alignment.centerRight,
      child: Text(
        '$current / $minimum자 이상',
        style: TextStyle(
          color: ok ? Colors.greenAccent : Colors.redAccent,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    int maxLines = 1,
    Widget? counter,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.grey, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: maxLines,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                const TextStyle(color: Colors.white24, fontSize: 13),
            filled: true,
            fillColor: const Color(0xFF1E1E1E),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (counter != null) ...[const SizedBox(height: 4), counter],
      ],
    );
  }

  Widget _buildResultCard() {
    final int total = _evalResult!['total'] as int? ?? 0;
    final bool isPass = total >= 60;
    final bool isMasterpiece = total >= 90;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isMasterpiece
              ? Colors.cyanAccent
              : (isPass ? Colors.purpleAccent : Colors.redAccent),
          width: 2,
        ),
      ),
      child: Column(
        children: [
          Text(
            isMasterpiece
                ? '🏆 기대작 선정 조건 달성!'
                : (isPass ? '✅ 등록 가능' : '❌ 등록 불가 (60점 미만)'),
            style: TextStyle(
              color: isMasterpiece
                  ? Colors.cyanAccent
                  : (isPass ? Colors.greenAccent : Colors.redAccent),
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 16),
          Text('$total / 100',
              style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          const SizedBox(height: 24),
          _buildScoreRow('독창성', _evalResult!['originality'] as int?),
          _buildScoreRow('몰입도', _evalResult!['immersion'] as int?),
          _buildScoreRow('캐릭터 매력', _evalResult!['character_appeal'] as int?),
          _buildScoreRow('상호작용성', _evalResult!['interactivity'] as int?),
          const SizedBox(height: 24),
          if (isPass)
            SizedBox(
              width: double.infinity,
              height: 45,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _publishContent,
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purpleAccent),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('이 작품 퍼블리시 하기',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold)),
              ),
            )
          else
            const Text('재평가는 1시간 이후에 가능합니다.',
                style: TextStyle(color: Colors.redAccent)),
        ],
      ),
    );
  }

  Widget _buildScoreRow(String label, int? score) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70)),
          Text('${score ?? 0}점',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
