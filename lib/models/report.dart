/// 주간 리포트 (월~일). 피드 공유용 json 으로도 쓴다.
class WeekReport {
  final DateTime weekStart;
  final int workouts;
  final int goal;
  final int checkins;
  final int sets;
  final double volume;
  final double prevVolume;
  final int prs;
  final List<String> prLines;
  final double? weightFrom;
  final double? weightTo;
  final String? topPart;
  final int goalStreak;
  final String coachLine;

  const WeekReport({
    required this.weekStart,
    required this.workouts,
    required this.goal,
    required this.checkins,
    required this.sets,
    required this.volume,
    required this.prevVolume,
    required this.prs,
    this.prLines = const [],
    this.weightFrom,
    this.weightTo,
    this.topPart,
    this.goalStreak = 0,
    required this.coachLine,
  });

  bool get empty => workouts == 0 && checkins == 0;
  bool get goalMet => workouts >= goal;

  /// 지난주 대비 볼륨 변화율 (지난주 기록이 없으면 null)
  double? get volumeChange => prevVolume <= 0 ? null : (volume - prevVolume) / prevVolume;
  double? get weightDelta => weightFrom != null && weightTo != null ? weightTo! - weightFrom! : null;

  DateTime get weekEnd => weekStart.add(const Duration(days: 6));

  /// "12월 2주차": 그 주 목요일이 속한 달 기준 (12월 1일이 화요일이면 11/30 주가 12월 1주차)
  String get title {
    final thu = weekStart.add(const Duration(days: 3));
    return '${thu.month}월 ${(thu.day - 1) ~/ 7 + 1}주차';
  }
  String get range => '${weekStart.month}.${weekStart.day} – ${weekEnd.month}.${weekEnd.day}';

  Map<String, dynamic> toJson() => {
        'ws': weekStart.toIso8601String(),
        'w': workouts,
        'g': goal,
        'c': checkins,
        's': sets,
        'v': volume,
        'pv': prevVolume,
        'pr': prs,
        'prl': prLines,
        'wf': ?weightFrom,
        'wt': ?weightTo,
        'tp': ?topPart,
        'gs': goalStreak,
        'line': coachLine,
      };

  factory WeekReport.fromJson(Map<String, dynamic> j) => WeekReport(
        weekStart: DateTime.parse(j['ws'] as String),
        workouts: j['w'] as int? ?? 0,
        goal: j['g'] as int? ?? 3,
        checkins: j['c'] as int? ?? 0,
        sets: j['s'] as int? ?? 0,
        volume: (j['v'] as num?)?.toDouble() ?? 0,
        prevVolume: (j['pv'] as num?)?.toDouble() ?? 0,
        prs: j['pr'] as int? ?? 0,
        prLines: ((j['prl'] as List?) ?? const []).cast<String>(),
        weightFrom: (j['wf'] as num?)?.toDouble(),
        weightTo: (j['wt'] as num?)?.toDouble(),
        topPart: j['tp'] as String?,
        goalStreak: j['gs'] as int? ?? 0,
        coachLine: j['line'] as String? ?? '',
      );
}
