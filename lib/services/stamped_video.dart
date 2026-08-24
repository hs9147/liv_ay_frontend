import '../core/api_client.dart';

/// 나가는 영상의 표식본을 받아 온다 (총괄 확정 2026-08 — ③ media-api).
///
/// **여기서 굽지 않는다.** 기기에는 영상 인코더가 없다. 서버가 요청 안에서 굽고
/// URL을 돌려준다 — 5초 영상에 1.7초라 요청 수명 안에 든다.
///
/// 처음에는 잡 큐로 만들어 문서를 구독하며 기다렸는데, 스케줄 워커가 평균 30초를
/// 물려서 **일보다 대기가 길었다.** 그 계층을 걷어 내니 여기 남는 것은 호출 한 번이다.
class StampedVideoFailed implements Exception {
  const StampedVideoFailed(this.reason);
  final String reason;
}

/// 접수 요청. 검사에서 갈아 끼우려고 열어 둔다.
typedef StampRequest = Future<Map<String, dynamic>> Function(String mediaId);

/// 표식본 URL을 돌려준다.
///
/// URL 없이 돌아오면 [StampedVideoFailed]를 던진다. **원본으로 물러서지 않는다** —
/// 물러서면 표식 없는 파일이 저장되고 부르는 쪽은 성공했다고 믿는다.
Future<String> stampedVideoUrl(String mediaId, {StampRequest? request}) async {
  final res = await (request ?? apiClient.requestStampedMedia)(mediaId);
  final url = res['url'] as String?;
  if (url == null || url.isEmpty) {
    throw StampedVideoFailed((res['status'] as String?) ?? 'no url');
  }
  return url;
}
