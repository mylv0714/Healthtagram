import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'workout.dart';

/// 루틴 카드 색 / 아이콘 선택지 (인덱스로 저장)
const routinePalettes = <LinearGradient>[
  AppGradients.lime,
  AppGradients.fire,
  AppGradients.ocean,
  AppGradients.violet,
  LinearGradient(colors: [Color(0xFFFF4F8B), Color(0xFFFFC83D)], begin: Alignment.topLeft, end: Alignment.bottomRight),
  LinearGradient(colors: [Color(0xFF3DFFB8), Color(0xFF4FC3FF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
];

const routineIcons = <IconData>[
  Icons.bolt_rounded,
  Icons.local_fire_department_rounded,
  Icons.waves_rounded,
  Icons.home_rounded,
  Icons.fitness_center_rounded,
  Icons.sports_gymnastics_rounded,
  Icons.directions_run_rounded,
  Icons.star_rounded,
];

class PlannedSet {
  double kg;
  int reps;
  PlannedSet(this.kg, this.reps);

  PlannedSet copy() => PlannedSet(kg, reps);
  List<num> toJson() => [kg, reps];
  factory PlannedSet.fromJson(List<dynamic> j) => PlannedSet((j[0] as num).toDouble(), j[1] as int);
}

class RoutineItem {
  String exerciseId;
  List<PlannedSet> sets;
  RoutineItem(this.exerciseId, this.sets);

  RoutineItem copy() => RoutineItem(exerciseId, [for (final s in sets) s.copy()]);
  Map<String, dynamic> toJson() => {'ex': exerciseId, 'sets': [for (final s in sets) s.toJson()]};
  factory RoutineItem.fromJson(Map<String, dynamic> j) =>
      RoutineItem(j['ex'] as String, [for (final s in j['sets'] as List) PlannedSet.fromJson(s as List)]);
}

class Routine {
  final String id;
  String name;
  String subtitle;
  int palette;
  int icon;

  /// 장비 없는 홈트 루틴 (헬스장 추천에서 제외)
  bool home;
  List<RoutineItem> items;

  Routine({
    required this.id,
    required this.name,
    this.subtitle = '',
    this.palette = 0,
    this.icon = 0,
    this.home = false,
    required this.items,
  });

  LinearGradient get gradient => routinePalettes[palette % routinePalettes.length];
  IconData get iconData => routineIcons[icon % routineIcons.length];
  int get setCount => items.fold(0, (a, i) => a + i.sets.length);
  int get estMinutes => (setCount * 2.6).round();

  Routine copy() => Routine(
        id: id,
        name: name,
        subtitle: subtitle,
        palette: palette,
        icon: icon,
        home: home,
        items: [for (final i in items) i.copy()],
      );

  /// 종목 조회 함수를 받아 운동 세션 생성 (삭제된 종목은 건너뜀)
  WorkoutSession toSession(Exercise? Function(String id) lookup) => WorkoutSession(
        title: name,
        exercises: [
          for (final it in items)
            if (lookup(it.exerciseId) case final ex? when it.sets.isNotEmpty)
              ExerciseEntry(ex, [
                for (final s in it.sets)
                  SetEntry(kg: s.kg, targetReps: s.reps, previous: s.kg > 0 ? '${_kg(s.kg)} × ${s.reps}' : '${s.reps}회'),
              ]),
        ],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sub': subtitle,
        'pal': palette,
        'icon': icon,
        'home': home,
        'items': [for (final i in items) i.toJson()],
      };

  factory Routine.fromJson(Map<String, dynamic> j) => Routine(
        id: j['id'] as String,
        name: j['name'] as String,
        subtitle: j['sub'] as String? ?? '',
        palette: j['pal'] as int? ?? 0,
        icon: j['icon'] as int? ?? 0,
        home: j['home'] as bool? ?? false,
        items: [for (final i in j['items'] as List) RoutineItem.fromJson(i as Map<String, dynamic>)],
      );
}

String _kg(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
