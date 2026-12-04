/// 눈바디 사진 자세
enum BodyPose { front, side, back }

extension BodyPoseX on BodyPose {
  String get label => const {BodyPose.front: '정면', BodyPose.side: '측면', BodyPose.back: '후면'}[this]!;
  String get guide => const {
        BodyPose.front: '정면으로 서서 팔을 살짝 벌려요',
        BodyPose.side: '옆으로 서서 팔은 자연스럽게',
        BodyPose.back: '뒤돌아 서서 팔을 살짝 벌려요',
      }[this]!;
}

/// 눈바디 사진 1장: 기기 파일 + (백업했다면) 서버 경로
class BodyPhoto {
  final BodyPose pose;
  final String? local;
  final String? remote;
  const BodyPhoto(this.pose, {this.local, this.remote});

  BodyPhoto copyWith({String? local, String? remote}) => BodyPhoto(pose, local: local ?? this.local, remote: remote ?? this.remote);

  Map<String, dynamic> toJson() => {'p': pose.name, 'l': ?local, 'r': ?remote};
  factory BodyPhoto.fromJson(Map<String, dynamic> j) =>
      BodyPhoto(BodyPose.values.byName(j['p'] as String), local: j['l'] as String?, remote: j['r'] as String?);
}

/// 하루 한 번 몸 기록: 체중·체지방·사진
class BodyLog {
  final String id;
  final DateTime date;
  final double? weight;
  final double? bodyFat;
  final List<BodyPhoto> photos;
  final String note;

  const BodyLog({required this.id, required this.date, this.weight, this.bodyFat, this.photos = const [], this.note = ''});

  BodyPhoto? photo(BodyPose p) => photos.where((x) => x.pose == p).firstOrNull;

  BodyLog copyWith({double? weight, double? bodyFat, List<BodyPhoto>? photos, String? note, bool clearWeight = false, bool clearFat = false}) => BodyLog(
        id: id,
        date: date,
        weight: clearWeight ? null : (weight ?? this.weight),
        bodyFat: clearFat ? null : (bodyFat ?? this.bodyFat),
        photos: photos ?? this.photos,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'd': date.toIso8601String(),
        'w': ?weight,
        'f': ?bodyFat,
        'ph': [for (final p in photos) p.toJson()],
        if (note.isNotEmpty) 'n': note,
      };

  /// 서버 백업용 (기기 파일 경로는 다른 폰에서 의미 없으므로 뺀다)
  Map<String, dynamic> toRemoteJson() => {
        ...toJson(),
        'ph': [for (final p in photos) if (p.remote != null) {'p': p.pose.name, 'r': p.remote}],
      };

  factory BodyLog.fromJson(Map<String, dynamic> j) => BodyLog(
        id: j['id'] as String,
        date: DateTime.parse(j['d'] as String),
        weight: (j['w'] as num?)?.toDouble(),
        bodyFat: (j['f'] as num?)?.toDouble(),
        photos: [for (final p in (j['ph'] as List?) ?? const []) BodyPhoto.fromJson((p as Map).cast<String, dynamic>())],
        note: j['n'] as String? ?? '',
      );
}

/// 피드에 올리는 몸 변화 카드 데이터 (비포/애프터)
class BodyShow {
  final DateTime from;
  final DateTime to;
  final double? weightFrom;
  final double? weightTo;
  final double? fatFrom;
  final double? fatTo;
  final String? beforeUrl;
  final String? afterUrl;
  final String pose;

  const BodyShow({
    required this.from,
    required this.to,
    this.weightFrom,
    this.weightTo,
    this.fatFrom,
    this.fatTo,
    this.beforeUrl,
    this.afterUrl,
    this.pose = 'front',
  });

  int get weeks => (to.difference(from).inDays / 7).round().clamp(0, 999);
  int get days => to.difference(from).inDays;
  double? get weightDelta => weightFrom != null && weightTo != null ? weightTo! - weightFrom! : null;
  double? get fatDelta => fatFrom != null && fatTo != null ? fatTo! - fatFrom! : null;
  bool get hasPhotos => beforeUrl != null && afterUrl != null;

  Map<String, dynamic> toJson() => {
        'from': from.toIso8601String(),
        'to': to.toIso8601String(),
        'wf': ?weightFrom,
        'wt': ?weightTo,
        'ff': ?fatFrom,
        'ft': ?fatTo,
        'bu': ?beforeUrl,
        'au': ?afterUrl,
        'pose': pose,
      };

  factory BodyShow.fromJson(Map<String, dynamic> j) => BodyShow(
        from: DateTime.parse(j['from'] as String).toLocal(),
        to: DateTime.parse(j['to'] as String).toLocal(),
        weightFrom: (j['wf'] as num?)?.toDouble(),
        weightTo: (j['wt'] as num?)?.toDouble(),
        fatFrom: (j['ff'] as num?)?.toDouble(),
        fatTo: (j['ft'] as num?)?.toDouble(),
        beforeUrl: j['bu'] as String?,
        afterUrl: j['au'] as String?,
        pose: j['pose'] as String? ?? 'front',
      );
}
