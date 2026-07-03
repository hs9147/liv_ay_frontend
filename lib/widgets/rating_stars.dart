import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../core/app_colors.dart';

class RatingStarsWidget extends StatefulWidget {
  final String contentId;
  final VoidCallback? onRated; // 평가 성공(또는 중복 판정) 시 팝업을 닫기 위한 콜백

  const RatingStarsWidget({
    super.key,
    required this.contentId,
    this.onRated,
  });

  @override
  State<RatingStarsWidget> createState() => _RatingStarsWidgetState();
}

class _RatingStarsWidgetState extends State<RatingStarsWidget> {
  int _selectedScore = 0;
  bool _isSubmitting = false;

  Future<void> _submitRating(int score) async {
    if (_isSubmitting) return;

    setState(() {
      _selectedScore = score;
      _isSubmitting = true;
    });

    try {
      // ⭐️ 1. 서버에 평가 등록 요청 (로컬 저장소 조작 없음)
      await apiClient.submitRating(widget.contentId, score);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("평가가 등록되었습니다. 감사합니다!")),
        );
        // 성공 시 팝업 닫기 콜백 실행
        if (widget.onRated != null) widget.onRated!();
      }

    } on DioException catch (e) {
      if (mounted) {
        if (e.error is ApiException) {
          final apiError = e.error as ApiException;
          
          // ⭐️ 2. 이미 평가한 경우 (409 중복) - 로컬 자가치유 불필요, 서버가 이미 알고 있음
          if (apiError.statusCode == 409) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("이미 평가하신 콘텐츠입니다.")),
            );
            // 이미 평가했으므로 성공한 것과 동일하게 팝업을 닫아줌
            if (widget.onRated != null) widget.onRated!();
            return;
          }
        }
        
        // 기타 네트워크 에러 시
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("평가 등록 중 오류가 발생했습니다.")),
        );
        
        // 에러가 났으므로 다시 누를 수 있도록 상태 초기화
        setState(() {
          _selectedScore = 0;
          _isSubmitting = false; 
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("알 수 없는 오류가 발생했습니다.")),
        );
        setState(() {
          _selectedScore = 0;
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        return IconButton(
          icon: Icon(
            index < _selectedScore ? Icons.star : Icons.star_border,
            color: context.colors.warning,
            size: 36,
          ),
          // 통신 중일 때는 버튼을 비활성화하여 중복 터치(따닥) 방지
          onPressed: _isSubmitting ? null : () => _submitRating(index + 1),
        );
      }),
    );
  }
}