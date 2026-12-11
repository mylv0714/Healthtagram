import 'package:flutter/material.dart';

import '../../coach/korean_count.dart';
import '../../coach/voice_coach.dart';
import '../../coach/voice_pack.dart';
import '../../data/app_store.dart';
import '../../data/library.dart';
import '../../data/history.dart';
import '../../data/progression.dart';
import '../../models/history.dart';
import '../../models/routine.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../checkin/checkin_sheet.dart';
import '../library/exercise_library_screen.dart';
import '../library/routine_edit_screen.dart';
import '../record/record_screen.dart';
import '../../data/programs.dart';
import '../record/report_screen.dart';
import 'programs_screen.dart';
import '../widgets/common.dart';
import 'workout_screen.dart';
import 'workout_sheets.dart';

/// 메인 탭: 운동.
/// 진행 중인 운동 / 오늘의 루틴 / 보이스 코치 / 빠른 시작 / 내 루틴·종목 / 최근 운동
class WorkoutHomeScreen extends StatefulWidget {
  const WorkoutHomeScreen({super.key});

  @override
  State<WorkoutHomeScreen> createState() => _WorkoutHomeScreenState();
}

class _WorkoutHomeScreenState extends State<WorkoutHomeScreen> {
  /// 진행 중인 프로그램이 있으면 그 순서대로, 없으면 헬스장 루틴 중 가장 오래 안 한 것을 추천 (기록의 0번이 가장 최근)
  static String? _recommended(List<Routine> rs) {
    final recs = History.I.records;
    if (Library.I.program case final ap?) {
      final next = nextRoutineId(ap, recs);
      if (next != null && rs.any((r) => r.id == next)) return next;
    }
    String? best;
    var bestAge = -1;
    for (final r in rs) {
      if (r.home || r.items.isEmpty) continue;
      final idx = recs.indexWhere((w) => w.routineId == r.id || w.title == r.name);
      final age = idx < 0 ? 999 : idx;
      if (age > bestAge) {
        best = r.id;
        bestAge = age;
      }
    }
    return best ?? rs.firstOrNull?.id;
  }

  String? _selId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Library.I, History.I]),
      builder: (context, _) {
        final rs = Library.I.routines;
        final rec = _recommended(rs);
        final sel = rs.where((r) => r.id == _selId).firstOrNull ?? rs.where((r) => r.id == rec).firstOrNull;
        return ValueListenableBuilder<CoachController?>(
          valueListenable: AppStore.active,
          builder: (context, active, _) => CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _Header(active: active != null)),
              if (active == null)
                SliverToBoxAdapter(
                  child: _RoutinePicker(
                    routines: rs,
                    selected: sel?.id,
                    recommended: rec,
                    onSelect: (id) => setState(() => _selId = id),
                    onCreate: () async {
                      final id = await Navigator.push<String>(context, RoutineEditScreen.route());
                      if (id != null) setState(() => _selId = id);
                    },
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.list(children: [
                  if (active == null) const _ReportBanner(),
                  if (active != null)
                    _ActiveCard(active)
                  else if (sel != null) ...[
                    const SizedBox(height: 12),
                    _RoutineHero(sel, recommended: sel.id == rec),
                  ],
                  const SizedBox(height: 14),
                  const _VoiceCoachCard(),
                  const SizedBox(height: 14),
                  const _QuickRow(),
                  const SizedBox(height: 12),
                  const ProgramCard(),
                  const SizedBox(height: 12),
                  const _LibraryRow(),
                ]),
              ),
              if (History.I.records.isNotEmpty)
                SliverToBoxAdapter(child: SectionHeader('최근 운동', action: '기록 보기', onAction: () => AppStore.tab.value = 1)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.list(children: [
                  for (final w in History.I.records.take(3)) _RecentRow(w),
                  const SizedBox(height: 130),
                ]),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────── 지난주 리포트 도착 배너 (보면 사라짐)
class _ReportBanner extends StatefulWidget {
  const _ReportBanner();
  @override
  State<_ReportBanner> createState() => _ReportBannerState();
}

class _ReportBannerState extends State<_ReportBanner> {
  late Future<bool> _show = ReportNotice.unseen();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _show,
      builder: (context, snap) {
        if (snap.data != true) return const SizedBox.shrink();
        final r = reportFor(ReportNotice.lastWeek);
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Card2(
            onTap: () async {
              await Navigator.push(context, ReportScreen.route(ReportNotice.lastWeek));
              setState(() => _show = ReportNotice.unseen());
            },
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(gradient: AppGradients.ocean, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.insights_rounded, color: Colors.black),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r.title} 리포트가 나왔어요', style: AppText.h3),
                  const SizedBox(height: 2),
                  Text(r.coachLine, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.sub),
            ]),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────── 헤더 (+ 출석 인증 버튼)
class _Header extends StatelessWidget {
  final bool active;
  const _Header({required this.active});

  @override
  Widget build(BuildContext context) {
    final d = DateTime.now();
    const wd = ['월', '화', '수', '목', '금', '토', '일'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 18),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d.month}월 ${d.day}일 ${wd[d.weekday - 1]}요일', style: AppText.label.copyWith(letterSpacing: 0.2)),
            const SizedBox(height: 6),
            Text(active ? '운동 중이에요' : '오늘도 해볼까요?', style: AppText.h1.copyWith(fontSize: 30)),
          ]),
        ),
        const CheckInChip(),
      ]),
    );
  }
}

// ─────────────────────────────────────────── 루틴 선택 칩
class _RoutinePicker extends StatelessWidget {
  final List<Routine> routines;
  final String? selected;
  final String? recommended;
  final ValueChanged<String> onSelect;
  final VoidCallback onCreate;
  const _RoutinePicker({required this.routines, required this.selected, required this.recommended, required this.onSelect, required this.onCreate});

  @override
  Widget build(BuildContext context) {
    // 추천 루틴을 맨 앞에, 마지막은 "새 루틴"
    final order = [...routines.where((r) => r.id == recommended), ...routines.where((r) => r.id != recommended)];
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        physics: const BouncingScrollPhysics(),
        itemCount: order.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, k) {
          if (k == order.length) {
            return Pressable(
              onTap: onCreate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(100), border: Border.all(color: AppColors.lime.withValues(alpha: 0.5))),
                child: const Row(children: [
                  Icon(Icons.add_rounded, size: 16, color: AppColors.lime),
                  SizedBox(width: 4),
                  Text('새 루틴', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.lime)),
                ]),
              ),
            );
          }
          final r = order[k];
          final on = r.id == selected;
          return Pressable(
            onTap: () => onSelect(r.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? AppColors.text : AppColors.surface,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: on ? AppColors.text : AppColors.line),
              ),
              child: Row(children: [
                if (r.id == recommended) ...[
                  Icon(Icons.auto_awesome_rounded, size: 14, color: on ? Colors.black : AppColors.lime),
                  const SizedBox(width: 5),
                ],
                Text(r.name, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: on ? Colors.black : AppColors.sub)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────── 오늘의 루틴 (메인 CTA)
class _RoutineHero extends StatelessWidget {
  final Routine r;
  final bool recommended;
  const _RoutineHero(this.r, {required this.recommended});

  @override
  Widget build(BuildContext context) {
    final accent = r.gradient.colors.first;
    final lib = Library.I;
    final plan = lib.planFor(r);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(a), child: child),
      ),
      child: Container(
        key: ValueKey(r.id),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: accent.withValues(alpha: 0.22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(right: -70, top: -90, child: GlowBlob(accent, size: 280, opacity: 0.32)),
          Positioned(
            right: 18,
            top: 18,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(gradient: r.gradient, borderRadius: BorderRadius.circular(18)),
              child: Icon(r.iconData, color: Colors.black.withValues(alpha: 0.8), size: 30),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(recommended ? '오늘의 추천 루틴' : '선택한 루틴', style: AppText.label.copyWith(color: accent)),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 70),
                child: Text(r.name, style: AppText.h1.copyWith(fontSize: 28)),
              ),
              if (r.subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(r.subtitle, style: AppText.body.copyWith(color: AppColors.sub)),
              ],
              const SizedBox(height: 18),
              if (r.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('아직 종목이 없어요. 편집에서 종목을 추가하세요', style: AppText.caption),
                ),
              for (final line in plan) _ExerciseLine(line),
              if (plan.any((l) => l.progress.kind != ProgressKind.firstTime)) _ProgressNote(plan),
              const SizedBox(height: 16),
              Row(children: [
                _Stat('${r.items.length}', '종목'),
                _divider(),
                _Stat('${r.setCount}', '세트'),
                _divider(),
                _Stat('${r.estMinutes}', '분'),
                const Spacer(),
                Pressable(
                  onTap: () => Navigator.push(context, RoutineEditScreen.route(r)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(100)),
                    child: const Row(children: [
                      Icon(Icons.edit_rounded, size: 15, color: AppColors.sub),
                      SizedBox(width: 4),
                      Text('편집', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.sub)),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 18),
              PrimaryButton(
                '운동 시작',
                icon: Icons.play_arrow_rounded,
                height: 62,
                gradient: AppGradients.lime,
                onTap: r.setCount == 0 ? null : () => launchWorkout(context, lib.sessionFor(r)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 26, margin: const EdgeInsets.symmetric(horizontal: 14), color: AppColors.line);
}

class _ExerciseLine extends StatelessWidget {
  final PlanLine line;
  const _ExerciseLine(this.line);

  @override
  Widget build(BuildContext context) {
    final ex = line.ex;
    final sets = line.sets;
    final top = line.topKg;
    final p = line.progress;
    final up = p.kind == ProgressKind.up || p.kind == ProgressKind.moreReps;
    final down = p.kind == ProgressKind.deload;
    final reps = sets.map((s) => s.reps).toSet();
    final repText = reps.isEmpty
        ? ''
        : reps.length == 1
            ? '${reps.first}회'
            : '${reps.reduce((a, b) => a < b ? a : b)}~${reps.reduce((a, b) => a > b ? a : b)}회';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: ex.part.color, shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(child: Text(ex.name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        Text(
          '${sets.length}세트 · ${ex.weighted && top > 0 ? '${kgText(top)}kg · ' : ''}$repText',
          style: AppText.num(13, weight: FontWeight.w600, color: up ? AppColors.text : AppColors.sub),
        ),
        if (up || down) ...[
          const SizedBox(width: 6),
          Icon(down ? Icons.south_rounded : Icons.north_rounded, size: 13, color: down ? AppColors.sky : AppColors.lime),
        ],
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String unit;
  const _Stat(this.value, this.unit);

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(value, style: AppText.num(24, weight: FontWeight.w900)),
        const SizedBox(width: 3),
        Text(unit, style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
      ]);
}

// ─────────────────────────────────────────── 내 종목 / 내 루틴
class _LibraryRow extends StatelessWidget {
  const _LibraryRow();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Library.I, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final lib = Library.I;
    final custom = lib.exercises.where((e) => e.custom).length;
    Widget tile(IconData icon, Color color, String title, String sub, VoidCallback onTap) => Expanded(
          child: Card2(
            onTap: onTap,
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            radius: 20,
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppText.h3.copyWith(fontSize: 14.5)),
                  const SizedBox(height: 1),
                  Text(sub, style: AppText.caption.copyWith(fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ]),
          ),
        );
    return Row(children: [
      tile(Icons.list_alt_rounded, AppColors.sky, '종목 관리', '${lib.exercises.length}개${custom > 0 ? ' · 내 종목 $custom' : ''}',
          () => Navigator.push(context, ExerciseLibraryScreen.route())),
      const SizedBox(width: 12),
      tile(Icons.playlist_add_rounded, AppColors.violet, '루틴 만들기', '내 루틴 ${lib.routines.length}개',
          () => Navigator.push(context, RoutineEditScreen.route())),
    ]);
  }
}

// ─────────────────────────────────────────── 진행 중인 운동
class _ActiveCard extends StatelessWidget {
  final CoachController c;
  const _ActiveCard(this.c);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final resting = c.phase == CoachPhase.resting;
        final color = resting ? AppColors.sky : AppColors.lime;
        final (big, unit, caption) = switch (c.phase) {
          CoachPhase.resting => ('${c.restRemaining.ceil()}', '초', '휴식 중'),
          CoachPhase.working => ('${c.reps}', '/ ${c.target}회', c.paused ? '일시정지' : '카운트 중'),
          CoachPhase.countdown => ('${c.countdown}', '', '곧 시작'),
          CoachPhase.ready => ('${c.target}', '회', '시작 대기'),
          CoachPhase.finished => ('✓', '', '완료'),
        };
        final progress = resting
            ? (c.restTotal == 0 ? 0.0 : 1 - c.restRemaining / c.restTotal)
            : (c.target == 0 ? 0.0 : c.reps / c.target);
        final ex = c.exercise;
        return Pressable(
          scale: 0.98,
          onTap: () => Navigator.push(context, WorkoutScreen.route()),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: color.withValues(alpha: 0.5), width: 1.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(children: [
              Positioned(left: -80, top: -80, child: GlowBlob(color, size: 280, opacity: 0.22)),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    _LiveDot(color),
                    const SizedBox(width: 8),
                    Text(caption, style: AppText.label.copyWith(color: color)),
                    const Spacer(),
                    Text(c.session.title, style: AppText.caption),
                  ]),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        PartTag(ex.exercise.part),
                        const SizedBox(height: 8),
                        Text(ex.exercise.name, style: AppText.h1.copyWith(fontSize: 26), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text(
                          '${c.setIndex + 1} / ${ex.sets.length}세트${ex.exercise.weighted && c.set.kg > 0 ? ' · ${kgText(c.set.kg)}kg' : ''}',
                          style: AppText.num(14, weight: FontWeight.w700, color: AppColors.sub),
                        ),
                      ]),
                    ),
                    Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                      Text(big, style: AppText.num(56, weight: FontWeight.w900, color: color)),
                      if (unit.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Text(unit, style: AppText.num(15, weight: FontWeight.w700, color: AppColors.sub)),
                      ],
                    ]),
                  ]),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(100),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      minHeight: 6,
                      backgroundColor: AppColors.surface2,
                      valueColor: AlwaysStoppedAnimation(color),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(
                      child: PrimaryButton(
                        '코치 화면 열기',
                        icon: Icons.open_in_full_rounded,
                        height: 58,
                        gradient: resting ? null : AppGradients.lime,
                        color: color,
                        onTap: () => Navigator.push(context, WorkoutScreen.route()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Pressable(
                      onTap: c.phase == CoachPhase.ready ? c.startSet : c.togglePause,
                      child: Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(20)),
                        child: Icon(
                          c.paused || c.phase == CoachPhase.ready ? Icons.play_arrow_rounded : Icons.pause_rounded,
                          size: 30,
                        ),
                      ),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class _LiveDot extends StatefulWidget {
  final Color color;
  const _LiveDot(this.color);

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.35, end: 1.0).animate(_a),
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.6), blurRadius: 8)],
          ),
        ),
      );
}

// ─────────────────────────────────────────── 보이스 코치
class _VoiceCoachCard extends StatelessWidget {
  const _VoiceCoachCard();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.settings,
      builder: (context, _) {
        final s = AppStore.settings;
        final tempo = s.mode == CountMode.tempo;
        return Card2(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: s.voicePack.color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(13)),
                child: Text(s.voicePack.emoji, style: const TextStyle(fontSize: 21)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.voicePack.label, style: AppText.h3),
                  const SizedBox(height: 2),
                  Text(s.countDown ? '남은 개수를 숫자로만 카운트' : '숫자만 짧게 카운트', style: AppText.caption),
                ]),
              ),
              RoundIcon(
                Icons.volume_up_rounded,
                size: 40,
                color: AppColors.lime,
                bg: AppColors.surface2,
                onTap: () {
                  AppStore.speaker.setRate(s.speechRate);
                  AppStore.speaker.say('셋, 둘, 하나. 휴식 1분 30초');
                },
              ),
              const SizedBox(width: 6),
              RoundIcon(Icons.tune_rounded, size: 40, bg: AppColors.surface2, onTap: () => coachSettingsSheet(context)),
            ]),
            const SizedBox(height: 14),
            Container(
              height: 46,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(15)),
              child: Row(children: [
                _ModeSeg(
                  on: tempo,
                  icon: Icons.graphic_eq_rounded,
                  label: '자동 템포 ${s.tempo.label}',
                  onTap: () => s.mode = CountMode.tempo,
                ),
                _ModeSeg(
                  on: !tempo,
                  icon: Icons.touch_app_rounded,
                  label: '탭할 때 세기',
                  onTap: () => s.mode = CountMode.manual,
                ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _ModeSeg extends StatelessWidget {
  final bool on;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ModeSeg({required this.on, required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(color: on ? AppColors.surface3 : Colors.transparent, borderRadius: BorderRadius.circular(11)),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: on ? AppColors.lime : AppColors.dim),
            const SizedBox(width: 6),
            Text(label, style: AppText.num(13, weight: FontWeight.w700, color: on ? AppColors.text : AppColors.dim)),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────── 빠른 시작 + 이번 주
class _QuickRow extends StatelessWidget {
  const _QuickRow();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: History.I, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final now = DateTime.now();
    final h = History.I;
    final done = h.daysInWeek(now);
    final goal = h.weeklyGoal;
    final monday = History.weekStart(now);
    final dots = {for (final d in h.days) if (!d.isBefore(monday)) d.difference(monday).inDays};
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Card2(
            onTap: () => startEmptyWorkout(context),
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.add_rounded, color: AppColors.text),
              ),
              const SizedBox(height: 14),
              const Text('종목 골라 시작', style: AppText.h3),
              const SizedBox(height: 2),
              const Text('루틴 없이 바로 카운트', style: AppText.caption),
            ]),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Card2(
            onTap: () => AppStore.tab.value = 1,
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text('$done', style: AppText.num(30, weight: FontWeight.w900, color: AppColors.lime)),
                Text(' / $goal일', style: AppText.num(14, weight: FontWeight.w700, color: AppColors.sub)),
              ]),
              const SizedBox(height: 8),
              _WeekDots(done: dots),
              const SizedBox(height: 10),
              const Text('이번 주 목표', style: AppText.h3),
              const SizedBox(height: 2),
              Text(done >= goal ? '이번 주 목표 달성 🎉' : '${goal - done}일 더 하면 달성', style: AppText.caption),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _WeekDots extends StatelessWidget {
  final Set<int> done;
  const _WeekDots({required this.done});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().weekday - 1;
    return Row(children: [
      for (var i = 0; i < 7; i++) ...[
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: done.contains(i) ? AppColors.lime : (i == today ? AppColors.surface3 : AppColors.surface2),
              borderRadius: BorderRadius.circular(3),
              border: i == today && !done.contains(i) ? Border.all(color: AppColors.lime.withValues(alpha: 0.6)) : null,
            ),
          ),
        ),
        if (i < 6) const SizedBox(width: 3),
      ],
    ]);
  }
}

// ─────────────────────────────────────────── 최근 운동
class _RecentRow extends StatelessWidget {
  final WorkoutRecord w;
  const _RecentRow(this.w);

  static const _wd = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final preset = Library.I.routines.where((r) => r.id == w.routineId).firstOrNull ?? Library.I.routines.where((r) => r.name == w.title).firstOrNull;
    final date = '${w.start.month}월 ${w.start.day}일 (${_wd[w.start.weekday - 1]})';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card2(
        onTap: () => recordSheet(context, w),
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        radius: 20,
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: preset?.gradient,
              color: preset == null ? AppColors.surface2 : null,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(preset?.iconData ?? Icons.fitness_center_rounded, color: Colors.black.withValues(alpha: 0.78), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(w.title, style: AppText.h3.copyWith(fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (w.prs.isNotEmpty) ...[const SizedBox(width: 6), const Text('🏆', style: TextStyle(fontSize: 13))],
              ]),
              const SizedBox(height: 3),
              Text('$date · ${w.minutes}분 · ${formatNum(w.volume)}kg', style: AppText.num(12, weight: FontWeight.w500, color: AppColors.sub)),
            ]),
          ),
          if (preset != null)
            Pressable(
              onTap: () => launchWorkout(context, Library.I.sessionFor(preset)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(100)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.replay_rounded, size: 15, color: AppColors.lime),
                  SizedBox(width: 4),
                  Text('다시', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.lime)),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// 무게 제안 요약 + 켜고 끄기
class _ProgressNote extends StatelessWidget {
  final List<PlanLine> plan;
  const _ProgressNote(this.plan);

  @override
  Widget build(BuildContext context) {
    final ups = plan.where((l) => l.progress.kind == ProgressKind.up || l.progress.kind == ProgressKind.moreReps).toList();
    final downs = plan.where((l) => l.progress.kind == ProgressKind.deload).length;
    final text = ups.isNotEmpty
        ? '지난번 목표를 채운 ${ups.length}종목 무게를 올렸어요${downs > 0 ? ' · $downs종목 디로드' : ''}'
        : (downs > 0 ? '$downs종목은 무게를 10% 낮췄어요' : '지난 기록 무게로 목표 횟수에 다시 도전해요');
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(color: AppColors.lime.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.trending_up_rounded, size: 18, color: AppColors.lime),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.35))),
          GestureDetector(
            onTap: () => _detail(context),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text('자세히', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.lime)),
            ),
          ),
        ]),
      ),
    );
  }

  void _detail(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: History.I,
        builder: (ctx, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SheetHandle(),
              const SizedBox(height: 14),
              Row(children: [
                const Expanded(child: Text('오늘 무게 제안', style: AppText.h1)),
                Switch(value: History.I.autoProgress, onChanged: (v) => History.I.auto = v),
              ]),
              const SizedBox(height: 4),
              Text('지난번에 목표 횟수를 모두 채우면 무게를 올리고, 두 번 연속 못 미치면 10% 낮춰요. 끄면 루틴에 적은 무게 그대로 시작해요.',
                  style: AppText.caption.copyWith(height: 1.5)),
              const SizedBox(height: 14),
              for (final l in plan)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l.ex.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(l.progress.reason, style: AppText.caption),
                      ]),
                    ),
                    if (l.last != null && l.ex.weighted && l.lastTopKg > 0)
                      Text('${kgText(l.lastTopKg)} → ', style: AppText.num(13, weight: FontWeight.w600, color: AppColors.sub)),
                    if (l.ex.weighted && l.topKg > 0) Text('${kgText(l.topKg)}kg', style: AppText.num(14, weight: FontWeight.w900)),
                    const SizedBox(width: 8),
                    Tag(l.progress.label,
                        color: switch (l.progress.kind) {
                          ProgressKind.up || ProgressKind.moreReps => AppColors.lime,
                          ProgressKind.deload => AppColors.sky,
                          _ => AppColors.sub,
                        }),
                  ]),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
