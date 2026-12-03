import '../models/routine.dart';
import '../models/workout.dart';

/// 기본 제공 종목 (사용자가 수정/삭제 가능, 저장 후에는 Library가 관리)
const defaultExercises = <Exercise>[
  // 가슴
  Exercise('bench', '벤치프레스', BodyPart.chest, '바벨', restSeconds: 120),
  Exercise('incline_db', '인클라인 덤벨프레스', BodyPart.chest, '덤벨'),
  Exercise('db_fly', '덤벨 플라이', BodyPart.chest, '덤벨', restSeconds: 60),
  Exercise('chest_press', '체스트 프레스 머신', BodyPart.chest, '머신'),
  Exercise('cable_cross', '케이블 크로스오버', BodyPart.chest, '케이블', restSeconds: 60),
  Exercise('pushup', '푸쉬업', BodyPart.chest, '맨몸', restSeconds: 60, weighted: false),
  Exercise('dips', '딥스', BodyPart.chest, '맨몸', weighted: false),
  // 등
  Exercise('deadlift', '데드리프트', BodyPart.back, '바벨', restSeconds: 150),
  Exercise('pullup', '풀업', BodyPart.back, '맨몸', weighted: false),
  Exercise('lat_pulldown', '랫풀다운', BodyPart.back, '케이블'),
  Exercise('barbell_row', '바벨 로우', BodyPart.back, '바벨', restSeconds: 120),
  Exercise('seated_row', '시티드 케이블 로우', BodyPart.back, '케이블'),
  Exercise('one_arm_row', '원암 덤벨 로우', BodyPart.back, '덤벨'),
  // 하체
  Exercise('squat', '바벨 스쿼트', BodyPart.legs, '바벨', restSeconds: 150),
  Exercise('leg_press', '레그 프레스', BodyPart.legs, '머신', restSeconds: 120),
  Exercise('rdl', '루마니안 데드리프트', BodyPart.legs, '바벨', restSeconds: 120),
  Exercise('lunge', '덤벨 런지', BodyPart.legs, '덤벨'),
  Exercise('leg_ext', '레그 익스텐션', BodyPart.legs, '머신', restSeconds: 60),
  Exercise('leg_curl', '레그 컬', BodyPart.legs, '머신', restSeconds: 60),
  Exercise('calf_raise', '카프 레이즈', BodyPart.legs, '머신', restSeconds: 45),
  // 어깨
  Exercise('ohp', '오버헤드 프레스', BodyPart.shoulders, '바벨', restSeconds: 120),
  Exercise('db_shoulder', '덤벨 숄더프레스', BodyPart.shoulders, '덤벨'),
  Exercise('side_raise', '사이드 레터럴 레이즈', BodyPart.shoulders, '덤벨', restSeconds: 60),
  Exercise('rear_delt', '리어 델트 플라이', BodyPart.shoulders, '머신', restSeconds: 60),
  // 팔
  Exercise('bb_curl', '바벨 컬', BodyPart.arms, '바벨', restSeconds: 60),
  Exercise('hammer_curl', '해머 컬', BodyPart.arms, '덤벨', restSeconds: 60),
  Exercise('pushdown', '트라이셉스 푸쉬다운', BodyPart.arms, '케이블', restSeconds: 60),
  Exercise('skull', '라잉 트라이셉스 익스텐션', BodyPart.arms, '바벨', restSeconds: 60),
  // 복근
  Exercise('crunch', '크런치', BodyPart.core, '맨몸', restSeconds: 45, weighted: false),
  Exercise('leg_raise', '행잉 레그레이즈', BodyPart.core, '맨몸', restSeconds: 60, weighted: false),
  Exercise('plank', '플랭크 (초)', BodyPart.core, '맨몸', restSeconds: 45, weighted: false),
];

/// 기본 루틴 (palette/icon 인덱스는 routinePalettes/routineIcons 기준)
List<Routine> defaultRoutines() => [
  Routine(id: 'r_push', name: '가슴 · 삼두 데이', subtitle: '밀기 위주 상체 루틴', palette: 1, icon: 1, items: [
      RoutineItem('bench', [PlannedSet(40, 12), PlannedSet(60, 10), PlannedSet(65, 8), PlannedSet(70, 6)]),
      RoutineItem('incline_db', [PlannedSet(22, 12), PlannedSet(24, 10), PlannedSet(24, 10)]),
      RoutineItem('cable_cross', [PlannedSet(15, 15), PlannedSet(15, 15), PlannedSet(17.5, 12)]),
      RoutineItem('pushdown', [PlannedSet(25, 15), PlannedSet(27.5, 12), PlannedSet(30, 10)]),
  ]),
  Routine(id: 'r_pull', name: '등 · 이두 데이', subtitle: '두꺼운 등을 위한 당기기', palette: 2, icon: 2, items: [
      RoutineItem('deadlift', [PlannedSet(60, 10), PlannedSet(90, 6), PlannedSet(100, 5)]),
      RoutineItem('lat_pulldown', [PlannedSet(45, 12), PlannedSet(50, 10), PlannedSet(55, 8)]),
      RoutineItem('seated_row', [PlannedSet(40, 12), PlannedSet(45, 10), PlannedSet(45, 10)]),
      RoutineItem('bb_curl', [PlannedSet(25, 12), PlannedSet(27.5, 10), PlannedSet(30, 8)]),
  ]),
  Routine(id: 'r_legs', name: '하체 · 어깨 데이', subtitle: '하체는 배신하지 않는다', palette: 0, icon: 0, items: [
      RoutineItem('squat', [PlannedSet(40, 12), PlannedSet(70, 8), PlannedSet(80, 6), PlannedSet(80, 6)]),
      RoutineItem('leg_press', [PlannedSet(120, 12), PlannedSet(140, 10), PlannedSet(160, 8)]),
      RoutineItem('ohp', [PlannedSet(30, 10), PlannedSet(35, 8), PlannedSet(35, 8)]),
      RoutineItem('side_raise', [PlannedSet(8, 15), PlannedSet(8, 15), PlannedSet(10, 12)]),
  ]),
  Routine(id: 'r_home', name: '홈트 맨몸 서킷', subtitle: '장비 없이 20분', palette: 3, icon: 3, home: true, items: [
      RoutineItem('pushup', [PlannedSet(0, 15), PlannedSet(0, 15), PlannedSet(0, 12)]),
      RoutineItem('lunge', [PlannedSet(0, 12), PlannedSet(0, 12)]),
      RoutineItem('crunch', [PlannedSet(0, 20), PlannedSet(0, 20)]),
  ]),
];
