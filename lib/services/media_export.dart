import 'dart:io';

import 'package:gal/gal.dart';

import 'ai_notice_stamp.dart';

const _album = 'Liv_ay';

/// 내려받은 파일을 기기 갤러리에 넣는다 — **밖으로 나가는 유일한 지점**.
///
/// 저장 경로가 화면마다 따로 있으면 표시가 한쪽에만 붙는 일이 생긴다. 표시가
/// 갈리는 것은 표시가 없는 것과 같아서, 두 화면이 여기 하나를 부른다.
///
/// **이미지는 [notice]를 새겨서 나간다.** 문구는 화면이 지역화 계층에서 꺼내 넘긴다
/// — UI 언어를 따라야 하는데 여기서는 그 언어를 알 수 없다. 실패하면 던진다 — 여기서 원본으로 돌아가면
/// 표시 없는 파일이 조용히 저장되고, 부르는 쪽은 성공했다고 믿는다.
///
/// **영상은 아직 못 새긴다.** 기기에서 영상에 글자를 넣으려면 인코더를 통째로
/// 들여와야 하고(ffmpeg 계열), 그건 "가능하다면 클라이언트 자원으로"의 범위를
/// 넘는다. 지금 영상에 붙는 표시는 서버가 mux 때 넣는 컨테이너 메타데이터뿐이다
/// (§11에 남은 항목으로 적혀 있다).
Future<void> saveToGallery(
  String filePath, {
  required bool isVideo,
  required String notice,
}) async {
  if (isVideo) {
    await Gal.putVideo(filePath, album: _album);
    return;
  }

  final stamped = await stampAiNotice(await File(filePath).readAsBytes(), notice);
  // 새기고 나면 PNG다. 갤러리는 확장자로 형식을 보므로 이름도 바꿔 준다.
  final stampedPath = '$filePath.png';
  final file = File(stampedPath);
  await file.writeAsBytes(stamped);
  try {
    await Gal.putImage(stampedPath, album: _album);
  } finally {
    try {
      file.deleteSync();
    } catch (_) {}
  }
}
