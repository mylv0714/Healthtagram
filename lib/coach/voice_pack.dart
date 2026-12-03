import 'package:flutter/material.dart';

/// 코치 목소리.
/// 기기 TTS 대신 신경망 음성으로 미리 녹음·마스터링한 클립 팩을 재생한다.
/// (`assets/voice/{pack}/NNN.ogg`, 문구 목록은 `assets/voice/manifest.json`)
enum VoicePack { power, hype, calm, device }

extension VoicePackX on VoicePack {
  String get label => const {
        VoicePack.power: '파워 트레이너',
        VoicePack.hype: '텐션 코치',
        VoicePack.calm: '차분한 코치',
        VoicePack.device: '기기 기본 음성',
      }[this]!;

  String get desc => const {
        VoicePack.power: '낮고 묵직한 남자 · 힘있게',
        VoicePack.hype: '밝고 힘찬 여자 · 경쾌하게',
        VoicePack.calm: '또렷하고 담백한 남자',
        VoicePack.device: '휴대폰 내장 TTS',
      }[this]!;

  String get emoji => const {
        VoicePack.power: '🦍',
        VoicePack.hype: '⚡',
        VoicePack.calm: '🎧',
        VoicePack.device: '📱',
      }[this]!;

  Color get color => const {
        VoicePack.power: Color(0xFFFF6B2C),
        VoicePack.hype: Color(0xFFFF4F8B),
        VoicePack.calm: Color(0xFF4FC3FF),
        VoicePack.device: Color(0xFF8C919B),
      }[this]!;
}

