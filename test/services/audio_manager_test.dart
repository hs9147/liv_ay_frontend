import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:liv_ay_frontend/services/audio_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel('com.ryanheise.just_audio.methods');

  setUp(() {
    SharedPreferences.setMockInitialValues({});

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      if (methodCall.method == 'disposeAllPlayers') {
        return {};
      }
      if (methodCall.method == 'init') {
        return {'id': 'test_player_id'};
      }
      if (methodCall.method == 'load') {
        final url = methodCall.arguments['audioSourceMessage']?['uri'] as String?;
        if (url != null && url.startsWith('invalid_url')) {
          throw PlatformException(code: '404', message: 'Not Found');
        }
        return {'duration': 1000000};
      }
      if (methodCall.method == 'play') {
        return {};
      }
      if (methodCall.method == 'setVolume') {
        return {};
      }
      if (methodCall.method == 'setLoopMode') {
        return {};
      }
      if (methodCall.method == 'dispose') {
        return {};
      }
      return {};
    });
  });

  group('AudioManager playBgm', () {
    test('handles valid URL gracefully (completes)', () async {
      final am = AudioManager();
      await Future.delayed(const Duration(milliseconds: 10)); // allow init

      await expectLater(am.playBgm('assets/audio/sfx/dummy.mp3'), completes);
      am.dispose();
    });

    test('ignores errors from invalid URLs', () async {
      final am = AudioManager();
      await Future.delayed(const Duration(milliseconds: 10)); // allow init

      // We pass an invalid url that will cause the mock MethodChannel to throw.
      // This verifies that `playBgm` correctly ignores the error.
      await expectLater(am.playBgm('invalid_url://does_not_exist'), completes);
      am.dispose();
    });

    test('does not play again if url is same as current', () async {
      final am = AudioManager();
      await Future.delayed(const Duration(milliseconds: 10)); // allow init

      await am.playBgm('assets/audio/sfx/dummy.mp3');
      expect(am.currentBgmUrl, 'assets/audio/sfx/dummy.mp3');

      // Call again with same URL
      await expectLater(am.playBgm('assets/audio/sfx/dummy.mp3'), completes);
      expect(am.currentBgmUrl, 'assets/audio/sfx/dummy.mp3');
      am.dispose();
    });
  });
}
