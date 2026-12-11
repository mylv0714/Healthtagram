import '../models/history.dart';
import '../models/report.dart';
import '../models/workout.dart';

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// [weekStart] (월요일 0시) 주의 리포트.
/// [checkinDays] 출석 인증한 날, [weights] (날짜, 체중) 오래된 순.
/// [now] 가 이 주 안이면 '진행 중' 말투로 한 줄 평을 만든다.
WeekReport buildWeekReport(
  DateTime weekStart, {
  required List<WorkoutRecord> records,
  required int goal,
  required Set<DateTime> checkinDays,
  required List<(DateTime, double)> weights,
  DateTime? now,
}) {
  final end = weekStart.add(const Duration(days: 7));
  List<WorkoutRecord> inWeek(DateTime s) => records.where((r) => !r.start.isBefore(s) && r.start.isBefore(s.add(const Duration(days: 7)))).toList();
  int daysOf(List<WorkoutRecord> rs) => {for (final r in rs) _day(r.start)}.length;

  final week = inWeek(weekStart);
  final prev = inWeek(weekStart.subtract(const Duration(days: 7)));
  final workouts = daysOf(week);
  final active = {
    for (final d in checkinDays) if (!d.isBefore(weekStart) && d.isBefore(end)) _day(d),
    for (final r in week) _day(r.start),
  };

  final prs = [for (final r in week) ...r.prs];

  // 가장 많이 한 부위 (세트 수)
  final byPart = <BodyPart, int>{};
  for (final r in week) {
    r.setsByPart.forEach((p, n) => byPart[p] = (byPart[p] ?? 0) + n);
  }
  final top = byPart.entries.fold<MapEntry<BodyPart, int>?>(null, (a, e) => a == null || e.value > a.value ? e : a);

  // 체중: 주 시작 직전 마지막 기록(없으면 이번 주 첫 기록) → 이번 주 마지막 기록
  double? wFrom, wTo;
  final before = weights.where((w) => w.$1.isBefore(weekStart)).toList();
  final during = weights.where((w) => !w.$1.isBefore(weekStart) && w.$1.isBefore(end)).toList();
  if (during.isNotEmpty) {
    wTo = during.last.$2;
    if (before.isNotEmpty) {
      wFrom = before.last.$2;
    } else if (during.length > 1) {
      wFrom = during.first.$2;
    }
  }

  // 이 주까지 목표를 연속으로 채운 주 수
  var streak = 0;
  for (var s = weekStart; daysOf(inWeek(s)) >= goal; s = s.subtract(const Duration(days: 7))) {
    streak++;
  }

  final volume = week.fold(0.0, (a, r) => a + r.volume);
  final prevVolume = prev.fold(0.0, (a, r) => a + r.volume);

  final draft = WeekReport(
    weekStart: weekStart,
    workouts: workouts,
    goal: goal,
    checkins: active.length,
    sets: week.fold(0, (a, r) => a + r.sets),
    volume: volume,
    prevVolume: prevVolume,
    prs: prs.length,
    prLines: [for (final p in prs.take(3)) '${p.name} ${p.label} ${p.valueText}'],
    weightFrom: wFrom,
    weightTo: wTo,
    topPart: top?.key.label,
    goalStreak: streak,
    coachLine: '',
  );
  final ongoing = now != null && !now.isBefore(weekStart) && now.isBefore(end);
  return WeekReport.fromJson({...draft.toJson(), 'line': _coachLine(draft, ongoing: ongoing)});
}

/// 코치 한 줄 평: 가장 자랑할 만한 것 하나만
String _coachLine(WeekReport r, {required bool ongoing}) {
  if (r.empty) return ongoing ? '이번 주 첫 운동을 기다리고 있어요. 오늘 시작해 볼까요?' : '쉬어 간 주예요. 이번 주 첫 운동으로 다시 시작해요';
  final up = r.volumeChange;
  if (r.goalMet && r.prs > 0) return '목표 달성에 신기록 ${r.prs}개! 완벽한 한 주였어요';
  if (r.goalMet && r.goalStreak >= 2) return '목표 ${r.goalStreak}주 연속 달성! 이 흐름 그대로 가요';
  if (r.goalMet) return '이번 주 목표 달성! 꾸준함이 실력이에요';
  if (r.prs > 0) return '신기록 ${r.prs}개! 확실히 강해지고 있어요';
  if (up != null && up >= 0.1) return '지난주보다 볼륨 ${(up * 100).round()}% 증가! 잘하고 있어요';
  return ongoing ? '목표까지 ${r.goal - r.workouts}회 남았어요. 이번 주 안에 채워 봐요' : '목표까지 ${r.goal - r.workouts}회 부족했어요. 다음 주엔 채워 봐요';
}
