import 'package:flutter/material.dart';

import 'checkin.dart';
import 'workout.dart';

class UserLite {
  final String name;
  final String handle;
  final List<Color> colors;
  final String? crew;
  final bool workedOutToday;

  const UserLite(this.name, this.handle, this.colors, {this.crew, this.workedOutToday = false});

  String get initial => name.characters.first;
}

enum PostType { workout, body, checkin, free }

class WorkoutSummary {
  final String title;
  final int minutes;
  final double volume;
  final int sets;
  final List<(String, String)> lines; // (운동명, 베스트 세트)
  final int prs;
  final List<BodyPart> parts;
  final DateTime date;

  const WorkoutSummary({
    required this.title,
    required this.minutes,
    required this.volume,
    required this.sets,
    required this.lines,
    required this.prs,
    required this.parts,
    required this.date,
  });

  factory WorkoutSummary.fromSession(WorkoutSession s) {
    final lines = <(String, String)>[];
    for (final e in s.exercises) {
      final b = e.bestSet;
      if (b == null) continue;
      final kg = b.kg == b.kg.roundToDouble() ? b.kg.toInt().toString() : b.kg.toStringAsFixed(1);
      lines.add((e.exercise.name, b.kg > 0 ? '${kg}kg × ${b.doneReps}' : '${b.doneReps}회'));
    }
    return WorkoutSummary(
      title: s.title,
      minutes: s.elapsed.inMinutes.clamp(1, 999),
      volume: s.volume,
      sets: s.doneSets,
      lines: lines,
      prs: 0, // PR 판정은 기록 저장(M2) 이후 이전 기록과 비교해 계산
      parts: s.parts.toList(),
      date: s.startedAt,
    );
  }
}

class BodyCheck {
  final double weight;
  final double weightDelta;
  final double bodyFat;
  final double bodyFatDelta;
  final String goal;
  final int weeks;
  const BodyCheck(this.weight, this.weightDelta, this.bodyFat, this.bodyFatDelta, this.goal, this.weeks);
}

class Post {
  final String id;
  final UserLite user;
  final PostType type;
  final String timeAgo;
  final String caption;
  final WorkoutSummary? workout;
  final BodyCheck? body;
  final CheckIn? checkIn;
  final Map<String, int> reactions;
  final Set<String> mine;
  final int comments;

  Post({
    required this.id,
    required this.user,
    required this.type,
    required this.timeAgo,
    required this.caption,
    this.workout,
    this.body,
    this.checkIn,
    Map<String, int>? reactions,
    Set<String>? mine,
    this.comments = 0,
  })  : reactions = reactions ?? {'fire': 0, 'muscle': 0, 'clap': 0},
        mine = mine ?? {};
}

enum CrewType { gym, area, goal }

extension CrewTypeX on CrewType {
  String get label => const {CrewType.gym: '헬스장', CrewType.area: '지역', CrewType.goal: '목표'}[this]!;
  IconData get icon => const {
        CrewType.gym: Icons.fitness_center_rounded,
        CrewType.area: Icons.place_rounded,
        CrewType.goal: Icons.flag_rounded,
      }[this]!;
}

class Crew {
  final String name;
  final CrewType type;
  final int members;
  final String desc;
  final Gradient gradient;
  final String emblem;
  final int myRank;
  final int weeklyGoalPct;

  const Crew(this.name, this.type, this.members, this.desc, this.gradient, this.emblem, {this.myRank = 0, this.weeklyGoalPct = 0});
}

class Meetup {
  final String title;
  final String day;
  final String date;
  final String time;
  final String place;
  final String distance;
  final List<BodyPart> parts;
  final List<UserLite> joined;
  final int capacity;
  final String crew;

  const Meetup(this.title, this.day, this.date, this.time, this.place, this.distance, this.parts, this.joined, this.capacity, this.crew);
}
