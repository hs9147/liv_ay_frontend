import 'dart:io';
import 'dart:math' as math;
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AudioManager {
  final AudioPlayer _bgmPlayer = AudioPlayer();
  AudioPlayer? _ttsPlayer;
  String? _currentBgmUrl;
  double _bgmVolume = 1.0;
  double _sfxVolume = 1.0;
  // 미리듣기 상태: 하단 플로팅 바 제목, 현재 미리듣기 종류('bgm'|'voice'|'none').
  String? _previewLabel;
  String _previewMode = 'none';

  double get bgmVolume => _bgmVolume;
  double get sfxVolume => _sfxVolume;
  AudioPlayer get bgmPlayer => _bgmPlayer;
  String? get previewLabel => _previewLabel;

  Future<void>? _loadFuture;

  AudioManager() {
    _initAudioSession();
    _loadFuture = _loadVolumes();
  }

  Future<void> ensureLoaded() async {
    await (_loadFuture ??= _loadVolumes());
  }

  Future<void> _initAudioSession() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playback,
      // 다른 앱(음악 재생 등)을 중단시키지 않고 함께 재생되도록 허용.
      avAudioSessionCategoryOptions:
          AVAudioSessionCategoryOptions.mixWithOthers,
      androidAudioAttributes: AndroidAudioAttributes(
        contentType: AndroidAudioContentType.music,
        usage: AndroidAudioUsage.game,
      ),
      androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientMayDuck,
    ));
    await session.setActive(true);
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

  Future<void> playBgm(String url, {String? label}) async {
    if (url == _currentBgmUrl) return;
    _currentBgmUrl = url;
    _previewLabel = label;
    _previewMode = 'bgm';
    try {
      await _bgmPlayer.setUrl(url);
      await _bgmPlayer.setVolume(_bgmVolume);
      // 직전 음성 미리듣기의 피치/속도가 BGM에 남지 않도록 리셋.
      await _bgmPlayer.setSpeed(1.0);
      try {
        await _bgmPlayer.setPitch(1.0);
      } catch (_) {}
      await _bgmPlayer.setLoopMode(LoopMode.one);
      _bgmPlayer.play().ignore();
    } catch (_) {}
  }

  /// TTS WAV 바이트를 BGM 플레이어로 재생(하단 플로팅 바 공유 = UI 통일).
  /// 피치/속도는 재합성 없이 플레이어에 로컬 적용한다.
  /// 반환: 요청한 피치가 적용됐는지(false면 이 플랫폼이 피치 조절 미지원 → UI에서 안내).
  Future<bool> playVoicePreview(
    List<int> wavBytes, {
    required double pitch,
    required double speed,
    String? label,
  }) async {
    _currentBgmUrl = null; // 이후 어떤 BGM을 재선택해도 정상 재생되도록
    _previewLabel = label;
    _previewMode = 'voice';
    bool pitchApplied = true;
    try {
      if (kIsWeb) {
        await _bgmPlayer.setAudioSource(
          AudioSource.uri(Uri.dataFromBytes(wavBytes, mimeType: 'audio/wav')),
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        final path =
            '${tempDir.path}/voice_preview_${DateTime.now().millisecondsSinceEpoch}.wav';
        await File(path).writeAsBytes(wavBytes, flush: true);
        await _bgmPlayer.setAudioSource(AudioSource.file(path));
      }
      await _bgmPlayer.setVolume(_bgmVolume);
      await _bgmPlayer.setLoopMode(LoopMode.off);
      await _bgmPlayer.setSpeed(speed);
      pitchApplied = await _applyPitch(pitch);
      _bgmPlayer.play().ignore();
    } catch (_) {}
    return pitchApplied;
  }

  /// 음성 미리듣기가 재생 중일 때 슬라이더 조정을 라이브 반영(API 무호출).
  Future<void> setPreviewSpeed(double speed) async {
    if (_previewMode != 'voice') return;
    await _bgmPlayer.setSpeed(speed);
  }

  /// 반환: 피치 적용 성공 여부(미리듣기 중이 아니거나 중립이면 true).
  Future<bool> setPreviewPitch(double semitones) async {
    if (_previewMode != 'voice') return true;
    return _applyPitch(semitones);
  }

  /// setPitch 적용. 중립(0반음)이면 시도 없이 true, 미지원 플랫폼이면 false.
  Future<bool> _applyPitch(double semitones) async {
    if (semitones.abs() < 0.05) return true;
    try {
      await _bgmPlayer.setPitch(_semitonesToRatio(semitones));
      return true;
    } catch (_) {
      return false;
    }
  }

  // 반음(semitone) → just_audio setPitch 배율.
  double _semitonesToRatio(double semitones) =>
      math.pow(2.0, semitones / 12.0).toDouble();

  Future<void> stopBgm() async {
    _currentBgmUrl = null;
    _previewMode = 'none';
    await _bgmPlayer.stop();
  }

  void playSfx(String event) {
    if (_sfxVolume == 0) return;
    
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

  /// TTS WAV 바이트를 재생. 재생 완료까지 대기.
  Future<void> playTtsBytes(List<int> bytes) async {
    final player = AudioPlayer();
    _ttsPlayer = player;
    File? tempFile;
    try {
      await _bgmPlayer.setVolume(_bgmVolume * 0.2);
      if (kIsWeb) {
        await player.setAudioSource(
          AudioSource.uri(Uri.dataFromBytes(bytes, mimeType: 'audio/wav')),
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        final path = '${tempDir.path}/tts_${DateTime.now().millisecondsSinceEpoch}.wav';
        tempFile = File(path);
        await tempFile.writeAsBytes(bytes, flush: true);
        await player.setAudioSource(AudioSource.file(tempFile.path));
      }
      await player.setVolume(_sfxVolume);
      await player.play();
    } finally {
      await _bgmPlayer.setVolume(_bgmVolume);
      if (identical(_ttsPlayer, player)) _ttsPlayer = null;
      await player.dispose();
      if (tempFile != null) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    }
  }

  /// 재생 중인 음성(TTS/미리듣기)을 중지한다. 게임 종료·화면 이탈 시 호출.
  Future<void> stopVoice() async {
    final player = _ttsPlayer;
    if (player != null) {
      try {
        await player.stop();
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
