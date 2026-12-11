import 'package:flutter/material.dart';

import 'body.dart';
import 'checkin.dart';
import 'report.dart';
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

enum PostType { workout, body, checkin, free, report }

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

class Post {
  final String id;
  final UserLite user;
  final PostType type;
  final DateTime createdAt;
  final String caption;
  final WorkoutSummary? workout;
  final BodyShow? body;
  final WeekReport? report;
  final CheckIn? checkIn;
  final Map<String, int> reactions;
  final Set<String> mine;
  final List<String> crewIds;
  int comments;

  Post({
    required this.id,
    required this.user,
    required this.type,
    required this.createdAt,
    required this.caption,
    this.workout,
    this.body,
    this.report,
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

/// 게시물 댓글
class Comment {
  final String id;
  final String postId;
  final UserLite user;
  final String body;
  final DateTime createdAt;
  const Comment({required this.id, required this.postId, required this.user, required this.body, required this.createdAt});

  factory Comment.fromRow(Map<String, dynamic> r) {
    final p = (r['profiles'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Comment(
      id: r['id'] as String,
      postId: r['post_id'] as String,
      user: UserLite.fromProfile(r['user_id'] as String, p['nickname'] as String? ?? '?', p['palette'] as int? ?? 0),
      body: r['body'] as String,
      createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    );
  }
}

/// 번개 모임 (crewId 가 없으면 모두에게 공개)
class Meetup {
  final String id;
  final String? crewId;
  final String? crewName;
  final String? crewEmblem;
  final UserLite host;
  final String title;
  final String place;
  final DateTime startsAt;
  final int capacity;
  final String note;
  final int joinedCount;
  final bool joined;

  /// 번개 시간에 출석 인증한 참여자 수
  final int attendedCount;

  const Meetup({
    required this.id,
    this.crewId,
    this.crewName,
    this.crewEmblem,
    required this.host,
    required this.title,
    required this.place,
    required this.startsAt,
    required this.capacity,
    this.note = '',
    required this.joinedCount,
    required this.joined,
    this.attendedCount = 0,
  });

  factory Meetup.fromRow(Map<String, dynamic> r) => Meetup(
        id: r['id'] as String,
        crewId: r['crew_id'] as String?,
        crewName: r['crew_name'] as String?,
        crewEmblem: r['crew_emblem'] as String?,
        host: UserLite.fromProfile(r['host'] as String, r['host_nickname'] as String? ?? '?', r['host_palette'] as int? ?? 0),
        title: r['title'] as String,
        place: r['place'] as String,
        startsAt: DateTime.parse(r['starts_at'] as String).toLocal(),
        capacity: r['capacity'] as int? ?? 6,
        note: r['note'] as String? ?? '',
        joinedCount: r['joined_count'] as int? ?? 0,
        joined: r['joined'] as bool? ?? false,
        attendedCount: r['attended_count'] as int? ?? 0,
      );

  bool get full => joinedCount >= capacity;
  bool get started => DateTime.now().isAfter(startsAt);
  int get left => (capacity - joinedCount).clamp(0, capacity);

  /// "오늘 19:30" / "내일 07:00" / "12/8 (화) 19:30"
  String get whenLabel {
    final now = DateTime.now();
    final d = DateTime(startsAt.year, startsAt.month, startsAt.day);
    final diff = d.difference(DateTime(now.year, now.month, now.day)).inDays;
    final hm = '${startsAt.hour.toString().padLeft(2, '0')}:${startsAt.minute.toString().padLeft(2, '0')}';
    const wd = ['월', '화', '수', '목', '금', '토', '일'];
    final day = switch (diff) { 0 => '오늘', 1 => '내일', 2 => '모레', _ => '${startsAt.month}/${startsAt.day} (${wd[startsAt.weekday - 1]})' };
    return '$day $hm';
  }
}

enum NoticeKind { comment, reaction, follow, meetupJoin, meetupNew, nudge }

/// 알림함 한 줄
class Notice {
  final String id;
  final NoticeKind kind;
  final UserLite? actor;
  final String? postId;
  final String? meetupId;
  final String body;
  final bool read;
  final DateTime createdAt;
  const Notice({
    required this.id,
    required this.kind,
    this.actor,
    this.postId,
    this.meetupId,
    this.body = '',
    required this.read,
    required this.createdAt,
  });

  static const _kinds = {
    'comment': NoticeKind.comment,
    'reaction': NoticeKind.reaction,
    'follow': NoticeKind.follow,
    'meetup_join': NoticeKind.meetupJoin,
    'meetup_new': NoticeKind.meetupNew,
    'nudge': NoticeKind.nudge,
  };

  factory Notice.fromRow(Map<String, dynamic> r) {
    final p = (r['profiles'] as Map?)?.cast<String, dynamic>();
    return Notice(
      id: r['id'] as String,
      kind: _kinds[r['kind']] ?? NoticeKind.comment,
      actor: r['actor'] == null || p == null ? null : UserLite.fromProfile(r['actor'] as String, p['nickname'] as String? ?? '?', p['palette'] as int? ?? 0),
      postId: r['post_id'] as String?,
      meetupId: r['meetup_id'] as String?,
      body: r['body'] as String? ?? '',
      read: r['read'] as bool? ?? false,
      createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    );
  }

  Notice copyWith({bool? read}) =>
      Notice(id: id, kind: kind, actor: actor, postId: postId, meetupId: meetupId, body: body, read: read ?? this.read, createdAt: createdAt);

  static const reactionEmoji = {'fire': '🔥', 'muscle': '💪', 'clap': '👏'};

  /// 알림 문장 (이름 뒤에 붙는 부분)
  String get text => switch (kind) {
        NoticeKind.comment => '님이 댓글을 남겼어요: $body',
        NoticeKind.reaction => '님이 내 게시물에 ${reactionEmoji[body] ?? '🔥'} 반응을 남겼어요',
        NoticeKind.follow => '님이 나를 팔로우해요',
        NoticeKind.meetupJoin => '님이 번개에 참여했어요 · $body',
        NoticeKind.meetupNew => '님이 크루 번개를 열었어요 · $body',
        NoticeKind.nudge => '님이 콕 찔렀어요 · $body',
      };
}
