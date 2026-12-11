import 'workout.dart';

/// 한 세트 기록: 무게, 수행 횟수, 목표 횟수
class SetLog {
  final double kg;
  final int reps;
  final int target;
  const SetLog(this.kg, this.reps, this.target);

  double get volume => kg * reps;

  /// 추정 1RM (Epley). 맨몸이면 0
  double get e1rm => kg <= 0 || reps <= 0 ? 0 : (reps == 1 ? kg : kg * (1 + reps / 30));
  bool get hitTarget => reps >= target;

  List<num> toJson() => [kg, reps, target];
  factory SetLog.fromJson(List<dynamic> j) => SetLog((j[0] as num).toDouble(), j[1] as int, j.length > 2 ? j[2] as int : j[1] as int);
}

class ExerciseLog {
  final String exerciseId;
  final String name;
  final BodyPart part;
  final bool weighted;
  final List<SetLog> sets;

  /// 계획했지만 하지 못한 세트 수 (진행 판단용)
  final int skipped;

  /// 마지막 세트 여유 (진행 판단용, 답하지 않았으면 null)
  final Reserve? reserve;

  const ExerciseLog({
    required this.exerciseId,
    required this.name,
    required this.part,
    required this.weighted,
    required this.sets,
    this.skipped = 0,
    this.reserve,
  });

  ExerciseLog withReserve(Reserve? r) =>
      ExerciseLog(exerciseId: exerciseId, name: name, part: part, weighted: weighted, sets: sets, skipped: skipped, reserve: r);

  double get volume => sets.fold(0.0, (a, s) => a + s.volume);
  double get maxKg => sets.fold(0.0, (a, s) => s.kg > a ? s.kg : a);
  double get bestE1rm => sets.fold(0.0, (a, s) => s.e1rm > a ? s.e1rm : a);
  int get maxReps => sets.fold(0, (a, s) => s.reps > a ? s.reps : a);
  int get totalReps => sets.fold(0, (a, s) => a + s.reps);
  int get totalTarget => sets.fold(0, (a, s) => a + s.target);

  /// 모든 세트에서 목표 횟수를 채웠고 빠진 세트가 없음
  bool get allHit => skipped == 0 && sets.isNotEmpty && sets.every((s) => s.hitTarget);

  /// 가장 무거운 세트 (같으면 횟수 많은 쪽)
  SetLog? get topSet {
    if (sets.isEmpty) return null;
    return sets.reduce((a, b) => b.kg > a.kg || (b.kg == a.kg && b.reps > a.reps) ? b : a);
  }

  Map<String, dynamic> toJson() => {
        'ex': exerciseId,
        'name': name,
        'part': part.name,
        'w': weighted,
        'sets': [for (final s in sets) s.toJson()],
        if (skipped > 0) 'skip': skipped,
        if (reserve != null) 'rir': reserve!.name,
      };

  factory ExerciseLog.fromJson(Map<String, dynamic> j) => ExerciseLog(
        exerciseId: j['ex'] as String,
        name: j['name'] as String,
        part: BodyPart.values.asNameMap()[j['part']] ?? BodyPart.core,
        weighted: j['w'] as bool? ?? true,
        sets: [for (final s in j['sets'] as List) SetLog.fromJson(s as List)],
        skipped: j['skip'] as int? ?? 0,
        reserve: Reserve.values.asNameMap()[j['rir']],
      );
}

enum PrKind { weight, e1rm, reps }

/// 개인 최고 기록 갱신
class PrHit {
  final String exerciseId;
  final String name;
  final PrKind kind;
  final double value;
  final double previous;
  const PrHit(this.exerciseId, this.name, this.kind, this.value, this.previous);

  String get label => switch (kind) {
        PrKind.weight => '최고 무게',
        PrKind.e1rm => '추정 1RM',
        PrKind.reps => '최다 반복',
      };

  String get valueText => kind == PrKind.reps ? '${value.round()}회' : '${_kg(value)}kg';
  String get previousText => kind == PrKind.reps ? '${previous.round()}회' : '${_kg(previous)}kg';

  Map<String, dynamic> toJson() => {'ex': exerciseId, 'name': name, 'k': kind.name, 'v': value, 'p': previous};
  factory PrHit.fromJson(Map<String, dynamic> j) => PrHit(
        j['ex'] as String,
        j['name'] as String,
        PrKind.values.byName(j['k'] as String),
        (j['v'] as num).toDouble(),
        (j['p'] as num).toDouble(),
      );
}

class WorkoutRecord {
  final String id;
  final String title;
  final String? routineId;
  final DateTime start;
  final DateTime end;
  final List<ExerciseLog> exercises;
  final List<PrHit> prs;

  const WorkoutRecord({
    required this.id,
    required this.title,
    this.routineId,
    required this.start,
    required this.end,
    required this.exercises,
    this.prs = const [],
  });

  int get minutes => end.difference(start).inMinutes.clamp(1, 999);
  double get volume => exercises.fold(0.0, (a, e) => a + e.volume);
  int get sets => exercises.fold(0, (a, e) => a + e.sets.length);
  int get reps => exercises.fold(0, (a, e) => a + e.totalReps);
  List<BodyPart> get parts => {for (final e in exercises) e.part}.toList();

  /// 부위별 세트 수
  Map<BodyPart, int> get setsByPart {
    final m = <BodyPart, int>{};
    for (final e in exercises) {
      m[e.part] = (m[e.part] ?? 0) + e.sets.length;
    }
    return m;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (routineId != null) 'rt': routineId,
        's': start.toIso8601String(),
        'e': end.toIso8601String(),
        'ex': [for (final e in exercises) e.toJson()],
        if (prs.isNotEmpty) 'pr': [for (final p in prs) p.toJson()],
      };

  factory WorkoutRecord.fromJson(Map<String, dynamic> j) => WorkoutRecord(
        id: j['id'] as String,
        title: j['title'] as String,
        routineId: j['rt'] as String?,
        start: DateTime.parse(j['s'] as String),
        end: DateTime.parse(j['e'] as String),
        exercises: [for (final e in j['ex'] as List) ExerciseLog.fromJson(e as Map<String, dynamic>)],
        prs: [for (final p in (j['pr'] as List?) ?? const []) PrHit.fromJson(p as Map<String, dynamic>)],
      );
}

String _kg(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
