import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/history.dart';
import '../models/routine.dart';
import '../models/workout.dart';
import 'progression.dart';

/// 오늘 루틴의 한 종목 계획 (제안 반영 후)
class PlanLine {
  final Exercise ex;
  final List<PlannedSet> sets;
  final List<PlannedSet> template;
  final Progress progress;
  final ExerciseLog? last;
  const PlanLine(this.ex, this.sets, this.template, this.progress, this.last);

  double get topKg => sets.fold(0.0, (a, s) => s.kg > a ? s.kg : a);
  double get lastTopKg => last?.maxKg ?? 0;
}

/// 운동 기록 저장소 (앱 문서 폴더의 history.json). 최신 기록이 앞.
class History extends ChangeNotifier {
  History._();
  static final I = History._();

  static const _kGoal = 'history.weeklyGoal';
  static const _kAuto = 'history.autoProgress';
  static const _kDeleted = 'history.pendingDeletes';

  List<WorkoutRecord> records = [];
  int weeklyGoal = 4;
  bool autoProgress = true;
  File? _file;
  SharedPreferences? _prefs;

  /// 서버 백업 연결 (CloudSync 가 등록)
  void Function(WorkoutRecord r)? onSaved;
  void Function(String id)? onDeleted;
  VoidCallback? onPrefsChanged;

  /// 지웠지만 아직 서버에서 지우지 못한 기록 id (다시 내려받지 않도록)
  Set<String> pendingDeletes = {};

  Future<void> load(SharedPreferences prefs, {File? file}) async {
    _prefs = prefs;
    weeklyGoal = prefs.getInt(_kGoal) ?? 4;
    autoProgress = prefs.getBool(_kAuto) ?? true;
    pendingDeletes = {...?prefs.getStringList(_kDeleted)};
    try {
      _file = file ?? await _defaultFile();
      if (await _file!.exists()) {
        final list = jsonDecode(await _file!.readAsString()) as List;
        records = [for (final j in list) WorkoutRecord.fromJson(j as Map<String, dynamic>)]..sort((a, b) => b.start.compareTo(a.start));
      }
    } catch (e) {
      debugPrint('history load failed: $e');
    }
    notifyListeners();
  }

  static Future<File> _defaultFile() async {
    // path_provider 는 플러그인이라 지연 import 대신 여기서만 사용
    final dir = await _docsDir();
    return File('${dir.path}/history.json');
  }

  static Future<Directory> Function() _docsDir = () async => Directory.systemTemp;

  /// main 에서 path_provider 로 주입 (테스트에서는 임시 폴더)
  static void setDocsDir(Future<Directory> Function() f) => _docsDir = f;

  set goal(int v) {
    weeklyGoal = v.clamp(1, 7);
    _prefs?.setInt(_kGoal, weeklyGoal);
    notifyListeners();
    onPrefsChanged?.call();
  }

  set auto(bool v) {
    autoProgress = v;
    _prefs?.setBool(_kAuto, v);
    notifyListeners();
    onPrefsChanged?.call();
  }

  Future<void> _writing = Future.value();

  /// 파일 쓰기를 순서대로 (겹쳐 쓰지 않게)
  Future<void> _persist() {
    final data = jsonEncode([for (final r in records) r.toJson()]);
    return _writing = _writing.then((_) async {
      try {
        await _file?.writeAsString(data, flush: true);
      } catch (e) {
        debugPrint('history save failed: $e');
      }
    });
  }

  // ───────────────────────── 저장
  WorkoutRecord? byId(String id) => records.where((r) => r.id == id).firstOrNull;

  /// 끝난 운동 세션을 기록한다. 같은 세션을 두 번 저장하지 않는다. 완료한 세트가 없으면 null.
  WorkoutRecord? save(WorkoutSession s) {
    final id = 'w${s.startedAt.microsecondsSinceEpoch}';
    final existing = byId(id);
    if (existing != null) return existing;
    final logs = <ExerciseLog>[
      for (final e in s.exercises)
        if (e.sets.any((x) => x.done && x.doneReps > 0))
          ExerciseLog(
            exerciseId: e.exercise.id,
            name: e.exercise.name,
            part: e.exercise.part,
            weighted: e.exercise.weighted,
            sets: [for (final x in e.sets.where((x) => x.done && x.doneReps > 0)) SetLog(e.exercise.weighted ? x.kg : 0, x.doneReps, x.targetReps)],
            skipped: e.sets.where((x) => !x.done || x.doneReps == 0).length,
            reserve: e.reserve,
          ),
    ];
    if (logs.isEmpty) return null;
    final rec = WorkoutRecord(
      id: id,
      title: s.title,
      routineId: s.routineId,
      start: s.startedAt,
      end: s.endedAt ?? DateTime.now(),
      exercises: logs,
      prs: _detectPrs(logs),
    );
    records = [rec, ...records];
    _persist();
    notifyListeners();
    onSaved?.call(rec);
    return rec;
  }

  void delete(String id) {
    records = records.where((r) => r.id != id).toList();
    pendingDeletes = {...pendingDeletes, id};
    _prefs?.setStringList(_kDeleted, pendingDeletes.toList());
    _persist();
    notifyListeners();
    onDeleted?.call(id);
  }

  /// 서버에서도 지워졌으면 대기 목록에서 뺀다
  void deleteSynced(String id) {
    pendingDeletes = {...pendingDeletes}..remove(id);
    _prefs?.setStringList(_kDeleted, pendingDeletes.toList());
  }

  /// 서버(다른 기기)에서 받은 기록을 합친다. 새로 추가된 개수를 반환.
  int mergeRemote(Iterable<WorkoutRecord> remote) {
    final have = {for (final r in records) r.id};
    final add = [for (final r in remote) if (!have.contains(r.id) && !pendingDeletes.contains(r.id)) r];
    if (add.isEmpty) return 0;
    records = [...records, ...add]..sort((a, b) => b.start.compareTo(a.start));
    _persist();
    notifyListeners();
    return add.length;
  }

  /// 목표·무게 제안 설정을 서버 백업 값으로 덮어쓴다 (변경 알림 없이)
  void applyPrefs({int? goal, bool? auto}) {
    if (goal != null) {
      weeklyGoal = goal.clamp(1, 7);
      _prefs?.setInt(_kGoal, weeklyGoal);
    }
    if (auto != null) {
      autoProgress = auto;
      _prefs?.setBool(_kAuto, auto);
    }
    notifyListeners();
  }

  /// 이전 기록과 비교한 PR. 처음 하는 종목은 PR로 치지 않는다.
  List<PrHit> _detectPrs(List<ExerciseLog> logs) {
    final hits = <PrHit>[];
    for (final l in logs) {
      final prev = logsFor(l.exerciseId);
      if (prev.isEmpty) continue;
      if (l.weighted && l.maxKg > 0) {
        final bestKg = prev.fold(0.0, (a, p) => p.maxKg > a ? p.maxKg : a);
        final bestE1 = prev.fold(0.0, (a, p) => p.bestE1rm > a ? p.bestE1rm : a);
        if (l.maxKg > bestKg) {
          hits.add(PrHit(l.exerciseId, l.name, PrKind.weight, l.maxKg, bestKg));
        } else if (l.bestE1rm > bestE1 + 0.01) {
          hits.add(PrHit(l.exerciseId, l.name, PrKind.e1rm, (l.bestE1rm * 2).round() / 2, (bestE1 * 2).round() / 2));
        }
      } else {
        final bestReps = prev.fold(0, (a, p) => p.maxReps > a ? p.maxReps : a);
        if (l.maxReps > bestReps) hits.add(PrHit(l.exerciseId, l.name, PrKind.reps, l.maxReps.toDouble(), bestReps.toDouble()));
      }
    }
    return hits;
  }

  /// 운동이 끝난 뒤(요약 화면) 여유 답을 기록에 반영
  void setReserve(String recordId, String exerciseId, Reserve? r) {
    final rec = byId(recordId);
    if (rec == null) return;
    final updated = WorkoutRecord(
      id: rec.id,
      title: rec.title,
      routineId: rec.routineId,
      start: rec.start,
      end: rec.end,
      exercises: [for (final e in rec.exercises) e.exerciseId == exerciseId ? e.withReserve(r) : e],
      prs: rec.prs,
    );
    records = [for (final x in records) x.id == recordId ? updated : x];
    _persist();
    onSaved?.call(updated);
    notifyListeners();
  }

  // ───────────────────────── 종목별
  /// 이 종목의 기록 (최신이 먼저)
  List<ExerciseLog> logsFor(String exerciseId, {int limit = 1 << 30}) {
    final out = <ExerciseLog>[];
    for (final r in records) {
      for (final e in r.exercises) {
        if (e.exerciseId == exerciseId) {
          out.add(e);
          if (out.length >= limit) return out;
        }
      }
    }
    return out;
  }

  ExerciseLog? lastLog(String exerciseId) => logsFor(exerciseId, limit: 1).firstOrNull;

  /// 세트 표 '이전' 칸 문구
  String? previousText(String exerciseId, int setIndex) {
    final l = lastLog(exerciseId);
    if (l == null || l.sets.isEmpty) return null;
    final s = l.sets[setIndex < l.sets.length ? setIndex : l.sets.length - 1];
    return s.kg > 0 ? '${_kg(s.kg)} × ${s.reps}' : '${s.reps}회';
  }

  /// 최고 추정 1RM (3대 운동 카드용)
  double bestE1rm(String exerciseId) => logsFor(exerciseId).fold(0.0, (a, l) => l.bestE1rm > a ? l.bestE1rm : a);
  double bestKg(String exerciseId) => logsFor(exerciseId).fold(0.0, (a, l) => l.maxKg > a ? l.maxKg : a);

  // ───────────────────────── 오늘 계획 (무게 제안)
  PlanLine planLine(Exercise ex, List<PlannedSet> template) {
    final recent = logsFor(ex.id, limit: 2);
    final p = autoProgress ? decide(ex, recent) : Progress.first;
    final sets = autoProgress ? applyProgress(ex, template, recent.firstOrNull, p) : [for (final s in template) s.copy()];
    return PlanLine(ex, sets, template, p, recent.firstOrNull);
  }

  // ───────────────────────── 집계
  static DateTime day(DateTime t) => DateTime(t.year, t.month, t.day);
  static DateTime weekStart(DateTime t) => day(t).subtract(Duration(days: t.weekday - 1));

  Set<DateTime> get days => {for (final r in records) day(r.start)};

  /// 날짜별 볼륨 (달력/잔디 진하기용)
  Map<DateTime, double> get volumeByDay {
    final m = <DateTime, double>{};
    for (final r in records) {
      final d = day(r.start);
      m[d] = (m[d] ?? 0) + r.volume;
    }
    return m;
  }

  List<WorkoutRecord> inRange(DateTime from, DateTime to) =>
      records.where((r) => !r.start.isBefore(from) && r.start.isBefore(to)).toList();

  /// 이번 주(월~일) 운동한 날 수
  int daysInWeek(DateTime anyDay) {
    final s = weekStart(anyDay);
    return {for (final r in inRange(s, s.add(const Duration(days: 7)))) day(r.start)}.length;
  }

  /// 최근 [weeks]주 주간 볼륨 (오래된 주가 먼저)
  List<(DateTime, double)> weeklyVolume(int weeks, DateTime now) {
    final cur = weekStart(now);
    return [
      for (var i = weeks - 1; i >= 0; i--)
        () {
          final s = cur.subtract(Duration(days: 7 * i));
          final v = inRange(s, s.add(const Duration(days: 7))).fold(0.0, (a, r) => a + r.volume);
          return (s, v);
        }(),
    ];
  }

  /// 최근 [days]일 부위별 세트 수
  Map<BodyPart, int> setsByPart(int days, DateTime now) {
    final m = <BodyPart, int>{};
    for (final r in inRange(day(now).subtract(Duration(days: days - 1)), day(now).add(const Duration(days: 1)))) {
      r.setsByPart.forEach((p, n) => m[p] = (m[p] ?? 0) + n);
    }
    return m;
  }

  /// 날짜별 운동 강도 1~4 (그날 볼륨의 상대 크기). [extra] 는 기록 없이 출석만 한 날 → 1
  Map<DateTime, int> levels({Iterable<DateTime> extra = const []}) {
    final vols = volumeByDay;
    final sorted = vols.values.toList()..sort();
    int lv(double v) {
      if (sorted.length < 4) return 3;
      final rank = sorted.indexWhere((x) => x >= v) / sorted.length;
      return 1 + (rank * 4).floor().clamp(0, 3);
    }

    return {
      for (final d in extra) day(d): 1,
      for (final e in vols.entries) e.key: lv(e.value),
    };
  }

  /// 주간 목표를 연속으로 채운 주 수 (이번 주는 채웠을 때만 포함)
  int goalWeekStreak(DateTime now) {
    var n = 0;
    var s = weekStart(now);
    if (daysInWeek(s) >= weeklyGoal) n++;
    s = s.subtract(const Duration(days: 7));
    while (daysInWeek(s) >= weeklyGoal) {
      n++;
      s = s.subtract(const Duration(days: 7));
    }
    return n;
  }
}

String _kg(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
