import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AudioManager {
  final AudioPlayer _bgmPlayer = AudioPlayer();
  String? _currentBgmUrl;
  double _bgmVolume = 1.0;
  double _sfxVolume = 1.0;

  double get bgmVolume => _bgmVolume;
  double get sfxVolume => _sfxVolume;

  AudioManager() {
    _loadVolumes();
  }

  Future<void> _loadVolumes() async {
    final prefs = await SharedPreferences.getInstance();
    _bgmVolume = prefs.getDouble('bgm_volume') ?? 1.0;
    _sfxVolume = prefs.getDouble('sfx_volume') ?? 1.0;
    await _bgmPlayer.setVolume(_bgmVolume);
  }

  Future<void> setBgmVolume(double v) async {
    _bgmVolume = v;
    await _bgmPlayer.setVolume(v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('bgm_volume', v);
  }

  Future<void> setSfxVolume(double v) async {
    _sfxVolume = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('sfx_volume', v);
  }

  Future<void> playBgm(String url) async {
    if (url == _currentBgmUrl) return;
    _currentBgmUrl = url;
    try {
      await _bgmPlayer.setUrl(url);
      await _bgmPlayer.setVolume(_bgmVolume);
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
      // BGM 볼륨 덕킹 후 SFX 재생, 완료 시 사용자 설정 볼륨으로 복원
      await _bgmPlayer.setVolume(_bgmVolume * 0.2);
      await player.setVolume(_sfxVolume);
      await player.play();
      await _bgmPlayer.setVolume(_bgmVolume);
      player.dispose();
    }).catchError((_) {
      _bgmPlayer.setVolume(_bgmVolume);
      player.dispose();
    });
  }

  /// TTS WAV 바이트를 임시 파일로 저장 후 재생. 재생 완료까지 대기.
  Future<void> playTtsBytes(List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/tts_${DateTime.now().microsecondsSinceEpoch}.wav',
    );
    await file.writeAsBytes(bytes);
    final player = AudioPlayer();
    try {
      await _bgmPlayer.setVolume(_bgmVolume * 0.2);
      await player.setFilePath(file.path);
      await player.setVolume(_sfxVolume);
      await player.play();
      await player.playerStateStream.firstWhere(
        (s) => s.processingState == ProcessingState.completed,
      );
    } finally {
      await _bgmPlayer.setVolume(_bgmVolume);
      await player.dispose();
      try {
        await file.delete();
      } catch (_) {}
    }
  }

  String? get currentBgmUrl => _currentBgmUrl;

  void dispose() => _bgmPlayer.dispose();
}

final audioManagerProvider = Provider<AudioManager>((ref) {
  final mgr = AudioManager();
  ref.onDispose(mgr.dispose);
  return mgr;
});
