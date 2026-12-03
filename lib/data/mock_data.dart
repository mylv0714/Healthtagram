import 'package:flutter/material.dart';

import '../models/checkin.dart';
import '../models/social.dart';
import '../models/workout.dart';
import '../theme/app_theme.dart';

/// 백엔드(Supabase) 연동 전까지 사용하는 샘플 데이터.

const me = UserLite('나', 'me.lifts', [AppColors.lime, Color(0xFF3DFFB8)], crew: '강남 새벽반', workedOutToday: true);

const uJihoon = UserLite('지훈', 'jihoon.squat', [Color(0xFFFF8A3D), Color(0xFFFF3D6E)], crew: '강남 새벽반', workedOutToday: true);
const uSeoyeon = UserLite('서연', 'seoyeon_fit', [Color(0xFF9B7BFF), Color(0xFF4FC3FF)], crew: '바프 D-100', workedOutToday: true);
const uMinjae = UserLite('민재', 'minjae.dead', [Color(0xFF4FC3FF), Color(0xFF3DFFB8)], crew: '3대 500 클럽', workedOutToday: true);
const uHaeun = UserLite('하은', 'haeun.pilates', [Color(0xFFFF4F8B), Color(0xFFFFC83D)], workedOutToday: false);
const uDohyun = UserLite('도현', 'dohyun_bulk', [Color(0xFFFFC83D), Color(0xFFFF6B2C)], crew: '강남 새벽반', workedOutToday: true);
const uYuna = UserLite('유나', 'yuna.run', [Color(0xFF3DFFB8), Color(0xFF9B7BFF)], workedOutToday: false);

const friends = [uJihoon, uSeoyeon, uMinjae, uDohyun, uHaeun, uYuna];

final _today = DateTime.now();

List<Post> seedPosts() => [
      Post(
        id: 'p1',
        user: uJihoon,
        type: PostType.workout,
        timeAgo: '32분',
        caption: '새벽 6시 하체. 스쿼트 120 드디어 찍었다 🔥 다음 목표는 130',
        workout: WorkoutSummary(
          title: '하체 파괴의 날',
          minutes: 78,
          volume: 14820,
          sets: 19,
          lines: const [('바벨 스쿼트', '120kg × 3'), ('레그 프레스', '220kg × 10'), ('루마니안 데드리프트', '100kg × 8'), ('레그 컬', '45kg × 12')],
          prs: 2,
          parts: const [BodyPart.legs],
          date: _today,
        ),
        reactions: {'fire': 48, 'muscle': 21, 'clap': 9},
        comments: 12,
      ),
      Post(
        id: 'c1',
        user: uDohyun,
        type: PostType.checkin,
        timeAgo: '1시간',
        caption: '오늘도 새벽 출근 도장 🌅 강남 새벽반 다들 나와요',
        checkIn: CheckIn(
          id: 'c1',
          time: DateTime(_today.year, _today.month, _today.day, 6, 5),
          method: CheckInMethod.gps,
          gym: '핏라운지 강남점',
          distanceM: 24,
          streak: 41,
          shared: true,
        ),
        reactions: {'fire': 19, 'muscle': 8, 'clap': 11},
        comments: 3,
      ),
      Post(
        id: 'p2',
        user: uSeoyeon,
        type: PostType.body,
        timeAgo: '2시간',
        caption: '바프 D-42 중간 점검. 체지방 드디어 18% 밑으로! 식단 같이 하는 크루 덕분 💜',
        body: const BodyCheck(52.3, -2.1, 17.8, -3.4, '바디프로필', 10),
        reactions: {'fire': 132, 'muscle': 40, 'clap': 57},
        comments: 34,
      ),
      Post(
        id: 'p3',
        user: uMinjae,
        type: PostType.workout,
        timeAgo: '5시간',
        caption: '데드 200 성공. 3대 520 달성 ✅ 클럽 사람들 고마워요',
        workout: WorkoutSummary(
          title: '등 · 데드 데이',
          minutes: 64,
          volume: 11240,
          sets: 15,
          lines: const [('데드리프트', '200kg × 1'), ('바벨 로우', '100kg × 6'), ('풀업', '+20kg × 8')],
          prs: 1,
          parts: const [BodyPart.back, BodyPart.arms],
          date: _today,
        ),
        reactions: {'fire': 87, 'muscle': 66, 'clap': 18},
        comments: 21,
      ),
      Post(
        id: 'p4',
        user: uDohyun,
        type: PostType.workout,
        timeAgo: '어제',
        caption: '벌크업 3주차. 가슴은 아직 갈 길이 멀다',
        workout: WorkoutSummary(
          title: '가슴 · 삼두 데이',
          minutes: 71,
          volume: 9630,
          sets: 17,
          lines: const [('벤치프레스', '90kg × 5'), ('인클라인 덤벨프레스', '32kg × 8'), ('딥스', '+10kg × 10')],
          prs: 0,
          parts: const [BodyPart.chest, BodyPart.arms],
          date: _today.subtract(const Duration(days: 1)),
        ),
        reactions: {'fire': 23, 'muscle': 14, 'clap': 4},
        comments: 5,
      ),
    ];

const myCrews = [
  Crew('강남 새벽반', CrewType.gym, 38, '매일 아침 6시, 핏라운지 강남점', AppGradients.fire, '🌅', myRank: 4, weeklyGoalPct: 80),
  Crew('3대 500 클럽', CrewType.goal, 1240, '3대 500을 향해, 같이 무게 올려요', AppGradients.ocean, '🏋️', myRank: 212, weeklyGoalPct: 60),
  Crew('바프 D-100', CrewType.goal, 562, '100일 뒤 바디프로필 촬영 목표', AppGradients.violet, '📸', myRank: 31, weeklyGoalPct: 45),
];

const recommendedCrews = [
  Crew('역삼동 퇴근후 헬스', CrewType.area, 86, '평일 저녁 7시 이후 운동하는 직장인', AppGradients.lime, '🌙'),
  Crew('여성 웨이트 입문', CrewType.goal, 2034, '헬린이 환영, 자세 피드백 같이 해요', AppGradients.fire, '🌱'),
  Crew('주말 하체 모임', CrewType.area, 54, '토요일 오전, 하체만 팹니다', AppGradients.violet, '🦵'),
];

const meetups = [
  Meetup('등 운동 같이 하실 분', '목', '12/03', '19:30', '핏라운지 강남점', '0.4km', [BodyPart.back, BodyPart.arms], [uJihoon, uDohyun], 4, '강남 새벽반'),
  Meetup('토요일 하체 + 브런치', '토', '12/05', '10:00', '스포애니 역삼점', '1.2km', [BodyPart.legs], [uSeoyeon, uYuna, uHaeun], 5, '주말 하체 모임'),
  Meetup('벤치 PR 도전 보조 구해요', '일', '12/06', '15:00', '짐박스 선릉점', '2.0km', [BodyPart.chest], [uMinjae], 3, '3대 500 클럽'),
];

/// 지난 6개월 운동 기록 (잔디 / 캘린더용): 날짜 -> 강도(0~4)
final Map<DateTime, int> activityHistory = () {
  final map = <DateTime, int>{};
  final today = DateTime(_today.year, _today.month, _today.day);
  for (var i = 0; i < 182; i++) {
    final d = today.subtract(Duration(days: i));
    final seed = (d.day * 7 + d.month * 13 + i) % 10;
    if (d.weekday == DateTime.sunday && seed < 7) continue;
    if (seed < 4) continue;
    map[d] = 1 + (seed % 4);
  }
  return map;
}();

/// 최근 8주 주간 볼륨 (kg)
const weeklyVolumes = <double>[31200, 28400, 35100, 33800, 38900, 36200, 41500, 24300];

class RecentWorkout {
  final String date;
  final String title;
  final int minutes;
  final double volume;
  final List<BodyPart> parts;
  final bool pr;
  const RecentWorkout(this.date, this.title, this.minutes, this.volume, this.parts, {this.pr = false});
}

const recentWorkouts = [
  RecentWorkout('12월 1일 (화)', '등 · 이두 데이', 68, 10240, [BodyPart.back, BodyPart.arms], pr: true),
  RecentWorkout('11월 30일 (월)', '가슴 · 삼두 데이', 72, 9870, [BodyPart.chest, BodyPart.arms]),
  RecentWorkout('11월 28일 (토)', '하체 · 어깨 데이', 81, 14100, [BodyPart.legs, BodyPart.shoulders], pr: true),
  RecentWorkout('11월 27일 (금)', '등 · 이두 데이', 65, 9950, [BodyPart.back, BodyPart.arms]),
];
