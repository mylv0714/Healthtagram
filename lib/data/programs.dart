import '../models/history.dart';
import '../models/routine.dart';

/// 몇 주짜리 프로그램: 루틴 묶음 + 돌아가는 순서 + 주당 횟수.
/// 무게는 기존 자동 진행(목표를 채우면 올림)을 그대로 쓴다.
class Program {
  final String id;
  final String name;
  final String desc;
  final String level;
  final int weeks;
  final int perWeek;
  final List<Routine> Function() routines;
  const Program({required this.id, required this.name, required this.desc, required this.level, required this.weeks, required this.perWeek, required this.routines});
}

List<PlannedSet> _sets(int n, double kg, int reps) => [for (var i = 0; i < n; i++) PlannedSet(kg, reps)];

final programs = <Program>[
  Program(
    id: 'p55',
    name: '초보 5×5 전신',
    desc: 'A·B 두 루틴을 번갈아, 큰 운동 위주로 매번 조금씩 무게를 올려요. 처음 바벨을 잡는 사람에게',
    level: '입문',
    weeks: 12,
    perWeek: 3,
    routines: () => [
      Routine(id: 'p55_a', name: '5×5 A', subtitle: '스쿼트 · 벤치 · 로우', palette: 0, icon: 4, items: [
        RoutineItem('squat', _sets(5, 40, 5)),
        RoutineItem('bench', _sets(5, 30, 5)),
        RoutineItem('barbell_row', _sets(5, 30, 5)),
      ]),
      Routine(id: 'p55_b', name: '5×5 B', subtitle: '스쿼트 · 프레스 · 데드', palette: 2, icon: 4, items: [
        RoutineItem('squat', _sets(5, 40, 5)),
        RoutineItem('ohp', _sets(5, 20, 5)),
        RoutineItem('deadlift', _sets(1, 50, 5)),
      ]),
    ],
  ),
  Program(
    id: 'pul',
    name: '상하체 분할 4일',
    desc: '상체·하체를 이틀씩. 근력과 근비대를 같이 챙기는 중급 입문 프로그램',
    level: '초중급',
    weeks: 8,
    perWeek: 4,
    routines: () => [
      Routine(id: 'pul_u1', name: '상체 A', subtitle: '벤치 · 로우 중심', palette: 1, icon: 1, items: [
        RoutineItem('bench', _sets(4, 50, 6)),
        RoutineItem('barbell_row', _sets(4, 40, 8)),
        RoutineItem('db_shoulder', _sets(3, 14, 10)),
        RoutineItem('lat_pulldown', _sets(3, 40, 10)),
        RoutineItem('pushdown', _sets(3, 20, 12)),
      ]),
      Routine(id: 'pul_l1', name: '하체 A', subtitle: '스쿼트 중심', palette: 0, icon: 0, items: [
        RoutineItem('squat', _sets(4, 60, 6)),
        RoutineItem('rdl', _sets(3, 50, 8)),
        RoutineItem('leg_press', _sets(3, 100, 12)),
        RoutineItem('calf_raise', _sets(3, 40, 15)),
      ]),
      Routine(id: 'pul_u2', name: '상체 B', subtitle: '프레스 · 풀업 중심', palette: 3, icon: 5, items: [
        RoutineItem('ohp', _sets(4, 30, 6)),
        RoutineItem('pullup', _sets(4, 0, 8)),
        RoutineItem('incline_db', _sets(3, 18, 10)),
        RoutineItem('seated_row', _sets(3, 40, 10)),
        RoutineItem('bb_curl', _sets(3, 20, 12)),
      ]),
      Routine(id: 'pul_l2', name: '하체 B', subtitle: '데드리프트 중심', palette: 5, icon: 6, items: [
        RoutineItem('deadlift', _sets(3, 70, 5)),
        RoutineItem('lunge', _sets(3, 12, 10)),
        RoutineItem('leg_curl', _sets(3, 30, 12)),
        RoutineItem('leg_raise', _sets(3, 0, 12)),
      ]),
    ],
  ),
  Program(
    id: 'ppl',
    name: '밀기·당기기·하체',
    desc: '부위별 3분할을 순서대로. 주 3회면 한 바퀴, 주 6회면 두 바퀴',
    level: '중급',
    weeks: 8,
    perWeek: 3,
    routines: () => [
      Routine(id: 'ppl_push', name: '밀기', subtitle: '가슴 · 어깨 · 삼두', palette: 1, icon: 1, items: [
        RoutineItem('bench', _sets(4, 50, 8)),
        RoutineItem('ohp', _sets(3, 30, 8)),
        RoutineItem('incline_db', _sets(3, 18, 10)),
        RoutineItem('side_raise', _sets(3, 6, 15)),
        RoutineItem('pushdown', _sets(3, 20, 12)),
      ]),
      Routine(id: 'ppl_pull', name: '당기기', subtitle: '등 · 후면 · 이두', palette: 2, icon: 2, items: [
        RoutineItem('deadlift', _sets(3, 70, 5)),
        RoutineItem('lat_pulldown', _sets(3, 40, 10)),
        RoutineItem('one_arm_row', _sets(3, 18, 10)),
        RoutineItem('rear_delt', _sets(3, 20, 15)),
        RoutineItem('hammer_curl', _sets(3, 10, 12)),
      ]),
      Routine(id: 'ppl_legs', name: '하체', subtitle: '스쿼트 · 후면사슬', palette: 0, icon: 0, items: [
        RoutineItem('squat', _sets(4, 60, 8)),
        RoutineItem('rdl', _sets(3, 50, 10)),
        RoutineItem('leg_press', _sets(3, 100, 12)),
        RoutineItem('leg_curl', _sets(3, 30, 12)),
        RoutineItem('calf_raise', _sets(3, 40, 15)),
      ]),
    ],
  ),
];

Program? programById(String id) => programs.where((p) => p.id == id).firstOrNull;

/// 진행 중인 프로그램
class ActiveProgram {
  final String programId;
  final DateTime start;
  const ActiveProgram(this.programId, this.start);

  Program? get program => programById(programId);

  Map<String, dynamic> toJson() => {'id': programId, 'start': start.toIso8601String()};
  factory ActiveProgram.fromJson(Map<String, dynamic> j) => ActiveProgram(j['id'] as String, DateTime.parse(j['start'] as String));
}

/// 시작 이후 이 프로그램 루틴으로 한 기록 (최신이 먼저)
List<WorkoutRecord> _programRecords(ActiveProgram ap, List<WorkoutRecord> records) {
  final ids = {for (final r in ap.program?.routines() ?? const <Routine>[]) r.id};
  return [for (final w in records) if (ids.contains(w.routineId) && !w.start.isBefore(ap.start)) w];
}

/// 다음에 할 루틴: 마지막으로 한 프로그램 루틴의 다음 순서 (처음이면 첫 루틴)
String? nextRoutineId(ActiveProgram ap, List<WorkoutRecord> records) {
  final order = [for (final r in ap.program?.routines() ?? const <Routine>[]) r.id];
  if (order.isEmpty) return null;
  final last = _programRecords(ap, records).firstOrNull;
  if (last == null) return order.first;
  return order[(order.indexOf(last.routineId!) + 1) % order.length];
}

/// 몇 주차(1부터), 몇 회 했는지, 기간이 끝났는지
({int week, int sessions, bool finished}) progressOf(ActiveProgram ap, List<WorkoutRecord> records, DateTime now) {
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(ap.start.year, ap.start.month, ap.start.day)).inDays;
  final weeks = ap.program?.weeks ?? 0;
  return (week: (days ~/ 7 + 1).clamp(1, weeks), sessions: _programRecords(ap, records).length, finished: days >= weeks * 7);
}
