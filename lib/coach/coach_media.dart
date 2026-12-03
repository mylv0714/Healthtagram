import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'korean_count.dart';
import 'voice_coach.dart';

/// 운동 중 미디어 세션.
/// - 잠금화면/알림: 종목 · 세트 · 횟수(휴식 남은 시간) + [일시정지/계속] [세트 완료]
/// - 이어폰 버튼: 한 번 = 시작/일시정지/계속, 두 번(다음 곡) = 세트 완료 / 휴식 건너뛰기
/// - 포그라운드 서비스 + CPU 웨이크락으로 화면이 꺼져도 카운트가 계속된다.
class CoachMedia extends BaseAudioHandler {
  CoachMedia._();

  static CoachMedia? _instance;
  static const _cpu = MethodChannel('healthtagram/cpu_lock');

  static Future<void> init() async {
    try {
      _instance = await AudioService.init(
        builder: CoachMedia._,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'healthtagram.coach',
          androidNotificationChannelName: '운동 코치',
          androidNotificationChannelDescription: '운동 중 세트·휴식 진행 상황',
          androidNotificationIcon: 'drawable/ic_stat_coach',
          // 일시정지 중에도 서비스를 유지해야 화면이 꺼진 채로 앱이 종료되지 않는다
          androidStopForegroundOnPause: false,
        ),
      );
    } catch (e) {
      debugPrint('media session init failed: $e');
    }
  }

  static CoachMedia? get I => _instance;

  CoachController? _c;
  String _lastSig = '';
  CoachPhase? _lastPhase;

  static const _setDone = MediaControl(androidIcon: 'drawable/ic_set_done', label: '세트 완료', action: MediaAction.skipToNext);

  /// 운동 시작 시 연결
  void attach(CoachController c) {
    _c?.removeListener(_sync);
    _c = c;
    c.addListener(_sync);
    _lastSig = '';
    _sync();
    _cpu.invokeMethod('acquire').catchError((_) => null);
  }

  /// 운동 종료 시 해제 (알림 제거, 서비스 종료)
  Future<void> detach() async {
    _c?.removeListener(_sync);
    _c = null;
    _cpu.invokeMethod('release').catchError((_) => null);
    playbackState.add(PlaybackState(processingState: AudioProcessingState.idle, playing: false));
    await super.stop();
  }

  /// 컨트롤러 상태 → 알림. 1초 미만 변화(템포 진행률 등)는 무시해서 알림 갱신을 아낀다.
  void _sync() {
    final c = _c;
    if (c == null) return;
    if (c.phase == CoachPhase.finished) {
      mediaItem.add(MediaItem(id: 'coach', title: '오늘 운동 끝 🎉', artist: '${c.session.doneSets}세트 완료', album: c.session.title));
      playbackState.add(PlaybackState(processingState: AudioProcessingState.ready, playing: false));
      return;
    }
    final restSec = c.restRemaining.ceil();
    // 세트가 시작될 때 이어폰 버튼을 코치 쪽으로 되찾는다 (음악 앱이 가져갔을 수 있음)
    if (c.phase == CoachPhase.countdown && _lastPhase != CoachPhase.countdown) {
      _cpu.invokeMethod('reclaim').catchError((_) => null);
    }
    _lastPhase = c.phase;
    final sig = '${c.exIndex}|${c.setIndex}|${c.phase.index}|${c.paused}|${c.reps}|${c.target}|$restSec|${c.countdown}';
    if (sig == _lastSig) return;
    _lastSig = sig;

    final ex = c.exercise.exercise;
    final kg = ex.weighted && c.set.kg > 0 ? ' · ${kgText(c.set.kg)}kg' : '';
    final status = switch (c.phase) {
      CoachPhase.ready => '대기 중 · 이어폰 버튼으로 시작',
      CoachPhase.countdown => '곧 시작 ${c.countdown}',
      CoachPhase.working => c.paused ? '일시정지 · ${c.reps} / ${c.target}회' : '${c.reps} / ${c.target}회',
      CoachPhase.resting => '휴식 ${restSec ~/ 60}:${(restSec % 60).toString().padLeft(2, '0')}${c.paused ? ' · 일시정지' : ''}',
      CoachPhase.finished => '완료',
    };
    final resting = c.phase == CoachPhase.resting;
    mediaItem.add(MediaItem(
      id: 'coach',
      title: '${ex.name} · ${c.setIndex + 1}/${c.exercise.sets.length}세트$kg',
      artist: status,
      album: c.session.title,
      duration: resting ? Duration(seconds: c.restTotal) : null,
    ));
    final active = !c.paused && c.phase != CoachPhase.ready;
    playbackState.add(PlaybackState(
      controls: [active ? MediaControl.pause : MediaControl.play, _setDone],
      systemActions: const {MediaAction.play, MediaAction.pause, MediaAction.skipToNext},
      androidCompactActionIndices: const [0, 1],
      processingState: AudioProcessingState.ready,
      // 재생 중/일시정지 상태가 잠금화면 버튼 모양(⏸/▶)을 정한다
      playing: active,
      updatePosition: resting ? Duration(seconds: (c.restTotal - c.restRemaining).round().clamp(0, c.restTotal)) : Duration.zero,
      speed: resting && active ? 1.0 : 0.0,
    ));
  }

  // ───────────────────────── 버튼
  @override
  Future<void> play() async {
    final c = _c;
    if (c == null) return;
    if (c.phase == CoachPhase.ready) {
      c.startSet();
    } else if (c.paused) {
      c.togglePause();
    }
  }

  @override
  Future<void> pause() async {
    final c = _c;
    if (c == null) return;
    if (c.phase == CoachPhase.ready) {
      c.startSet();
    } else {
      c.togglePause();
    }
  }

  /// 세트 완료 / 휴식 건너뛰기 / 대기 중이면 시작
  @override
  Future<void> skipToNext() async => _c?.next();

  /// 이어폰 버튼. 가운데 버튼(재생/일시정지)은 상태와 관계없이 토글한다.
  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    final c = _c;
    if (c == null) return;
    switch (button) {
      case MediaButton.media:
        if (c.phase == CoachPhase.ready) {
          c.startSet();
        } else {
          c.togglePause();
        }
      case MediaButton.next:
        c.next();
      case MediaButton.previous:
        break;
    }
  }

  @override
  Future<void> stop() async {
    // 알림을 쓸어 넘겨도 운동은 끝내지 않는다 (앱에서 종료)
  }
}
