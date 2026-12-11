import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/data/league.dart';

void main() {
  test('크루 대항전 행 파싱 (평균은 숫자·정수 모두)', () {
    final a = CrewStanding.fromRow({'crew_id': 'c1', 'name': '새벽반', 'emblem': '🌅', 'palette': 1, 'members': 3, 'days': 2, 'avg_days': 0.67});
    expect(a.avgDays, 0.67);
    expect(a.members, 3);
    final b = CrewStanding.fromRow({'crew_id': 'c2', 'name': 'x', 'emblem': null, 'palette': null, 'members': 2, 'days': 4, 'avg_days': 2});
    expect(b.avgDays, 2.0);
    expect(b.emblem, '💪');
  });
}
