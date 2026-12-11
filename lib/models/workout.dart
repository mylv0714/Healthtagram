import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum BodyPart { chest, back, legs, shoulders, arms, core, cardio }

extension BodyPartX on BodyPart {
  String get label => const {
        BodyPart.chest: '가슴',
        BodyPart.back: '등',
        BodyPart.legs: '하체',
        BodyPart.shoulders: '어깨',
        BodyPart.arms: '팔',
        BodyPart.core: '복근',
        BodyPart.cardio: '유산소',
      }[this]!;

  Color get color => const {
        BodyPart.chest: AppColors.fire,
        BodyPart.back: AppColors.sky,
        BodyPart.legs: AppColors.lime,
        BodyPart.shoulders: AppColors.violet,
        BodyPart.arms: AppColors.pink,
        BodyPart.core: Color(0xFFFFC83D),
        BodyPart.cardio: Color(0xFF3DFFB8),
      }[this]!;
}

const equipments = ['바벨', '덤벨', '머신', '케이블', '맨몸', '밴드', '케틀벨', '기타'];

class Exercise {
  final String id;
  final String name;
  final BodyPart part;
  final String equipment;
  final int restSeconds;

  /// 무게(kg)를 기록하는 종목인지 (맨몸/시간 종목은 false)
  final bool weighted;

  /// 사용자가 직접 만든 종목
  final bool custom;

  const Exercise(this.id, this.name, this.part, this.equipment, {this.restSeconds = 90, this.weighted = true, this.custom = false});

  Exercise copyWith({String? name, BodyPart? part, String? equipment, int? restSeconds, bool? weighted}) => Exercise(
        id,
        name ?? this.name,
        part ?? this.part,
        equipment ?? this.equipment,
        restSeconds: restSeconds ?? this.restSeconds,
        weighted: weighted ?? this.weighted,
        custom: custom,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'part': part.name,
        'eq': equipment,
        'rest': restSeconds,
        'w': weighted,
        'c': custom,
      };

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        j['id'] as String,
        j['name'] as String,
        BodyPart.values.byName(j['part'] as String),
        j['eq'] as String,
        restSeconds: j['rest'] as int,
        weighted: j['w'] as bool,
        custom: j['c'] as bool? ?? false,
      );
}

class SetEntry {
  double kg;
  int targetReps;
  int doneReps;
  bool done;

  /// 지난번 기록 (회색 표시용)
  final String? previous;

  SetEntry({required this.kg, required this.targetReps, this.doneReps = 0, this.done = false, this.previous});

  double get volume => done ? kg * doneReps : 0;
}

/// 마지막 세트 후 '몇 개 더 할 수 있었나' (여유 횟수, RIR)
enum Reserve { limit, some, plenty }

extension ReserveX on Reserve {
  String get label => const {Reserve.limit: '한계', Reserve.some: '1~2개', Reserve.plenty: '3개 이상'}[this]!;
}

class ExerciseEntry {
  final Exercise exercise;
  final List<SetEntry> sets;

  /// 이 종목 마지막 세트의 여유 (답하지 않았으면 null)
  Reserve? reserve;
  ExerciseEntry(this.exercise, this.sets);

  int get doneSets => sets.where((s) => s.done).length;
  bool get isComplete => sets.isNotEmpty && sets.every((s) => s.done);

  SetEntry? get bestSet {
    final done = sets.where((s) => s.done && s.doneReps > 0).toList();
    if (done.isEmpty) return null;
    done.sort((a, b) => (b.kg * (1 + b.doneReps / 30)).compareTo(a.kg * (1 + a.doneReps / 30)));
    return done.first;
  }
}

class Tempo {
  /// 내리기(이완) - 아래 멈춤 - 올리기(수축) - 위 멈춤, 초 단위
  final double down, holdBottom, up, holdTop;
  const Tempo(this.down, this.holdBottom, this.up, this.holdTop);

  double get total => down + holdBottom + up + holdTop;

  String get label => [down, holdBottom, up, holdTop].map(_fmt).join('-');
  static String _fmt(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  Tempo copyWith({double? down, double? holdBottom, double? up, double? holdTop}) =>
      Tempo(down ?? this.down, holdBottom ?? this.holdBottom, up ?? this.up, holdTop ?? this.holdTop);
}

class WorkoutSession {
  final String title;
  /// 첫 세트를 시작할 때 다시 설정된다
  DateTime startedAt;
  final List<ExerciseEntry> exercises;
  DateTime? endedAt;

  /// 루틴에서 시작했으면 그 루틴 id (최근 운동 '다시' 용)
  final String? routineId;

  WorkoutSession({required this.title, required this.exercises, DateTime? startedAt, this.routineId}) : startedAt = startedAt ?? DateTime.now();

  Duration get elapsed => (endedAt ?? DateTime.now()).difference(startedAt);
  double get volume => exercises.fold(0.0, (a, e) => a + e.sets.fold(0.0, (b, s) => b + s.volume));
  int get doneSets => exercises.fold(0, (a, e) => a + e.doneSets);
  int get totalReps => exercises.fold(0, (a, e) => a + e.sets.where((s) => s.done).fold(0, (b, s) => b + s.doneReps));
  Set<BodyPart> get parts => exercises.where((e) => e.doneSets > 0).map((e) => e.exercise.part).toSet();
}
