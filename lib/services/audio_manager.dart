import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

class AudioManager {
  final AudioPlayer _bgmPlayer = AudioPlayer();
  String? _currentBgmUrl;

  Future<void> playBgm(String url) async {
    if (url == _currentBgmUrl) return;
    _currentBgmUrl = url;
    try {
      await _bgmPlayer.setUrl(url);
      await _bgmPlayer.setLoopMode(LoopMode.one);
      _bgmPlayer.play().ignore();
    } catch (_) {}
  }

  Future<void> stopBgm() async {
    _currentBgmUrl = null;
    await _bgmPlayer.stop();
  }

  void playSfx(String event) {
    // SFX 에셋이 존재할 때만 재생. 파일이 없으면 무시.
    final player = AudioPlayer();
    player.setAsset('assets/audio/sfx/$event.mp3').then((_) {
      player.play().then((_) => player.dispose());
    }).catchError((_) => player.dispose());
  }

  String? get currentBgmUrl => _currentBgmUrl;

  void dispose() => _bgmPlayer.dispose();
}

final audioManagerProvider = Provider<AudioManager>((ref) {
  final mgr = AudioManager();
  ref.onDispose(mgr.dispose);
  return mgr;
});
