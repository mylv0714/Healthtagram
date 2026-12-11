import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/data/exercises.dart';
import 'package:healthtagram/data/programs.dart';
import 'package:healthtagram/models/history.dart';

WorkoutRecord done(String routineId, DateTime at) =>
    WorkoutRecord(id: 'w${at.millisecondsSinceEpoch}', title: 't', routineId: routineId, start: at, end: at.add(const Duration(hours: 1)), exercises: const []);

void main() {
  final p = programs.firstWhere((p) => p.id == 'p55');
  final start = DateTime(2026, 12, 7);

  test('프로그램 루틴은 모두 기본 종목으로 만들어진다', () {
    for (final pr in programs) {
      final rs = pr.routines();
      expect(rs, isNotEmpty);
      expect(rs.map((r) => r.id).toSet().length, rs.length);
      for (final r in rs) {
        expect(r.id, startsWith('${pr.id}_'));
        expect(r.items, isNotEmpty);
        final known = {for (final e in defaultExercises) e.id};
        for (final i in r.items) {
          expect(known, contains(i.exerciseId), reason: '${r.name}: ${i.exerciseId}');
        }
      }
    }
  });

  test('다음 루틴: 처음엔 첫 번째, 그다음은 순서대로 돌아간다 (시작 전 기록은 무시)', () {
    final ap = ActiveProgram(p.id, start);
    expect(nextRoutineId(ap, const []), 'p55_a');
    final records = [
      done('p55_a', DateTime(2026, 12, 9)),
      done('r_push', DateTime(2026, 12, 8)),
    ]; // 최신이 먼저
    expect(nextRoutineId(ap, records), 'p55_b');
    expect(nextRoutineId(ap, [done('p55_b', DateTime(2026, 12, 11)), ...records]), 'p55_a');
    expect(nextRoutineId(ap, [done('p55_b', DateTime(2026, 12, 1))]), 'p55_a'); // 시작 전
  });

  test('진행: 몇 주차, 몇 회째, 끝났는지', () {
    final ap = ActiveProgram(p.id, start);
    final records = [done('p55_b', DateTime(2026, 12, 16)), done('p55_a', DateTime(2026, 12, 14)), done('r_push', DateTime(2026, 12, 15))];
    final pr = progressOf(ap, records, DateTime(2026, 12, 16, 20));
    expect(pr.week, 2);
    expect(pr.sessions, 2);
    expect(pr.finished, isFalse);
    expect(progressOf(ap, records, DateTime(2027, 3, 2)).finished, isTrue); // 12주 지남
  });

  test('json 왕복', () {
    final ap = ActiveProgram(p.id, start);
    final back = ActiveProgram.fromJson(ap.toJson());
    expect(back.programId, 'p55');
    expect(back.start, start);
  });
}
