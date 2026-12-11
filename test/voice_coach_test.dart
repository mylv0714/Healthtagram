import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/coach/korean_count.dart';
import 'package:healthtagram/coach/voice_coach.dart';
import 'package:healthtagram/coach/voice_speaker.dart';
import 'package:healthtagram/data/exercises.dart';
import 'package:healthtagram/models/workout.dart';

class FakeSpeaker implements Speaker {
  final said = <String>[];
  @override
  Future<void> say(String text) async => said.add(text);
  @override
  Future<void> setRate(double rate) async {}
  @override
  Future<void> stop() async {}
}

class FakeClock implements CoachClock {
  double t = 0;
  bool running = false;
  @override
  double get seconds => t;
  @override
  void start() => running = true;
  @override
  void stop() => running = false;
}

void main() {
  late FakeSpeaker speaker;
  late FakeClock clock;
  late CoachSettings settings;

  CoachController make(List<(int, int)> sets, {int rest = 60}) {
    final ex = Exercise('t', '테스트프레스', BodyPart.chest, '바벨', restSeconds: rest);
    final session = WorkoutSession(title: 't', exercises: [
      ExerciseEntry(ex, [for (final (kg, reps) in sets) SetEntry(kg: kg.toDouble(), targetReps: reps)]),
    ]);
    return CoachController(session: session, settings: settings, speaker: speaker, clock: clock, autoTick: false);
  }

  /// 시계를 dt초 만큼 1/32초(이진수로 정확한 값) 단위로 흘리며 tick
  void run(CoachController c, double dt) {
    final end = clock.t + dt;
    while (clock.t < end - 1e-9) {
      clock.t += 1 / 32;
      c.tick();
    }
  }

  setUp(() {
    speaker = FakeSpeaker();
    clock = FakeClock();
    settings = CoachSettings()..tempo = const Tempo(1, 0, 1, 0);
  });

  test('korean native counting', () {
    expect(nativeCount(1), '하나');
    expect(nativeCount(10), '열');
    expect(nativeCount(12), '열둘');
    expect(nativeCount(20), '스물');
    expect(nativeCount(21), '스물하나');
    expect(nativeCountAdj(3), '세');
  });

  test('tempo mode counts reps on schedule and completes set into rest', () {
    final c = make([(60, 5), (60, 5)]);
    c.startSet();
    expect(c.phase, CoachPhase.countdown);
    run(c, 3.0); // 3,2,1 카운트다운
    expect(c.phase, CoachPhase.working);
    run(c, 2.0 * 3); // 1회 = 2초 → 3회
    expect(c.reps, 3);
    expect(speaker.said, contains('하나'));
    expect(speaker.said, contains('셋'));
    run(c, 2.0 * 2);
    expect(c.phase, CoachPhase.resting);
    expect(c.session.exercises.first.sets.first.done, isTrue);
    expect(c.session.exercises.first.sets.first.doneReps, 5);
    expect(c.setIndex, 1);
  });

  test('no drift: 20 reps at 2s tempo take 40s', () {
    final c = make([(60, 30)]);
    c.startSet();
    run(c, 3.0);
    run(c, 40.0);
    expect(c.reps, 20);
  });

  test('during a set the coach only says numbers', () {
    final c = make([(60, 8), (60, 8)]);
    c.startSet();
    run(c, 3.0); // 카운트다운: 삼, 이, 일 → 시작
    expect(speaker.said, ['삼', '이', '일', '시작']);
    speaker.said.clear();
    run(c, 2.0 * 7);
    expect(speaker.said, ['하나', '둘', '셋', '넷', '다섯', '여섯', '일곱']);
    speaker.said.clear();
    run(c, 2.0); // 8회째 → 마지막 숫자 + 휴식 안내
    expect(speaker.said.single, '여덟. 휴식 1분');
  });

  test('count-down mode says remaining numbers only', () {
    settings.countDown = true;
    final c = make([(60, 5), (60, 5)]);
    c.startSet();
    run(c, 3.0);
    speaker.said.clear();
    run(c, 2.0 * 4);
    expect(speaker.said, ['넷', '셋', '둘', '하나']);
  });

  test('manual mode counts only on tap and adjusts target', () {
    settings.mode = CountMode.manual;
    final c = make([(0, 3), (0, 3)]);
    c.startSet();
    run(c, 3.0);
    run(c, 10.0);
    expect(c.reps, 0);
    c.tapRep();
    c.tapRep();
    expect(c.reps, 2);
    c.adjustTarget(2); // 목표 5
    expect(c.target, 5);
    c.tapRep();
    c.tapRep();
    c.tapRep();
    expect(c.phase, CoachPhase.resting);
  });

  test('lowering target below done reps completes the set', () {
    settings.mode = CountMode.manual;
    final c = make([(0, 10), (0, 10)]);
    c.startSet();
    run(c, 3.0);
    for (var i = 0; i < 6; i++) {
      c.tapRep();
    }
    c.adjustTarget(-4); // 목표 6 → 즉시 완료
    expect(c.phase, CoachPhase.resting);
    expect(c.session.exercises.first.sets.first.doneReps, 6);
  });

  test('rest cues fire once and auto-start next set', () {
    final c = make([(60, 1), (60, 1)], rest: 40);
    c.startSet();
    run(c, 3.0 + 2.0);
    expect(c.phase, CoachPhase.resting);
    run(c, 40.0);
    expect(speaker.said.where((s) => s == '30초').length, 1);
    expect(speaker.said.any((s) => s.startsWith('10초')), isTrue);
    expect(c.phase, CoachPhase.working);
  });

  test('pause freezes progress', () {
    final c = make([(60, 10)]);
    c.startSet();
    run(c, 3.0 + 2.0 * 2);
    expect(c.reps, 2);
    c.togglePause();
    // 일시정지 중에는 tick이 무시됨
    for (var i = 0; i < 100; i++) {
      c.tick();
    }
    expect(c.reps, 2);
  });

  test('finishing last set finishes workout', () {
    final c = make([(60, 2)]);
    c.startSet();
    run(c, 3.0 + 4.0);
    expect(c.phase, CoachPhase.finished);
  });

  test('next(): earbud next button completes set, skips rest, starts set', () {
    final c = make([(60, 10), (60, 10)], rest: 60);
    c.next(); // 대기 → 세트 시작
    expect(c.phase, CoachPhase.countdown);
    run(c, 3.0 + 2.0 * 3);
    expect(c.reps, 3);
    c.togglePause();
    c.next(); // 일시정지 중이어도 세트 완료
    expect(c.phase, CoachPhase.resting);
    expect(c.paused, isFalse);
    expect(c.session.exercises.first.sets.first.doneReps, 3);
    c.next(); // 휴식 건너뛰기
    expect(c.phase, CoachPhase.working);
  });

  test('종목의 마지막 세트 뒤에만 여유 횟수를 묻고, 답을 기록한다', () {
    final a = Exercise('a', '스쿼트', BodyPart.legs, '바벨', restSeconds: 60);
    final b = Exercise('b', '레그프레스', BodyPart.legs, '머신', restSeconds: 60);
    final session = WorkoutSession(title: 't', exercises: [
      ExerciseEntry(a, [SetEntry(kg: 100, targetReps: 1), SetEntry(kg: 100, targetReps: 1)]),
      ExerciseEntry(b, [SetEntry(kg: 150, targetReps: 1)]),
    ]);
    settings.mode = CountMode.manual;
    final c = CoachController(session: session, settings: settings, speaker: speaker, clock: clock, autoTick: false);
    c.startSet();
    run(c, 3.0);
    c.tapRep(); // 1세트 완료(목표 1회) → 휴식, 아직 묻지 않음
    expect(c.phase, CoachPhase.resting);
    expect(c.askReserve, isNull);
    expect(speaker.said.where((t) => t.contains('여유')), isEmpty);
    c.skipRest();
    c.tapRep(); // 2세트(종목 마지막) 완료 → 묻기
    expect(c.phase, CoachPhase.resting);
    expect(c.askReserve, 0);
    expect(speaker.said.last, contains('여유'));
    c.setReserve(Reserve.plenty);
    expect(session.exercises.first.reserve, Reserve.plenty);
    expect(c.askReserve, isNull);
  });

  test('지난 최고 기록을 넘는 회차에만 "숫자, 신기록!" (종목당 한 번)', () {
    settings.mode = CountMode.manual;
    final ex = Exercise('b', '벤치', BodyPart.chest, '바벨', restSeconds: 60);
    final session = WorkoutSession(title: 't', exercises: [
      ExerciseEntry(ex, [SetEntry(kg: 60, targetReps: 10), SetEntry(kg: 60, targetReps: 10)]),
    ]);
    // 지난 최고: 60kg × 8회 (추정 1RM 76)
    final c = CoachController(
      session: session,
      settings: settings,
      speaker: speaker,
      clock: clock,
      autoTick: false,
      bests: (_) => (kg: 60.0, e1rm: 60 * (1 + 8 / 30), reps: 8),
    );
    c.startSet();
    run(c, 3.0);
    for (var i = 0; i < 10; i++) {
      c.tapRep();
    }
    expect(speaker.said, contains('여덟'));
    expect(speaker.said, contains('아홉, 신기록!'));
    expect(speaker.said.where((t) => t.contains('신기록')).length, 1);
    c.skipRest();
    for (var i = 0; i < 10; i++) {
      c.tapRep();
    }
    expect(speaker.said.where((t) => t.contains('신기록')).length, 1); // 두 번째 세트에서는 다시 말하지 않음
  });

  test('처음 하는 종목이면 신기록을 말하지 않는다', () {
    settings.mode = CountMode.manual;
    final ex = Exercise('n', '새 종목', BodyPart.chest, '바벨', restSeconds: 60);
    final session = WorkoutSession(title: 't', exercises: [ExerciseEntry(ex, [SetEntry(kg: 60, targetReps: 3)])]);
    final c = CoachController(
      session: session,
      settings: settings,
      speaker: speaker,
      clock: clock,
      autoTick: false,
      bests: (_) => (kg: 0.0, e1rm: 0.0, reps: 0),
    );
    c.startSet();
    run(c, 3.0);
    for (var i = 0; i < 3; i++) {
      c.tapRep();
    }
    expect(speaker.said.where((t) => t.contains('신기록')), isEmpty);
  });

  test('새 안내 문장은 모두 녹음된 클립으로 재생된다 (기기 음성으로 바뀌지 않음)', () {
    final phrases = ((jsonDecode(File('assets/voice/manifest.json').readAsStringSync()) as Map)['phrases'] as List).cast<String>().toSet();
    for (final text in ['아홉, 신기록!', '여덟. 휴식 2분. 여유 몇 개였어요?', '다섯, 신기록! 휴식 1분 30초. 여유 몇 개였어요?']) {
      expect(VoiceSpeaker.segments(text).every(phrases.contains), isTrue, reason: text);
    }
  });

  test('routine presets build sessions', () {
    final byId = {for (final e in defaultExercises) e.id: e};
    for (final r in defaultRoutines()) {
      final s = r.toSession((id) => byId[id]);
      expect(s.exercises.length, r.items.length);
      expect(s.exercises, isNotEmpty);
    }
  });
}
