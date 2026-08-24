import 'dart:io';

import 'package:gal/gal.dart';

import 'ai_notice_stamp.dart';

const _album = 'Liv_ay';

/// 내려받은 파일을 기기 갤러리에 넣는다 — **밖으로 나가는 유일한 지점**.
///
/// 저장 경로가 화면마다 따로 있으면 표시가 한쪽에만 붙는 일이 생긴다. 표시가
/// 갈리는 것은 표시가 없는 것과 같아서, 두 화면이 여기 하나를 부른다.
///
/// **이미지는 표식을 새겨서 나간다.** 실패하면 던진다 — 여기서 원본으로 돌아가면
/// 표시 없는 파일이 조용히 저장되고, 부르는 쪽은 성공했다고 믿는다.
///
/// **영상은 여기 오기 전에 이미 새겨져 있다.** 기기에는 영상 인코더가 없어서 서버가
/// 굽는다(③ media-api). 부르는 쪽이 표식본 URL을 받아 그 파일을 내려받아 넘기므로,
/// 여기서는 이미지처럼 다시 새기지 않는다.
Future<void> saveToGallery(String filePath, {required bool isVideo}) async {
  if (isVideo) {
    await Gal.putVideo(filePath, album: _album);
    return;
  }

  final stamped = await stampAiNotice(await File(filePath).readAsBytes());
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
