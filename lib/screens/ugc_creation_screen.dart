import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart'; // 통신 코어

class UGCCreationScreen extends ConsumerStatefulWidget {
  const UGCCreationScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<UGCCreationScreen> createState() => _UGCCreationScreenState();
}

class _UGCCreationScreenState extends ConsumerState<UGCCreationScreen> {
  // 입력 폼 컨트롤러
  final _titleCtrl = TextEditingController();
  final _synopsisCtrl = TextEditingController();
  final _contextCtrl = TextEditingController();
  final _charNameCtrl = TextEditingController(); // 간략화를 위해 1명만 입력받음

  bool _isLoading = false;
  String? _draftContentId; // 임시 저장된 콘텐츠 ID
  Map<String, dynamic>? _evalResult; // AI 평가 결과

  // ⭐️ 단계 1 & 2: 임시 저장 후 AI 평가 요청
  Future<void> _requestEvaluation() async {
    if (_titleCtrl.text.isEmpty || _contextCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("제목과 세계관을 입력해주세요.")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. 백엔드에 콘텐츠 임시 생성 (POST /content)
      if (_draftContentId == null) {
        final createRes = await apiClient.post('/content', data: {
          "title": _titleCtrl.text,
          "synopsis": _synopsisCtrl.text,
          "context": _contextCtrl.text,
          "background": {
             "era": "modern", "time_of_day": "midnight", "special": "none", "description": "기본 배경"
          },
          "characters": [
            {
              "external": {"name": _charNameCtrl.text, "gender": "other", "age": 20, "height": 170, "weight": 60},
              "internal": {"appearance": "평범함", "body_type": "보통", "hair": "기본", "outfit": "기본", "mood": "neutral", "physical_condition": "healthy", "relationships": {}},
              "is_protagonist": true
            }
          ]
        });
        _draftContentId = createRes.data['content_id'];
      }

      // 2. AI 흥행 기대치 평가 요청 (POST /content/{id}/evaluate)
      print("🚀 AI 평가 요청 중... (수 초 소요)");
      final evalRes = await apiClient.post('/content/$_draftContentId/evaluate');
      
      setState(() {
        _evalResult = evalRes.data; // { "total": 87, "originality": 22 ... }
      });
      
    } on DioException catch (e) {
      if (e.response?.statusCode == 429) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("❌ 60점 미만입니다. 재평가는 1시간 후에 가능합니다.")));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("오류 발생: ${e.message}")));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ⭐️ 단계 3: 평가 통과 후 정식 발행 (POST /content/{id}/publish)
  Future<void> _publishContent() async {
    if (_draftContentId == null) return;

    setState(() => _isLoading = true);
    try {
      await apiClient.post('/content/$_draftContentId/publish');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("🎉 축하합니다! 작품이 정식으로 퍼블리시 되었습니다.")));
        Navigator.pop(context); // 홈 화면으로 돌아가기
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("퍼블리시 실패")));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('새로운 이야기 창조'), backgroundColor: Colors.black),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. 입력 폼 영역
            _buildTextField(label: "콘텐츠 제목", hint: "예: 달빛 아래 검사", controller: _titleCtrl),
            const SizedBox(height: 16),
            _buildTextField(label: "시놉시스 (한 줄 요약)", hint: "흥미를 유발할 짧은 설명", controller: _synopsisCtrl),
            const SizedBox(height: 16),
            _buildTextField(label: "세계관 및 설정 (Context)", hint: "전체 이야기와 배경 설정을 자세히 적어주세요. (이 내용이 AI 평가의 핵심입니다)", controller: _contextCtrl, maxLines: 5),
            const SizedBox(height: 16),
            _buildTextField(label: "메인 캐릭터 이름", hint: "주인공의 이름을 입력하세요", controller: _charNameCtrl),
            const SizedBox(height: 32),

            // 2. 평가 버튼 및 결과 영역
            if (_evalResult == null)
              SizedBox(
                width: double.infinity, height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _requestEvaluation,
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent),
                  child: _isLoading 
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("AI 흥행 기대치 평가받기", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              )
            else
              _buildResultCard(), // 평가 결과 카드 표시
          ],
        ),
      ),
    );
  }

  // 텍스트 필드 컴포넌트
  Widget _buildTextField({required String label, required String hint, required TextEditingController controller, int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        const SizedBox(height: 8),
        TextField(
          controller: controller, maxLines: maxLines,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint, hintStyle: const TextStyle(color: Colors.white24),
            filled: true, fillColor: const Color(0xFF1E1E1E),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
      ],
    );
  }

  // AI 평가 결과 표시 카드
  Widget _buildResultCard() {
    final int total = _evalResult!['total'] ?? 0;
    final bool isPass = total >= 60;
    final bool isMasterpiece = total >= 90;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isMasterpiece ? Colors.cyanAccent : (isPass ? Colors.purpleAccent : Colors.redAccent), width: 2),
      ),
      child: Column(
        children: [
          Text(
            isMasterpiece ? "🏆 기대작 선정 조건 달성!" : (isPass ? "✅ 등록 가능" : "❌ 등록 불가 (60점 미만)"),
            style: TextStyle(color: isMasterpiece ? Colors.cyanAccent : (isPass ? Colors.greenAccent : Colors.redAccent), fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 16),
          Text("$total / 100", style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 24),
          
          // 세부 점수
          _buildScoreRow("독창성", _evalResult!['originality']),
          _buildScoreRow("몰입도", _evalResult!['immersion']),
          _buildScoreRow("캐릭터 매력", _evalResult!['character_appeal']),
          _buildScoreRow("상호작용성", _evalResult!['interactivity']),
          
          const SizedBox(height: 24),
          if (isPass)
            SizedBox(
              width: double.infinity, height: 45,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _publishContent,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent),
                child: _isLoading 
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("이 작품 퍼블리시 하기", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            )
          else
            const Text("재평가는 1시간 이후에 가능합니다.", style: TextStyle(color: Colors.redAccent)),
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
          Text("${score ?? 0}점", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}