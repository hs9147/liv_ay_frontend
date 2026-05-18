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
    final player = AudioPlayer();
    player.setAsset('assets/audio/sfx/$event.mp3').then((_) async {
      // BGM 볼륨 덕킹 후 SFX 재생, 완료 시 복원
      await _bgmPlayer.setVolume(0.2);
      await player.play();
      await _bgmPlayer.setVolume(1.0);
      player.dispose();
    }).catchError((_) {
      _bgmPlayer.setVolume(1.0);
      player.dispose();
    });
  }

  String? get currentBgmUrl => _currentBgmUrl;

  void dispose() => _bgmPlayer.dispose();
}

final audioManagerProvider = Provider<AudioManager>((ref) {
  final mgr = AudioManager();
  ref.onDispose(mgr.dispose);
  return mgr;
});
