import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';

// context 필드 최소 글자 수 (백엔드 ContentCreateRequest.context min_length와 동기화)
const _kContextMinLength = 50;
// synopsis 필드 최소 글자 수
const _kSynopsisMinLength = 20;

class UGCCreationScreen extends ConsumerStatefulWidget {
  const UGCCreationScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<UGCCreationScreen> createState() => _UGCCreationScreenState();
}

class _UGCCreationScreenState extends ConsumerState<UGCCreationScreen> {
  final _titleCtrl = TextEditingController();
  final _synopsisCtrl = TextEditingController();
  final _contextCtrl = TextEditingController();
  final _charNameCtrl = TextEditingController();

  bool _isLoading = false;
  String? _draftContentId;
  Map<String, dynamic>? _evalResult;

  @override
  void initState() {
    super.initState();
    // context 글자 수 카운터 갱신을 위해 리스너 등록
    _contextCtrl.addListener(() => setState(() {}));
    _synopsisCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _synopsisCtrl.dispose();
    _contextCtrl.dispose();
    _charNameCtrl.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_titleCtrl.text.trim().isEmpty) return '콘텐츠 제목을 입력해 주세요.';
    if (_charNameCtrl.text.trim().isEmpty) return '메인 캐릭터 이름을 입력해 주세요.';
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

  Future<void> _requestEvaluation() async {
    final validationError = _validate();
    if (validationError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (_draftContentId == null) {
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
          'characters': [
            {
              'external': {
                'name': _charNameCtrl.text.trim(),
                'gender': 'other',
                'age': 20,
                'height': 170,
                'weight': 60,
              },
              'internal': {
                'appearance': '평범함',
                'body_type': '보통',
                'hair': '기본',
                'outfit': '기본',
                'mood': 'neutral',
                'physical_condition': 'healthy',
                'relationships': {},
              },
              'is_protagonist': true,
            }
          ],
        });
        _draftContentId = createRes['content_id'] as String?;
      }

      final evalRes = await apiClient.evaluateContent(_draftContentId!);
      setState(() => _evalResult = evalRes);
    } on DioException catch (e) {
      if (!mounted) return;
      final String msg;
      if (e.error is ApiException) {
        final apiErr = e.error as ApiException;
        if (apiErr.statusCode == 429) {
          msg = '60점 미만입니다. 재평가는 1시간 후에 가능합니다.';
        } else {
          msg = apiErr.message;
        }
      } else {
        msg = '네트워크 오류가 발생했습니다. 잠시 후 다시 시도해 주세요.';
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
            const SizedBox(height: 16),
            _buildTextField(
              label: '메인 캐릭터 이름',
              hint: '주인공의 이름을 입력하세요',
              controller: _charNameCtrl,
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
            hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
            filled: true,
            fillColor: const Color(0xFF1E1E1E),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (counter != null) ...[
          const SizedBox(height: 4),
          counter,
        ],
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
