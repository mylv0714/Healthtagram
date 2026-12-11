import 'community.dart';

/// 크루 대항전 한 크루의 주간 성적
class CrewStanding {
  final String crewId;
  final String name;
  final String emblem;
  final int palette;
  final int members;
  final int days;
  final double avgDays;
  const CrewStanding({
    required this.crewId,
    required this.name,
    required this.emblem,
    required this.palette,
    required this.members,
    required this.days,
    required this.avgDays,
  });

  factory CrewStanding.fromRow(Map<String, dynamic> r) => CrewStanding(
        crewId: r['crew_id'] as String,
        name: r['name'] as String? ?? '',
        emblem: r['emblem'] as String? ?? '💪',
        palette: r['palette'] as int? ?? 0,
        members: r['members'] as int? ?? 0,
        days: r['days'] as int? ?? 0,
        avgDays: (r['avg_days'] as num?)?.toDouble() ?? 0,
      );
}

extension LeagueX on Community {
  /// [week] 0 = 이번 주, 1 = 지난주
  Future<List<CrewStanding>> league({int week = 0}) async {
    final rows = await db.rpc('crew_league', params: {'week_offset': week}) as List;
    return [for (final r in rows) CrewStanding.fromRow((r as Map).cast<String, dynamic>())];
  }
}
