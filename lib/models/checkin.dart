import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 출석 인증 방법
enum CheckInMethod { gps, photo, workout }

extension CheckInMethodX on CheckInMethod {
  String get label => const {
        CheckInMethod.gps: '위치 인증',
        CheckInMethod.photo: '사진 인증',
        CheckInMethod.workout: '운동 기록 인증',
      }[this]!;

  IconData get icon => const {
        CheckInMethod.gps: Icons.place_rounded,
        CheckInMethod.photo: Icons.photo_camera_rounded,
        CheckInMethod.workout: Icons.bolt_rounded,
      }[this]!;

  Color get color => const {
        CheckInMethod.gps: AppColors.sky,
        CheckInMethod.photo: AppColors.pink,
        CheckInMethod.workout: AppColors.lime,
      }[this]!;
}

/// 등록한 내 헬스장
class Gym {
  final String name;
  final double lat;
  final double lng;
  const Gym(this.name, this.lat, this.lng);

  Map<String, dynamic> toJson() => {'name': name, 'lat': lat, 'lng': lng};
  factory Gym.fromJson(Map<String, dynamic> j) => Gym(j['name'] as String, (j['lat'] as num).toDouble(), (j['lng'] as num).toDouble());
}

class CheckIn {
  final String id;
  final DateTime time;
  final CheckInMethod method;
  final String gym;

  /// 사진 인증 시 앱 저장소에 복사한 사진 경로
  final String? photoPath;

  /// 위치 인증 시 헬스장까지 거리(m)
  final int? distanceM;

  /// 인증 당시 연속 출석 일수
  final int streak;

  /// 피드 공유 여부와 함께 올린 크루
  final bool shared;
  final List<String> crews;
  final String caption;

  const CheckIn({
    required this.id,
    required this.time,
    required this.method,
    required this.gym,
    this.photoPath,
    this.distanceM,
    this.streak = 1,
    this.shared = false,
    this.crews = const [],
    this.caption = '',
  });

  String get timeText => '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  CheckIn copyWith({bool? shared, List<String>? crews, String? caption}) => CheckIn(
        id: id,
        time: time,
        method: method,
        gym: gym,
        photoPath: photoPath,
        distanceM: distanceM,
        streak: streak,
        shared: shared ?? this.shared,
        crews: crews ?? this.crews,
        caption: caption ?? this.caption,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        't': time.toIso8601String(),
        'm': method.name,
        'gym': gym,
        'photo': photoPath,
        'dist': distanceM,
        'streak': streak,
        'shared': shared,
        'crews': crews,
        'cap': caption,
      };

  factory CheckIn.fromJson(Map<String, dynamic> j) => CheckIn(
        id: j['id'] as String,
        time: DateTime.parse(j['t'] as String),
        method: CheckInMethod.values.byName(j['m'] as String),
        gym: j['gym'] as String,
        photoPath: j['photo'] as String?,
        distanceM: j['dist'] as int?,
        streak: j['streak'] as int? ?? 1,
        shared: j['shared'] as bool? ?? false,
        crews: (j['crews'] as List?)?.cast<String>() ?? const [],
        caption: j['cap'] as String? ?? '',
      );
}
