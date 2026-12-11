import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/routine.dart';
import '../models/workout.dart';
import 'exercises.dart';
import 'programs.dart';
import 'history.dart';

/// 내 종목 / 내 루틴 저장소. 수정 즉시 기기에 저장된다.
class Library extends ChangeNotifier {
  Library._();
  static final I = Library._();

  static const _kEx = 'lib.exercises.v1';
  static const _kRt = 'lib.routines.v1';
  static const _kProgram = 'lib.program.v1';

  List<Exercise> exercises = [...defaultExercises];
  List<Routine> routines = defaultRoutines();
  ActiveProgram? program;
  SharedPreferences? _prefs;

  /// 서버 백업 연결 (CloudSync 가 등록)
  VoidCallback? onChanged;

  Future<void> load(SharedPreferences prefs) async {
    _prefs = prefs;
    try {
      final ex = prefs.getString(_kEx);
      if (ex != null) exercises = [for (final j in jsonDecode(ex) as List) Exercise.fromJson(j as Map<String, dynamic>)];
      final rt = prefs.getString(_kRt);
      if (rt != null) routines = [for (final j in jsonDecode(rt) as List) Routine.fromJson(j as Map<String, dynamic>)];
      final pg = prefs.getString(_kProgram);
      if (pg != null) program = ActiveProgram.fromJson(jsonDecode(pg) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('library load failed, using defaults: $e');
    }
    notifyListeners();
  }

  // ───────────────────────── 종목
  Exercise? byId(String id) => exercises.where((e) => e.id == id).firstOrNull;

  /// 삭제된 종목을 참조할 때를 위한 안전한 조회
  Exercise exercise(String id) => byId(id) ?? Exercise(id, '삭제된 종목', BodyPart.core, '기타');

  /// 이름 중복 검사 (자기 자신 제외)
  bool nameTaken(String name, {String? exceptId}) =>
      exercises.any((e) => e.id != exceptId && e.name.replaceAll(' ', '') == name.replaceAll(' ', ''));

  Exercise createExercise({required String name, required BodyPart part, required String equipment, required int restSeconds, required bool weighted}) {
    final ex = Exercise('c${DateTime.now().microsecondsSinceEpoch}', name, part, equipment,
        restSeconds: restSeconds, weighted: weighted, custom: true);
    exercises = [...exercises, ex];
    _saveEx();
    return ex;
  }

  void updateExercise(Exercise ex) {
    exercises = [for (final e in exercises) e.id == ex.id ? ex : e];
    _saveEx();
  }

  /// 이 종목을 쓰는 루틴 이름들
  List<String> usedIn(String id) => [for (final r in routines) if (r.items.any((i) => i.exerciseId == id)) r.name];

  void deleteExercise(String id) {
    exercises = exercises.where((e) => e.id != id).toList();
    for (final r in routines) {
      r.items.removeWhere((i) => i.exerciseId == id);
    }
    _saveEx();
    _saveRt();
  }

  // ───────────────────────── 루틴
  Routine? routine(String id) => routines.where((r) => r.id == id).firstOrNull;

  void saveRoutine(Routine r) {
    final i = routines.indexWhere((x) => x.id == r.id);
    routines = i < 0 ? [...routines, r] : [for (final x in routines) x.id == r.id ? r : x];
    _saveRt();
  }

  void deleteRoutine(String id) {
    routines = routines.where((r) => r.id != id).toList();
    _saveRt();
  }

  /// 오늘 이 루틴의 종목별 계획 (지난 기록 기반 무게 제안 반영)
  List<PlanLine> planFor(Routine r) => [
        for (final it in r.items)
          if (byId(it.exerciseId) case final ex? when it.sets.isNotEmpty) History.I.planLine(ex, it.sets),
      ];

  /// 운동 세션 생성: 제안된 무게 + 세트 표 '이전' 칸은 지난 기록
  WorkoutSession sessionFor(Routine r) => WorkoutSession(
        title: r.name,
        routineId: r.id,
        exercises: [
          for (final line in planFor(r))
            ExerciseEntry(line.ex, [
              for (var i = 0; i < line.sets.length; i++)
                SetEntry(kg: line.sets[i].kg, targetReps: line.sets[i].reps, previous: History.I.previousText(line.ex.id, i)),
            ]),
        ],
      );

  Set<BodyPart> partsOf(Routine r) => {for (final i in r.items) if (byId(i.exerciseId) case final e?) e.part};

  void _saveEx() {
    _prefs?.setString(_kEx, jsonEncode([for (final e in exercises) e.toJson()]));
    notifyListeners();
    onChanged?.call();
  }

  /// 서버 백업 값으로 덮어쓴다 (변경 알림 없이)
  void applyRemote({List<dynamic>? exercisesJson, List<dynamic>? routinesJson}) {
    try {
      if (exercisesJson != null) {
        exercises = [for (final j in exercisesJson) Exercise.fromJson((j as Map).cast<String, dynamic>())];
        _prefs?.setString(_kEx, jsonEncode([for (final e in exercises) e.toJson()]));
      }
      if (routinesJson != null) {
        routines = [for (final j in routinesJson) Routine.fromJson((j as Map).cast<String, dynamic>())];
        _prefs?.setString(_kRt, jsonEncode([for (final r in routines) r.toJson()]));
      }
    } catch (e) {
      debugPrint('library apply remote failed: $e');
    }
    notifyListeners();
  }

  /// 오늘의 추천 루틴: 진행 중인 프로그램이 있으면 그 순서대로,
  /// 없으면 헬스장 루틴 중 가장 오래 안 한 것 (기록의 0번이 가장 최근)
  String? recommendedId() {
    final recs = History.I.records;
    if (program case final ap?) {
      final next = nextRoutineId(ap, recs);
      if (next != null && routines.any((r) => r.id == next)) return next;
    }
    String? best;
    var bestAge = -1;
    for (final r in routines) {
      if (r.home || r.items.isEmpty) continue;
      final idx = recs.indexWhere((w) => w.routineId == r.id || w.title == r.name);
      final age = idx < 0 ? 999 : idx;
      if (age > bestAge) {
        best = r.id;
        bestAge = age;
      }
    }
    return best ?? routines.firstOrNull?.id;
  }

  // ───────────────────────── 프로그램
  /// 프로그램 시작: 루틴을 추가(같은 이름 루틴은 프로그램 것으로 교체)하고 주간 목표를 맞춘다.
  /// 지워 둔 기본 종목이 필요하면 다시 넣는다.
  void startProgram(Program p) {
    final rs = p.routines();
    final need = {for (final r in rs) for (final i in r.items) i.exerciseId};
    final missing = [for (final e in defaultExercises) if (need.contains(e.id) && byId(e.id) == null) e];
    if (missing.isNotEmpty) {
      exercises = [...exercises, ...missing];
      _prefs?.setString(_kEx, jsonEncode([for (final e in exercises) e.toJson()]));
    }
    final ids = {for (final r in rs) r.id};
    routines = [...rs, ...routines.where((r) => !ids.contains(r.id))];
    program = ActiveProgram(p.id, History.day(DateTime.now()));
    _prefs?.setString(_kProgram, jsonEncode(program!.toJson()));
    History.I.goal = p.perWeek;
    _saveRt();
  }

  /// 프로그램 끝내기 (루틴은 남겨 둔다)
  void stopProgram() {
    program = null;
    _prefs?.remove(_kProgram);
    notifyListeners();
    onChanged?.call();
  }

  /// 서버 백업의 프로그램 상태 반영 (변경 알림 없이 저장만)
  void applyRemoteProgram(Map<String, dynamic>? j) {
    program = j == null ? null : ActiveProgram.fromJson(j);
    if (program == null) {
      _prefs?.remove(_kProgram);
    } else {
      _prefs?.setString(_kProgram, jsonEncode(program!.toJson()));
    }
    notifyListeners();
  }

  void _saveRt() {
    _prefs?.setString(_kRt, jsonEncode([for (final r in routines) r.toJson()]));
    notifyListeners();
    onChanged?.call();
  }
}
