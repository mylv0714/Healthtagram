import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/data/history.dart';
import 'package:healthtagram/data/progression.dart';
import 'package:healthtagram/models/history.dart';
import 'package:healthtagram/models/routine.dart';
import 'package:healthtagram/models/workout.dart';
import 'package:shared_preferences/shared_preferences.dart';

const squat = Exercise('squat', '바벨 스쿼트', BodyPart.legs, '바벨', restSeconds: 150);
const bench = Exercise('bench', '벤치프레스', BodyPart.chest, '바벨');
const pushup = Exercise('pushup', '푸쉬업', BodyPart.chest, '맨몸', weighted: false);

/// [sets] = (kg, 수행 횟수, 목표 횟수). 수행 0 이면 하지 않은 세트
WorkoutSession session(DateTime at, Exercise ex, List<(double, int, int)> sets) {
  final s = WorkoutSession(
    title: '테스트',
    startedAt: at,
    exercises: [
      ExerciseEntry(ex, [
        for (final (kg, reps, target) in sets) SetEntry(kg: kg, targetReps: target, doneReps: reps, done: reps > 0),
      ]),
    ],
  );
  s.endedAt = at.add(const Duration(minutes: 40));
  return s;
}

ExerciseLog log(Exercise ex, List<(double, int, int)> sets, {int skipped = 0, Reserve? reserve}) => ExerciseLog(
      exerciseId: ex.id,
      name: ex.name,
      part: ex.part,
      weighted: ex.weighted,
      sets: [for (final (kg, r, t) in sets) SetLog(kg, r, t)],
      skipped: skipped,
      reserve: reserve,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('ht_history');
    History.I.records = [];
    await History.I.load(await SharedPreferences.getInstance(), file: File('${tmp.path}/history.json'));
  });

  tearDown(() async {
    // 백그라운드 저장이 끝난 뒤 정리 (Windows 는 열린 파일을 지울 수 없음)
    await Future<void>.delayed(const Duration(milliseconds: 100));
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  group('history', () {
    test('saves finished sets, once per session, and reloads from disk', () async {
      final s = session(DateTime(2026, 12, 1, 7), squat, [(60, 10, 10), (80, 8, 8), (80, 0, 8)]);
      final rec = History.I.save(s)!;
      expect(rec.exercises.single.sets.length, 2);
      expect(rec.exercises.single.skipped, 1);
      expect(rec.volume, 60 * 10 + 80 * 8);
      expect(History.I.save(s), same(rec)); // 두 번 저장하지 않음
      expect(History.I.records.length, 1);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      History.I.records = [];
      await History.I.load(await SharedPreferences.getInstance(), file: File('${tmp.path}/history.json'));
      expect(History.I.records.single.exercises.single.maxKg, 80);
    });

    test('nothing saved when no set was completed', () {
      expect(History.I.save(session(DateTime(2026, 12, 1), squat, [(60, 0, 10)])), isNull);
    });

    test('PR: first time is not a PR, heavier next time is', () {
      final first = History.I.save(session(DateTime(2026, 12, 1), squat, [(80, 5, 5)]))!;
      expect(first.prs, isEmpty);
      final second = History.I.save(session(DateTime(2026, 12, 3), squat, [(85, 3, 5)]))!;
      expect(second.prs.single.kind, PrKind.weight);
      expect(second.prs.single.value, 85);
      expect(second.prs.single.previous, 80);
      // 같은 무게로 더 많이 → 추정 1RM 신기록
      final third = History.I.save(session(DateTime(2026, 12, 5), squat, [(85, 6, 5)]))!;
      expect(third.prs.single.kind, PrKind.e1rm);
    });

    test('previous text comes from the last log', () {
      History.I.save(session(DateTime(2026, 12, 1), bench, [(60, 10, 10), (70, 7, 8)]));
      expect(History.I.previousText('bench', 0), '60 × 10');
      expect(History.I.previousText('bench', 1), '70 × 7');
      expect(History.I.previousText('bench', 4), '70 × 7'); // 세트가 더 많으면 마지막 세트
      expect(History.I.previousText('squat', 0), isNull);
    });

    test('week stats and goal streak', () {
      final now = DateTime(2026, 12, 4, 12); // 금요일
      History.I.goal = 2;
      for (final d in [DateTime(2026, 12, 1), DateTime(2026, 12, 3), DateTime(2026, 11, 24), DateTime(2026, 11, 26)]) {
        History.I.save(session(d, squat, [(100, 5, 5)]));
      }
      expect(History.I.daysInWeek(now), 2);
      expect(History.I.goalWeekStreak(now), 2);
      final weeks = History.I.weeklyVolume(3, now);
      expect(weeks.map((w) => w.$2), [0, 1000, 1000]);
    });
  });

  group('backup merge', () {
    test('merges remote records once, newest first, and skips ones deleted here', () {
      final a = History.I.save(session(DateTime(2026, 12, 2), bench, [(60, 8, 8)]))!;
      final remote = [
        WorkoutRecord.fromJson(a.toJson()), // 이미 있는 기록
        WorkoutRecord(id: 'wremote1', title: '다른 폰', start: DateTime(2026, 12, 4), end: DateTime(2026, 12, 4, 1), exercises: [log(bench, [(65, 8, 8)])]),
        WorkoutRecord(id: 'wremote2', title: '다른 폰', start: DateTime(2026, 11, 30), end: DateTime(2026, 11, 30, 1), exercises: [log(bench, [(55, 8, 8)])]),
      ];
      expect(History.I.mergeRemote(remote), 2);
      expect(History.I.records.map((r) => r.id), ['wremote1', a.id, 'wremote2']);
      expect(History.I.mergeRemote(remote), 0); // 두 번 합쳐도 그대로

      History.I.delete('wremote1');
      expect(History.I.pendingDeletes, contains('wremote1'));
      expect(History.I.mergeRemote(remote), 0); // 지운 기록은 다시 받지 않음
      History.I.deleteSynced('wremote1');
      expect(History.I.pendingDeletes, isEmpty);
    });
  });

  group('reserve (여유 횟수)', () {
    test('목표를 채웠어도 한계였다면 같은 무게로 한 번 더', () {
      final p = decide(bench, [log(bench, [(60, 8, 8)], reserve: Reserve.limit)]);
      expect(p.kind, ProgressKind.same);
      expect(p.reason, contains('한계'));
    });

    test('3개 이상 여유 → 두 단계 올림, 1~2개·미응답 → 한 단계', () {
      expect(decide(squat, [log(squat, [(100, 5, 5)], reserve: Reserve.plenty)]).deltaKg, 10);
      expect(decide(squat, [log(squat, [(100, 5, 5)], reserve: Reserve.some)]).deltaKg, 5);
      expect(decide(squat, [log(squat, [(100, 5, 5)])]).deltaKg, 5);
    });

    test('목표를 못 채웠으면 여유 답과 관계없이 기존 규칙', () {
      expect(decide(bench, [log(bench, [(60, 6, 8)], reserve: Reserve.plenty)]).kind, ProgressKind.same);
    });

    test('맨몸: 여유 많으면 +2회, 한계면 그대로', () {
      expect(decide(pushup, [log(pushup, [(0, 15, 15)], reserve: Reserve.plenty)]).deltaReps, 2);
      expect(decide(pushup, [log(pushup, [(0, 15, 15)], reserve: Reserve.limit)]).kind, ProgressKind.same);
    });

    test('세션의 답이 기록에 저장되고, 운동 후 답해도 기록이 바뀐다', () async {
      final s = session(DateTime(2026, 12, 2, 7), bench, [(60, 8, 8)]);
      s.exercises.first.reserve = Reserve.some;
      final rec = History.I.save(s)!;
      expect(rec.exercises.first.reserve, Reserve.some);
      expect(WorkoutRecord.fromJson(rec.toJson()).exercises.first.reserve, Reserve.some);

      History.I.setReserve(rec.id, 'bench', Reserve.limit);
      expect(History.I.byId(rec.id)!.exercises.first.reserve, Reserve.limit);
      expect(decide(bench, History.I.logsFor('bench')).kind, ProgressKind.same);
    });
  });

  group('progression', () {
    test('같은 무게로 하는 계획(5×5)은 지난번 최고 무게를 모든 세트에 쓴다 (지난번이 피라미드여도)', () {
      final last = log(bench, [(40, 12, 12), (60, 10, 10), (65, 8, 8), (70, 6, 6)]);
      final plan = [for (var i = 0; i < 5; i++) PlannedSet(30, 5)];
      final same = applyProgress(bench, plan, last, const Progress(ProgressKind.same));
      expect(same.map((s) => s.kg), [70, 70, 70, 70, 70]);
      final up = applyProgress(bench, plan, last, decide(bench, [last]));
      expect(up.map((s) => s.kg), [72.5, 72.5, 72.5, 72.5, 72.5]);
      expect(up.map((s) => s.reps), [5, 5, 5, 5, 5]);
    });

    test('all targets hit → barbell legs +5kg, chest +2.5kg', () {
      expect(decide(squat, [log(squat, [(100, 5, 5), (100, 5, 5)])]).deltaKg, 5);
      expect(decide(bench, [log(bench, [(60, 8, 8)])]).deltaKg, 2.5);
    });

    test('missed a little → same weight; missed twice badly → deload', () {
      expect(decide(bench, [log(bench, [(60, 8, 8), (60, 7, 8)])]).kind, ProgressKind.same);
      final bad = log(bench, [(60, 4, 8), (60, 3, 8)]);
      expect(decide(bench, [bad]).kind, ProgressKind.same);
      expect(decide(bench, [bad, bad]).kind, ProgressKind.deload);
    });

    test('skipped sets count as not finished', () {
      expect(decide(bench, [log(bench, [(60, 8, 8)], skipped: 1)]).kind, ProgressKind.same);
    });

    test('bodyweight → +1 rep', () {
      final p = decide(pushup, [log(pushup, [(0, 15, 15)])]);
      expect(p.kind, ProgressKind.moreReps);
      final sets = applyProgress(pushup, [PlannedSet(0, 15)], log(pushup, [(0, 15, 15)]), p);
      expect(sets.single.reps, 16);
    });

    test('apply: warm-up sets keep weight, working sets go up; plan reps kept', () {
      final last = log(squat, [(40, 10, 10), (100, 5, 5), (100, 5, 5)]);
      final plan = [PlannedSet(40, 10), PlannedSet(90, 5), PlannedSet(90, 5)];
      final sets = applyProgress(squat, plan, last, decide(squat, [last]));
      expect(sets.map((s) => s.kg), [40, 105, 105]);
      expect(sets.map((s) => s.reps), [10, 5, 5]);
    });

    test('sets not done last time keep the routine plan', () {
      final last = log(bench, [(40, 12, 12)], skipped: 3);
      final plan = [PlannedSet(40, 12), PlannedSet(60, 10), PlannedSet(65, 8), PlannedSet(70, 6)];
      final sets = applyProgress(bench, plan, last, decide(bench, [last]));
      expect(sets.map((s) => s.kg), [40, 60, 65, 70]);
    });

    test('deload rounds down to the equipment step', () {
      final last = log(squat, [(100, 2, 5)]);
      final sets = applyProgress(squat, [PlannedSet(100, 5)], last, const Progress(ProgressKind.deload));
      expect(sets.single.kg, 90);
    });

    test('history plan uses suggestion only when auto progress is on', () {
      History.I.save(session(DateTime(2026, 12, 1), bench, [(60, 8, 8), (60, 8, 8)]));
      final plan = [PlannedSet(50, 8), PlannedSet(50, 8)];
      expect(History.I.planLine(bench, plan).sets.map((s) => s.kg), [62.5, 62.5]);
      History.I.auto = false;
      expect(History.I.planLine(bench, plan).sets.map((s) => s.kg), [50, 50]);
      History.I.auto = true;
    });
  });
}
