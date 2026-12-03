import 'package:flutter/material.dart';

import 'checkin.dart';
import 'routine.dart';
import 'workout.dart';

/// 프로필 아바타 색 (인덱스로 저장)
const avatarPalettes = <List<Color>>[
  [Color(0xFFC6FF3D), Color(0xFF3DFFB8)],
  [Color(0xFFFF8A3D), Color(0xFFFF3D6E)],
  [Color(0xFF9B7BFF), Color(0xFF4FC3FF)],
  [Color(0xFF4FC3FF), Color(0xFF3DFFB8)],
  [Color(0xFFFF4F8B), Color(0xFFFFC83D)],
  [Color(0xFFFFC83D), Color(0xFFFF6B2C)],
];

class UserLite {
  final String? id;
  final String name;
  final String handle;
  final List<Color> colors;
  final String? crew;
  final bool workedOutToday;

  const UserLite(this.name, this.handle, this.colors, {this.id, this.crew, this.workedOutToday = false});

  factory UserLite.fromProfile(String id, String nickname, int palette, {bool today = false}) =>
      UserLite(nickname, nickname, avatarPalettes[palette % avatarPalettes.length], id: id, workedOutToday: today);

  String get initial => name.isEmpty ? '?' : name.characters.first;

  @override
  bool operator ==(Object other) => other is UserLite && (id != null ? other.id == id : other.name == name);

  @override
  int get hashCode => id?.hashCode ?? name.hashCode;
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

  factory WorkoutSummary.fromSession(WorkoutSession s, {int prs = 0}) {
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
      prs: prs,
      parts: s.parts.toList(),
      date: s.startedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'min': minutes,
        'vol': volume,
        'sets': sets,
        'lines': [for (final (a, b) in lines) [a, b]],
        'prs': prs,
        'parts': [for (final p in parts) p.name],
        'date': date.toIso8601String(),
      };

  factory WorkoutSummary.fromJson(Map<String, dynamic> j) => WorkoutSummary(
        title: j['title'] as String? ?? '운동',
        minutes: j['min'] as int? ?? 0,
        volume: (j['vol'] as num?)?.toDouble() ?? 0,
        sets: j['sets'] as int? ?? 0,
        lines: [for (final l in (j['lines'] as List?) ?? const []) ((l as List)[0] as String, l[1] as String)],
        prs: j['prs'] as int? ?? 0,
        parts: [for (final p in (j['parts'] as List?) ?? const []) ?BodyPart.values.asNameMap()[p]],
        date: DateTime.tryParse(j['date'] as String? ?? '') ?? DateTime.now(),
      );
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
  final DateTime createdAt;
  final String caption;
  final WorkoutSummary? workout;
  final BodyCheck? body;
  final CheckIn? checkIn;
  final Map<String, int> reactions;
  final Set<String> mine;
  final List<String> crewIds;
  final int comments;

  Post({
    required this.id,
    required this.user,
    required this.type,
    required this.createdAt,
    required this.caption,
    this.workout,
    this.body,
    this.checkIn,
    Map<String, int>? reactions,
    Set<String>? mine,
    this.crewIds = const [],
    this.comments = 0,
  })  : reactions = reactions ?? {'fire': 0, 'muscle': 0, 'clap': 0},
        mine = mine ?? {};

  String get timeAgo {
    final d = DateTime.now().difference(createdAt);
    if (d.inMinutes < 1) return '방금';
    if (d.inHours < 1) return '${d.inMinutes}분';
    if (d.inDays < 1) return '${d.inHours}시간';
    if (d.inDays < 7) return '${d.inDays}일';
    return '${createdAt.month}/${createdAt.day}';
  }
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
  final String id;
  final String name;
  final CrewType type;
  final String desc;
  final String emblem;
  final int palette;
  final int weeklyTarget;
  final String owner;
  final int members;
  final bool joined;

  const Crew({
    required this.id,
    required this.name,
    required this.type,
    required this.desc,
    required this.emblem,
    required this.palette,
    required this.weeklyTarget,
    required this.owner,
    required this.members,
    required this.joined,
  });

  Gradient get gradient => routinePalettes[palette % routinePalettes.length];

  /// 이번 주 크루 출석 목표 (따로 정하지 않으면 멤버 × 3회)
  int get target => weeklyTarget > 0 ? weeklyTarget : members * 3;

  factory Crew.fromRow(Map<String, dynamic> r) => Crew(
        id: r['id'] as String,
        name: r['name'] as String,
        type: CrewType.values.asNameMap()[r['type']] ?? CrewType.goal,
        desc: r['description'] as String? ?? '',
        emblem: r['emblem'] as String? ?? '💪',
        palette: r['palette'] as int? ?? 0,
        weeklyTarget: r['weekly_target'] as int? ?? 0,
        owner: r['owner'] as String,
        members: r['members'] as int? ?? 0,
        joined: r['joined'] as bool? ?? false,
      );

  @override
  bool operator ==(Object other) => other is Crew && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// 크루 이번 주 출석 랭킹 한 줄
class CrewRank {
  final UserLite user;
  final int days;
  final DateTime? todayAt;
  final CheckInMethod? todayMethod;
  const CrewRank(this.user, this.days, this.todayAt, this.todayMethod);

  factory CrewRank.fromRow(Map<String, dynamic> r) {
    final at = r['today_at'] == null ? null : DateTime.parse(r['today_at'] as String).toLocal();
    return CrewRank(
      UserLite.fromProfile(r['user_id'] as String, r['nickname'] as String, r['palette'] as int? ?? 0, today: at != null),
      r['days'] as int? ?? 0,
      at,
      CheckInMethod.values.asNameMap()[r['today_method']],
    );
  }
}
