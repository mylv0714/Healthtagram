import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/data/reminder.dart';

void main() {
  test('앞으로 7일, 지난 시각·이미 운동한 오늘은 빼고 예약', () {
    final plan = reminderPlan(now: DateTime(2026, 12, 12, 18, 0), hour: 19, minute: 0, doneToday: false, streak: 3, next: '5×5 A');
    expect(plan.length, 7);
    expect(plan.first.at, DateTime(2026, 12, 12, 19, 0));
    expect(plan.first.title, contains('3일 연속'));
    expect(plan.first.body, contains('5×5 A'));
    expect(plan.last.at, DateTime(2026, 12, 18, 19, 0));

    final late = reminderPlan(now: DateTime(2026, 12, 12, 20, 0), hour: 19, minute: 0, doneToday: false, streak: 0, next: null);
    expect(late.first.at, DateTime(2026, 12, 13, 19, 0)); // 오늘 시각은 지남
    expect(late.length, 6);

    final done = reminderPlan(now: DateTime(2026, 12, 12, 8, 0), hour: 19, minute: 0, doneToday: true, streak: 4, next: '하체');
    expect(done.first.at, DateTime(2026, 12, 13, 19, 0)); // 오늘은 이미 운동함
  });

  test('연속 기록은 오늘 알림에만 쓰고, 이후 날은 일반 문구', () {
    final plan = reminderPlan(now: DateTime(2026, 12, 12, 8, 0), hour: 7, minute: 30, doneToday: false, streak: 5, next: '밀기');
    expect(plan.first.at, DateTime(2026, 12, 13, 7, 30));
    expect(plan.every((p) => !p.title.contains('연속')), isTrue); // 오늘 07:30 은 지남 → 내일부터는 연속 일수를 알 수 없음
  });
}
