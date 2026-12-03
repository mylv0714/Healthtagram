import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'voice_coach.dart';

/// Android TTS 엔진 기반 음성 출력. 새 발화는 이전 발화를 끊고(flush) 바로 재생된다.
class TtsSpeaker implements Speaker {
  final FlutterTts _tts = FlutterTts();
  late final Future<void> _ready = _init();

  Future<void> _init() async {
    try {
      await _tts.setLanguage('ko-KR');
      await _tts.setPitch(1.05);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(false);
      // 다른 앱 음악 위에 카운트가 들리도록 오디오 덕킹
      await _tts.setAudioAttributesForNavigation();
    } catch (e) {
      debugPrint('TTS init failed: $e');
    }
  }

  @override
  Future<void> say(String text) async {
    await _ready;
    await _tts.speak(text);
  }

  @override
  Future<void> setRate(double rate) async {
    await _ready;
    await _tts.setSpeechRate(rate);
  }

  @override
  Future<void> stop() => _tts.stop();
}
