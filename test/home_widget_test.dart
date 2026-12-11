import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/data/home_widget.dart';

void main() {
  test('위젯 데이터: 이번 주(월~일) 운동한 요일, 목표, 연속 출석, 다음 루틴', () {
    final now = DateTime(2026, 12, 11, 21); // 금
    final p = widgetPayload(
      now: now,
      activeDays: {DateTime(2026, 12, 6), DateTime(2026, 12, 8), DateTime(2026, 12, 10), DateTime(2026, 12, 11)},
      goal: 3,
      streak: 2,
      next: '5×5 A',
    );
    expect(p['weekStart'], '2026-12-07');
    expect(p['days'], [1, 3, 4]); // 지난주 일요일(12/6)은 빠짐
    expect(p['goal'], 3);
    expect(p['streak'], 2);
    expect(p['lastActive'], '2026-12-11');
    expect(p['next'], '5×5 A');
  });

  test('기록이 없으면 빈 주', () {
    final p = widgetPayload(now: DateTime(2026, 12, 7), activeDays: const {}, goal: 4, streak: 0, next: null);
    expect(p['days'], isEmpty);
    expect(p['lastActive'], isNull);
    expect(p['next'], isNull);
  });
}
