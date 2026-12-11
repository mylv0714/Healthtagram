import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/workout.dart';
import 'korean_count.dart';
import 'voice_pack.dart';

enum CountMode { tempo, manual }

enum CoachPhase { ready, countdown, working, resting, finished }

enum RepPhase { down, holdBottom, up, holdTop }

class CoachSettings extends ChangeNotifier {
  CountMode _mode = CountMode.tempo;
  Tempo _tempo = const Tempo(2, 0, 1, 1);
  bool _countDown = false;
  bool _autoStartNext = true;
  bool _haptics = true;
  double _speechRate = 0.55;
  /// 기본 목소리: 텐션 코치 (실사용 피드백, 2026-12-04)
  VoicePack _voicePack = VoicePack.hype;

  CountMode get mode => _mode;
  Tempo get tempo => _tempo;
  bool get countDown => _countDown;
  bool get autoStartNext => _autoStartNext;
  bool get haptics => _haptics;
  double get speechRate => _speechRate;
  VoicePack get voicePack => _voicePack;

  set mode(CountMode v) => _set(() => _mode = v);
  set tempo(Tempo v) => _set(() => _tempo = v);
  set countDown(bool v) => _set(() => _countDown = v);
  set autoStartNext(bool v) => _set(() => _autoStartNext = v);
  set haptics(bool v) => _set(() => _haptics = v);
  set speechRate(double v) => _set(() => _speechRate = v);
  set voicePack(VoicePack v) => _set(() => _voicePack = v);

  Map<String, dynamic> toJson() => {
        'mode': _mode.name,
        'tempo': [_tempo.down, _tempo.holdBottom, _tempo.up, _tempo.holdTop],
        'countDown': _countDown,
        'autoStartNext': _autoStartNext,
        'haptics': _haptics,
        'rate': _speechRate,
        'voice': _voicePack.name,
        'v': 2,
      };

  void loadJson(Map<String, dynamic> j) {
    _mode = CountMode.values.asNameMap()[j['mode']] ?? _mode;
    if (j['tempo'] case [num a, num b, num c, num d]) _tempo = Tempo(a.toDouble(), b.toDouble(), c.toDouble(), d.toDouble());
    _countDown = j['countDown'] as bool? ?? _countDown;
    _autoStartNext = j['autoStartNext'] as bool? ?? _autoStartNext;
    _haptics = j['haptics'] as bool? ?? _haptics;
    _speechRate = (j['rate'] as num?)?.toDouble() ?? _speechRate;
    // v2 이전 설정은 기본 목소리가 파워 트레이너였으므로 한 번 텐션 코치로 옮긴다
    _voicePack = j['v'] == null ? VoicePack.hype : (VoicePack.values.asNameMap()[j['voice']] ?? _voicePack);
    notifyListeners();
  }

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }
}

/// 음성 출력 추상화 (테스트에서는 가짜 구현 사용)
abstract class Speaker {
  Future<void> say(String text);
  Future<void> setRate(double rate);
  Future<void> stop();
}

/// 시간 소스 추상화 (테스트에서 시간을 직접 조작하기 위함)
abstract class CoachClock {
  double get seconds;
  void start();
  void stop();
}

class StopwatchClock implements CoachClock {
  final _sw = Stopwatch();
  @override
  double get seconds => _sw.elapsedMicroseconds / 1e6;
  @override
  void start() => _sw.start();
  @override
  void stop() => _sw.stop();
}

/// 종목의 지난 최고 기록 (무게, 추정 1RM, 맨몸 최다 반복). 기록이 없으면 모두 0
typedef Bests = ({double kg, double e1rm, int reps}) Function(String exerciseId);

/// 보이스 코치 상태 머신.
///
/// ready → countdown(3,2,1) → working(템포/수동) → resting → working … → finished
///
/// 템포 카운트는 Timer 누적 오차를 피하기 위해 시계 기준의 절대 시각(_phaseEnd)으로 스케줄링한다.
class CoachController extends ChangeNotifier {
  final WorkoutSession session;
  final CoachSettings settings;
  final Speaker speaker;
  final CoachClock clock;
  final void Function(HapticKind kind)? onHaptic;

  /// 신기록 회차를 알려 주기 위한 지난 최고 기록 (없으면 알리지 않음)
  final Bests? bests;

  CoachController({
    required this.session,
    required this.settings,
    required this.speaker,
    CoachClock? clock,
    this.onHaptic,
    this.bests,
    bool autoTick = true,
  }) : clock = clock ?? StopwatchClock() {
    this.clock.start();
    if (autoTick) _ticker = Timer.periodic(const Duration(milliseconds: 33), (_) => tick());
    speaker.setRate(settings.speechRate);
  }

  Timer? _ticker;

  int exIndex = 0;
  int setIndex = 0;
  CoachPhase phase = CoachPhase.ready;
  RepPhase repPhase = RepPhase.down;
  bool paused = false;

  /// 현재 템포 구간 진행률 0..1
  double phaseProgress = 0;
  int reps = 0;
  int countdown = 3;
  int restTotal = 0;
  double restRemaining = 0;

  /// 방금 끝난 세트 정보 (휴식 화면 표시용)
  String? lastSetLabel;

  /// 종목의 마지막 세트를 끝내고 쉬는 중이면 그 종목 번호 (휴식 화면에서 여유 횟수를 묻는다)
  int? askReserve;

  bool _started = false;
  double _phaseStart = 0;
  double _phaseEnd = 0;
  double _restEnd = 0;
  final Set<int> _restCuesSpoken = {};

  /// 이번 운동에서 신기록을 이미 알린 종목 (종목당 한 번)
  final Set<String> _prSpoken = {};

  // ───────────────────────── getters
  ExerciseEntry get exercise => session.exercises[exIndex];
  SetEntry get set => exercise.sets[setIndex];
  int get target => set.targetReps;
  bool get isTempo => settings.mode == CountMode.tempo;

  (int, int)? get _nextPos {
    if (setIndex + 1 < exercise.sets.length) return (exIndex, setIndex + 1);
    for (var e = exIndex + 1; e < session.exercises.length; e++) {
      if (session.exercises[e].sets.isNotEmpty) return (e, 0);
    }
    return null;
  }

  // ───────────────────────── 조작
  /// 세트 시작 (3,2,1 카운트다운 후 운동)
  void startSet() {
    if (phase == CoachPhase.finished) return;
    if (!_started) {
      _started = true;
      session.startedAt = DateTime.now();
    }
    paused = false;
    clock.start();
    reps = 0;
    set.doneReps = 0;
    phase = CoachPhase.countdown;
    countdown = 3;
    _phaseStart = clock.seconds;
    _phaseEnd = _phaseStart + 1;
    _say('삼');
    notifyListeners();
  }

  /// 수동 모드에서 한 개 완료
  void tapRep() {
    if (phase != CoachPhase.working || paused) return;
    if (isTempo) return;
    _onRep();
  }

  void adjustTarget(int delta) {
    final next = math.max(1, target + delta);
    if (next == target) return;
    set.targetReps = next;
    _haptic(HapticKind.light);
    if (phase == CoachPhase.working && reps >= next) {
      _completeSet();
      return;
    }
    if (phase == CoachPhase.working || phase == CoachPhase.ready || phase == CoachPhase.resting) {
      _say('목표 $next');
    }
    notifyListeners();
  }

  void togglePause() {
    if (phase == CoachPhase.finished || phase == CoachPhase.ready) return;
    paused = !paused;
    if (paused) {
      clock.stop();
      _say('일시정지');
    } else {
      clock.start();
      _say('계속');
    }
    notifyListeners();
  }

  /// 세트 완료 (조기 종료 포함). 실제 수행 횟수를 기록한다.
  void completeSetNow() {
    if (phase == CoachPhase.working || phase == CoachPhase.countdown) {
      _completeSet();
    } else if (phase == CoachPhase.ready) {
      startSet();
    }
  }

  /// 이어폰 '다음' 버튼 / 알림 '세트 완료': 상황에 맞는 다음 단계로
  void next() {
    if (paused && phase != CoachPhase.ready) {
      paused = false;
      clock.start();
    }
    switch (phase) {
      case CoachPhase.ready:
        startSet();
      case CoachPhase.countdown:
      case CoachPhase.working:
        _completeSet();
      case CoachPhase.resting:
        skipRest();
      case CoachPhase.finished:
        break;
    }
  }

  void skipRest() {
    if (phase != CoachPhase.resting) return;
    _beginWorking(announce: true);
  }

  void addRest(int seconds) {
    if (phase != CoachPhase.resting) return;
    final newRemaining = math.max(1.0, restRemaining + seconds);
    _restEnd += newRemaining - restRemaining;
    restRemaining = newRemaining;
    restTotal = math.max(restTotal + seconds, newRemaining.ceil());
    _restCuesSpoken
      ..removeWhere((c) => c < newRemaining)
      ..addAll(const [30, 10, 3, 2, 1].where((c) => c >= newRemaining));
    _say(seconds > 0 ? '휴식 $seconds초 추가' : '휴식 ${-seconds}초 감소');
    notifyListeners();
  }

  /// 여유 횟수 답 (휴식 화면 버튼)
  void setReserve(Reserve r) {
    final i = askReserve;
    if (i == null) return;
    session.exercises[i].reserve = r;
    askReserve = null;
    _haptic(HapticKind.light);
    notifyListeners();
  }

  /// 특정 세트로 이동 (운동 목록에서 선택)
  void jumpTo(int e, int s) {
    exIndex = e;
    setIndex = s;
    phase = CoachPhase.ready;
    paused = false;
    reps = 0;
    _say('${s + 1}세트');
    notifyListeners();
  }

  void finishWorkout() {
    session.endedAt = DateTime.now();
    phase = CoachPhase.finished;
    notifyListeners();
  }

  /// 외부(세트 편집 등)에서 세션을 수정한 뒤 화면 갱신
  void refresh() => notifyListeners();

  /// 설정 변경 후 미리듣기
  void preview() => speaker.say('하나, 둘, 셋, 넷');

  // ───────────────────────── 루프
  @visibleForTesting
  void tick() {
    if (paused || phase == CoachPhase.ready || phase == CoachPhase.finished) return;
    final t = clock.seconds;

    switch (phase) {
      case CoachPhase.countdown:
        while (t >= _phaseEnd && phase == CoachPhase.countdown) {
          countdown--;
          if (countdown > 0) {
            _say(sinoCount(countdown));
            _haptic(HapticKind.light);
            _phaseEnd += 1;
          } else {
            _beginWorking(announce: true, at: _phaseEnd);
          }
        }
        phaseProgress = ((t - (_phaseEnd - 1)) / 1).clamp(0, 1);
      case CoachPhase.working:
        if (isTempo) {
          while (t >= _phaseEnd && phase == CoachPhase.working) {
            _advanceRepPhase();
          }
          final dur = _phaseEnd - _phaseStart;
          phaseProgress = dur <= 0 ? 1 : ((t - _phaseStart) / dur).clamp(0, 1);
        }
      case CoachPhase.resting:
        restRemaining = math.max(0, _restEnd - t);
        _restCues();
        if (restRemaining <= 0) {
          if (settings.autoStartNext) {
            _beginWorking(announce: true, at: _restEnd);
          } else {
            phase = CoachPhase.ready;
            _say('휴식 끝');
          }
        }
      case CoachPhase.ready:
      case CoachPhase.finished:
        break;
    }
    notifyListeners();
  }

  void _beginWorking({required bool announce, double? at}) {
    phase = CoachPhase.working;
    askReserve = null;
    paused = false;
    reps = 0;
    set.doneReps = 0;
    _haptic(HapticKind.heavy);
    if (isTempo) {
      final start = at ?? clock.seconds;
      _enterRepPhase(RepPhase.down, start, firstRep: true);
    } else if (announce) {
      _say('시작');
    }
    notifyListeners();
  }

  double _dur(RepPhase p) {
    final tp = settings.tempo;
    return switch (p) {
      RepPhase.down => tp.down,
      RepPhase.holdBottom => tp.holdBottom,
      RepPhase.up => tp.up,
      RepPhase.holdTop => tp.holdTop,
    };
  }

  void _enterRepPhase(RepPhase p, double start, {bool firstRep = false}) {
    repPhase = p;
    _phaseStart = start;
    _phaseEnd = start + _dur(p);
    // 세트 중 음성은 숫자만. 첫 회 시작 신호만 예외.
    if (firstRep) _say('시작');
  }

  void _advanceRepPhase() {
    final end = _phaseEnd;
    switch (repPhase) {
      case RepPhase.down:
        _enterRepPhase(RepPhase.holdBottom, end);
      case RepPhase.holdBottom:
        _enterRepPhase(RepPhase.up, end);
      case RepPhase.up:
        _onRep();
        if (phase == CoachPhase.working) _enterRepPhase(RepPhase.holdTop, end);
      case RepPhase.holdTop:
        _enterRepPhase(RepPhase.down, end);
    }
  }

  /// 이번 회차로 지난 최고 기록을 넘었나 (무게 또는 추정 1RM, 맨몸은 반복 수). 종목당 처음 한 번만 true
  bool _prRep() {
    final b = bests?.call(exercise.exercise.id);
    final id = exercise.exercise.id;
    if (b == null || _prSpoken.contains(id)) return false;
    final weighted = exercise.exercise.weighted && set.kg > 0;
    final bool hit;
    if (weighted) {
      if (b.kg <= 0) return false; // 처음 하는 종목
      final e1 = reps == 1 ? set.kg : set.kg * (1 + reps / 30);
      hit = set.kg > b.kg || e1 > b.e1rm + 0.01;
    } else {
      if (b.reps <= 0) return false;
      hit = reps > b.reps;
    }
    if (hit) _prSpoken.add(id);
    return hit;
  }

  void _onRep() {
    reps++;
    set.doneReps = reps;
    final pr = _prRep();
    final remaining = target - reps;
    if (remaining <= 0) {
      _completeSet(pr: pr);
      return;
    }
    _haptic(pr ? HapticKind.heavy : HapticKind.medium);
    // 세트 중에는 숫자만 부른다 (지난 최고를 넘는 회차에만 한마디)
    final n = nativeCount(settings.countDown ? remaining : reps);
    _say(pr ? '$n, 신기록!' : n);
    notifyListeners();
  }

  void _completeSet({bool pr = false}) {
    final finishedSetNo = setIndex + 1;
    set.done = true;
    set.doneReps = reps;
    _haptic(HapticKind.heavy);
    lastSetLabel = '${exercise.exercise.name} $finishedSetNo세트 · $reps회';

    // 마지막 숫자를 부른 뒤 바로 휴식 안내 (거꾸로 세기면 마지막은 생략)
    final lastWord = pr ? '${nativeCount(reps)}, 신기록! ' : (reps > 0 && !settings.countDown ? '${nativeCount(reps)}. ' : '');
    final next = _nextPos;
    if (next == null) {
      finishWorkout();
      _say('$lastWord운동 끝');
      return;
    }
    final rest = exercise.exercise.restSeconds;
    // 종목의 마지막 세트였다면 여유를 묻는다 (다음 무게 판단에 쓰임)
    final lastOfExercise = next.$1 != exIndex;
    askReserve = lastOfExercise && reps > 0 ? exIndex : null;
    exIndex = next.$1;
    setIndex = next.$2;
    reps = 0;
    phase = CoachPhase.resting;
    restTotal = rest;
    _restEnd = clock.seconds + rest;
    restRemaining = rest.toDouble();
    _restCuesSpoken.clear();
    _say('$lastWord휴식 ${_restText(rest)}${askReserve != null ? '. 여유 몇 개였어요?' : ''}');
    notifyListeners();
  }

  void _restCues() {
    final r = restRemaining.ceil();
    void once(int at, String text) {
      if (r <= at && !_restCuesSpoken.contains(at) && restTotal > at) {
        _restCuesSpoken.add(at);
        _say(text);
      }
    }

    once(30, '30초');
    once(10, '10초');
    once(3, '삼');
    once(2, '이');
    once(1, '일');
  }


  String _restText(int s) => s >= 60 && s % 60 == 0 ? '${s ~/ 60}분' : (s > 60 ? '${s ~/ 60}분 ${s % 60}초' : '$s초');

  void _say(String text) => speaker.say(text);
  void _haptic(HapticKind k) {
    if (settings.haptics) onHaptic?.call(k);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    speaker.stop();
    super.dispose();
  }
}

enum HapticKind { light, medium, heavy }
