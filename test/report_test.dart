import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/data/report.dart';
import 'package:healthtagram/models/history.dart';
import 'package:healthtagram/models/report.dart';
import 'package:healthtagram/models/workout.dart';

WorkoutRecord rec(DateTime at, double kg, int reps, {List<PrHit> prs = const [], BodyPart part = BodyPart.chest}) => WorkoutRecord(
      id: 'w${at.millisecondsSinceEpoch}',
      title: 't',
      start: at,
      end: at.add(const Duration(minutes: 50)),
      exercises: [
        ExerciseLog(exerciseId: 'bench', name: '벤치프레스', part: part, weighted: true, sets: [SetLog(kg, reps, reps), SetLog(kg, reps, reps)]),
      ],
      prs: prs,
    );

void main() {
  // 2026-12-07(월) ~ 12-13(일)
  final week = DateTime(2026, 12, 7);
  final prev = DateTime(2026, 11, 30);

  test('주간 집계: 운동·출석·볼륨 변화·신기록·체중', () {
    final records = [
      rec(DateTime(2026, 12, 8, 7), 60, 10, prs: const [PrHit('bench', '벤치프레스', PrKind.weight, 60, 57.5)]),
      rec(DateTime(2026, 12, 10, 7), 60, 10),
      rec(DateTime(2026, 12, 12, 7), 50, 10, part: BodyPart.legs),
      rec(DateTime(2026, 12, 1, 7), 50, 10), // 지난주
      rec(DateTime(2026, 12, 14, 7), 99, 10), // 다음 주 (제외)
    ];
    final r = buildWeekReport(
      week,
      records: records,
      goal: 3,
      checkinDays: {DateTime(2026, 12, 8), DateTime(2026, 12, 9), DateTime(2026, 12, 10)},
      weights: [(DateTime(2026, 12, 6), 75.0), (DateTime(2026, 12, 8), 74.8), (DateTime(2026, 12, 13), 74.2)],
    );
    expect(r.workouts, 3);
    expect(r.goalMet, isTrue);
    expect(r.checkins, 4); // 출석 3일 + 운동만 한 12일
    expect(r.volume, 600 * 2 + 600 * 2 + 500 * 2);
    expect(r.prevVolume, 1000);
    expect(r.volumeChange, closeTo(2.4, 1e-9));
    expect(r.prs, 1);
    expect(r.prLines, ['벤치프레스 최고 무게 60kg']);
    expect(r.weightFrom, 75.0); // 주 시작 직전 마지막 기록부터
    expect(r.weightTo, 74.2);
    expect(r.topPart, '가슴');
    expect(r.coachLine, contains('신기록'));
  });

  test('운동이 없던 주', () {
    final r = buildWeekReport(prev, records: const [], goal: 3, checkinDays: const {}, weights: const []);
    expect(r.empty, isTrue);
    expect(r.volumeChange, isNull);
    expect(r.coachLine, contains('쉬어'));
  });

  test('목표 미달이면 남은 횟수를 말한다', () {
    final r = buildWeekReport(week, records: [rec(DateTime(2026, 12, 8, 7), 60, 10)], goal: 4, checkinDays: const {}, weights: const []);
    expect(r.goalMet, isFalse);
    expect(r.coachLine, contains('3회'));
  });

  test('진행 중인 주는 아직 남은 횟수로 말한다', () {
    final r = buildWeekReport(week,
        records: [rec(DateTime(2026, 12, 8, 7), 60, 10)], goal: 4, checkinDays: const {}, weights: const [], now: DateTime(2026, 12, 11, 9));
    expect(r.coachLine, contains('3회 남았어요'));
    final empty = buildWeekReport(week, records: const [], goal: 4, checkinDays: const {}, weights: const [], now: DateTime(2026, 12, 8));
    expect(empty.coachLine, isNot(contains('쉬어')));
  });

  test('공유용 json 왕복과 제목', () {
    final r = buildWeekReport(week, records: [rec(DateTime(2026, 12, 8, 7), 60, 10)], goal: 2, checkinDays: const {}, weights: const []);
    final back = WeekReport.fromJson(r.toJson());
    expect(back.workouts, 1);
    expect(back.volume, r.volume);
    expect(back.coachLine, r.coachLine);
    expect(r.title, '12월 2주차');
    expect(r.range, '12.7 – 12.13');
  });
}
