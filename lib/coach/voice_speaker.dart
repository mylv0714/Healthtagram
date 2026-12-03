import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'tts_speaker.dart';
import 'voice_pack.dart';
import 'voice_coach.dart';

class VoiceSpeaker implements Speaker {
  final TtsSpeaker tts;
  VoiceSpeaker(this.tts);

  VoicePack pack = VoicePack.power;
  double _rate = 0.55;

  /// 숫자·카운트다운: 음악을 건드리지 않음 (짧고 크게 마스터링되어 있음)
  final _count = AudioPlayer(playerId: 'coach_count');

  /// 안내 문장: 재생 동안 다른 앱 음악을 살짝 줄임
  final _phrase = AudioPlayer(playerId: 'coach_phrase');

  late final Future<Map<String, int>> _index = _load();
  int _gen = 0;

  Future<Map<String, int>> _load() async {
    for (final (p, focus) in [(_count, AndroidAudioFocus.none), (_phrase, AndroidAudioFocus.gainTransientMayDuck)]) {
      await p.setReleaseMode(ReleaseMode.stop);
      await p.setAudioContext(AudioContext(
        android: AudioContextAndroid(
          contentType: AndroidContentType.speech,
          // 미디어 용도여야 안드로이드가 이 앱을 "미디어 버튼 세션"으로 잡아 이어폰 버튼이 코치로 온다
          usageType: AndroidUsageType.media,
          audioFocus: focus,
        ),
      ));
    }
    try {
      final m = jsonDecode(await rootBundle.loadString('assets/voice/manifest.json')) as Map<String, dynamic>;
      final list = (m['phrases'] as List).cast<String>();
      return {for (var i = 0; i < list.length; i++) list[i]: i};
    } catch (e) {
      debugPrint('voice manifest load failed: $e');
      return {};
    }
  }

  /// "여덟. 휴식 1분" → ["여덟", "휴식 1분"]
  static List<String> segments(String text) =>
      text.split(RegExp(r'[.,!?]\s*')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  /// manifest 앞쪽 64개 = 숫자 1~60 + 삼/이/일/시작
  static const _countClips = 64;

  @override
  Future<void> say(String text) async {
    final gen = ++_gen;
    if (pack == VoicePack.device) {
      await tts.say(text);
      return;
    }
    final index = await _index;
    final segs = segments(text);
    final ids = segs.map((s) => index[s]).toList();
    // 녹음에 없는 문장이 섞이면 문장 전체를 기기 음성으로 (목소리가 섞이지 않게)
    if (ids.any((i) => i == null)) {
      await _stopClips();
      if (gen == _gen) await tts.say(text);
      return;
    }
    await tts.stop();
    await _stopClips();
    for (var k = 0; k < ids.length; k++) {
      if (gen != _gen) return;
      final player = segs.length == 1 && ids[k]! < _countClips ? _count : _phrase;
      final Future<void> done = player.onPlayerComplete.first.then((_) {}).timeout(const Duration(seconds: 4), onTimeout: () {});
      try {
        await player.setPlaybackRate(_playbackRate);
        await player.play(AssetSource('voice/${pack.name}/${ids[k]!.toString().padLeft(3, '0')}.ogg'));
      } catch (e) {
        debugPrint('clip play failed: $e');
        return;
      }
      if (k < ids.length - 1) await done;
    }
  }

  double get _playbackRate => (_rate / 0.55).clamp(0.8, 1.35);

  Future<void> _stopClips() async {
    await Future.wait([_count.stop(), _phrase.stop()]);
  }

  @override
  Future<void> setRate(double rate) async {
    _rate = rate;
    await tts.setRate(rate);
  }

  @override
  Future<void> stop() async {
    _gen++;
    await _stopClips();
    await tts.stop();
  }
}
