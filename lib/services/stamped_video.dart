import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/api_client.dart';

/// 나가는 영상의 표식본을 받아 온다 (총괄 확정 2026-08 — 다운로드 시 워커에서 큐로).
///
/// **여기서 굽지 않고, 굽기를 기다린다.** 인코딩은 서버 워커가 한다 — 기기에는
/// 영상 인코더가 없고, 앱 요청 안에서 돌릴 일도 아니다.
///
/// 접수(`POST`)만 API로 하고 **완료는 Firestore 문서 구독으로 안다.** 상태 조회
/// 엔드포인트를 두지 않은 이유다 — 앱이 `gameSessions`에 이미 쓰는 방식이고,
/// 폴링보다 싸다.
class StampedVideoTimeout implements Exception {
  const StampedVideoTimeout();
}

class StampedVideoFailed implements Exception {
  const StampedVideoFailed(this.reason);
  final String reason;
}

/// 접수 요청. 검사에서 갈아 끼우려고 열어 둔다.
typedef StampRequest = Future<Map<String, dynamic>> Function(String mediaId);

/// 상태 스트림. 검사에서 갈아 끼우려고 열어 둔다 — Firestore를 통째로 흉내 내는
/// 패키지를 들이지 않고도 기다림의 규칙을 확인할 수 있어야 한다.
typedef StampStatuses = Stream<Map<String, dynamic>?> Function(String mediaId);

Stream<Map<String, dynamic>?> _firestoreStatuses(String mediaId) =>
    FirebaseFirestore.instance
        .collection('stamped_media')
        .doc(mediaId)
        .snapshots()
        .map((snap) => snap.data());

/// 표식본 URL을 돌려준다. 준비될 때까지 기다린다.
///
/// [timeout]을 넘기면 [StampedVideoTimeout]을 던진다. 실패하면 [StampedVideoFailed]다.
/// **어느 쪽이든 원본으로 물러서지 않는다** — 물러서면 표식 없는 파일이 저장되고
/// 부르는 쪽은 성공했다고 믿는다.
Future<String> stampedVideoUrl(
  String mediaId, {
  Duration timeout = const Duration(minutes: 3),
  StampRequest? request,
  StampStatuses? statuses,
}) async {
  final accepted = await (request ?? apiClient.requestStampedMedia)(mediaId);
  final url = accepted['url'] as String?;
  // 누가 이미 받아 간 영상이면 구울 것이 없다.
  if (accepted['status'] == 'ready' && url != null && url.isNotEmpty) return url;

  return (statuses ?? _firestoreStatuses)(mediaId)
      .map(_readyUrl)
      .where((url) => url != null)
      .cast<String>()
      .first
      .timeout(timeout, onTimeout: () => throw const StampedVideoTimeout());
}

String? _readyUrl(Map<String, dynamic>? data) {
  if (data == null) return null;
  if (data['status'] == 'failed') {
    throw StampedVideoFailed((data['error'] as String?) ?? 'unknown');
  }
  if (data['status'] != 'ready') return null;
  final url = data['url'] as String?;
  return (url != null && url.isNotEmpty) ? url : null;
}
