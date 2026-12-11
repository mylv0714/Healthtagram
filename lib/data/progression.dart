import '../models/history.dart';
import '../models/routine.dart';
import '../models/workout.dart';

/// 점진적 과부하: 지난 기록으로 오늘 무게/횟수를 제안한다.
///
/// - 지난번에 모든 세트 목표 횟수를 채움 → 무게 +증가분 (맨몸 종목은 +1회)
/// - 목표의 80% 이상 → 같은 무게로 한 번 더
/// - 두 번 연속 80% 미만 → 10% 디로드
/// - 목표를 채웠을 때 마지막 세트 여유: 한계 → 같은 무게, 3개 이상 → 두 단계 (답이 없으면 한 단계)
enum ProgressKind { firstTime, up, same, deload, moreReps }

class Progress {
  final ProgressKind kind;
  final double deltaKg;
  final int deltaReps;

  /// 기본 이유 대신 보여줄 문구 (여유 답에 따른 판단)
  final String? why;
  const Progress(this.kind, {this.deltaKg = 0, this.deltaReps = 0, this.why});

  static const first = Progress(ProgressKind.firstTime);

  bool get changes => kind == ProgressKind.up || kind == ProgressKind.deload || kind == ProgressKind.moreReps;

  String get label => switch (kind) {
        ProgressKind.up => '+${_kg(deltaKg)}kg',
        ProgressKind.deload => '디로드 -10%',
        ProgressKind.moreReps => '+$deltaReps회',
        ProgressKind.same => '한 번 더',
        ProgressKind.firstTime => '첫 기록',
      };

  String get reason => why ?? switch (kind) {
        ProgressKind.up => '지난번 목표 횟수를 모두 채웠어요',
        ProgressKind.deload => '두 번 연속 목표에 못 미쳐 무게를 낮췄어요',
        ProgressKind.moreReps => '지난번 목표를 채워 1회 늘렸어요',
        ProgressKind.same => '지난번 무게로 목표 횟수에 다시 도전',
        ProgressKind.firstTime => '처음 하는 종목이에요',
      };
}

/// 장비·부위별 무게 증가분
double incrementFor(Exercise ex) {
  switch (ex.equipment) {
    case '바벨':
      return ex.part == BodyPart.legs || ex.part == BodyPart.back ? 5 : 2.5;
    case '덤벨':
      return 2;
    case '케틀벨':
      return 4;
    case '머신':
      return ex.part == BodyPart.legs ? 5 : 2.5;
    default:
      return 2.5;
  }
}

double _completion(ExerciseLog l) {
  if (l.sets.isEmpty) return 0;
  final avgTarget = l.totalTarget / l.sets.length;
  final target = l.totalTarget + l.skipped * avgTarget;
  return target <= 0 ? 1 : l.totalReps / target;
}

/// [recent] 는 이 종목의 최근 기록 (최신이 먼저)
Progress decide(Exercise ex, List<ExerciseLog> recent) {
  if (recent.isEmpty) return Progress.first;
  final last = recent.first;
  if (last.allHit && last.reserve == Reserve.limit) {
    return const Progress(ProgressKind.same, why: '목표는 채웠지만 한계였다고 해서 같은 무게로 한 번 더');
  }
  final plenty = last.allHit && last.reserve == Reserve.plenty;
  if (!ex.weighted || last.maxKg <= 0) {
    if (!last.allHit) return const Progress(ProgressKind.same);
    return plenty ? const Progress(ProgressKind.moreReps, deltaReps: 2, why: '3개 이상 여유가 있어 2회 늘렸어요') : const Progress(ProgressKind.moreReps, deltaReps: 1);
  }
  if (plenty) return Progress(ProgressKind.up, deltaKg: incrementFor(ex) * 2, why: '목표를 채우고 3개 이상 여유가 있어 두 단계 올렸어요');
  if (last.allHit) return Progress(ProgressKind.up, deltaKg: incrementFor(ex));
  if (_completion(last) >= 0.8) return const Progress(ProgressKind.same);
  if (recent.length > 1 && _completion(recent[1]) < 0.8) return const Progress(ProgressKind.deload);
  return const Progress(ProgressKind.same);
}

/// 루틴 세트 계획에 제안을 반영한다.
/// 무게는 지난번 실제 무게를 기준으로 하고, 목표 횟수는 루틴 계획을 따른다.
List<PlannedSet> applyProgress(Exercise ex, List<PlannedSet> plan, ExerciseLog? last, Progress p) {
  if (last == null || last.sets.isEmpty || p.kind == ProgressKind.firstTime) return [for (final s in plan) s.copy()];
  final inc = incrementFor(ex);
  final top = last.maxKg;
  // 모든 세트를 같은 무게로 하는 계획(5×5 등): 지난번 세트 구성과 상관없이 최고 무게 기준
  if (ex.weighted && plan.length > 1 && plan.every((s) => s.kg == plan.first.kg) && top > 0) {
    final kg = switch (p.kind) {
      ProgressKind.up => _round(top + p.deltaKg, 0.5),
      ProgressKind.deload => _roundTo(top * 0.9, inc),
      _ => top,
    };
    return [for (final s in plan) PlannedSet(kg, s.reps)];
  }
  return [
    for (var i = 0; i < plan.length; i++)
      () {
        // 지난번에 하지 않은 세트는 루틴 계획 그대로
        if (i >= last.sets.length) return plan[i].copy();
        final base = last.sets[i];
        final lastTarget = base.target;
        switch (p.kind) {
          case ProgressKind.up:
            // 워밍업 세트(최고 무게의 75% 미만)는 그대로 두고 본 세트만 올린다
            final kg = base.kg >= top * 0.75 ? base.kg + p.deltaKg : base.kg;
            return PlannedSet(_round(kg, 0.5), plan[i].reps);
          case ProgressKind.deload:
            return PlannedSet(_roundTo(base.kg * 0.9, inc), plan[i].reps);
          case ProgressKind.moreReps:
            return PlannedSet(base.kg, (lastTarget > plan[i].reps ? lastTarget : plan[i].reps) + p.deltaReps);
          case ProgressKind.same:
            return PlannedSet(base.kg, ex.weighted ? plan[i].reps : lastTarget);
          case ProgressKind.firstTime:
            return plan[i].copy();
        }
      }(),
  ];
}

double _round(double v, double step) => (v / step).round() * step;
double _roundTo(double v, double step) => step <= 0 ? v : ((v / step).floor() * step).clamp(0, double.infinity).toDouble();

String _kg(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
