import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:flutter/services.dart';

import '../../coach/korean_count.dart';
import '../../coach/voice_coach.dart';
import '../../data/app_store.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import 'coach_ring.dart';
import 'summary_screen.dart';
import 'reserve_picker.dart';
import 'workout_sheets.dart';

/// 보이스 코치 풀스크린 운동 화면
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  static Route<void> route() => PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => const WorkoutScreen(),
        transitionsBuilder: (_, a, _, child) {
          final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(curved), child: child);
        },
      );

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  bool _summaryShown = false;

  /// 코치 화면을 보고 있을 때만 화면을 켜 둔다 (화면이 꺼져도 카운트는 백그라운드에서 계속됨)
  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _pulse.dispose();
    super.dispose();
  }

  void _maybeShowSummary(CoachController c) {
    if (c.phase != CoachPhase.finished || _summaryShown) return;
    _summaryShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SummaryScreen(session: c.session)));
    });
  }

  Future<void> _confirmFinish(CoachController c) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            const Text('오늘 운동을 마칠까요?', style: AppText.h2),
            const SizedBox(height: 6),
            Text('${c.session.doneSets}세트 · ${formatNum(c.session.volume)}kg 기록됨', style: AppText.body.copyWith(color: AppColors.sub)),
            const SizedBox(height: 24),
            PrimaryButton('운동 완료', icon: Icons.flag_rounded, onTap: () => Navigator.pop(ctx, true)),
            const SizedBox(height: 10),
            PrimaryButton('계속 하기', outlined: true, color: AppColors.sub, onTap: () => Navigator.pop(ctx, false)),
          ]),
        ),
      ),
    );
    if (ok == true) {
      c.finishWorkout();
      AppStore.speaker.say('수고했어요!');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CoachController?>(
      valueListenable: AppStore.active,
      builder: (context, c, _) {
        if (c == null) return const Scaffold();
        return ListenableBuilder(
          listenable: Listenable.merge([c, AppStore.settings]),
          builder: (context, _) {
            _maybeShowSummary(c);
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light,
              child: Scaffold(
                backgroundColor: AppColors.bg,
                body: Stack(children: [
                  // 배경 분위기 글로우
                  Positioned(top: -160, left: -120, right: -120, child: Center(child: GlowBlob(_accent(c), size: 520, opacity: 0.16))),
                  SafeArea(
                    child: Column(children: [
                      _topBar(c),
                      _header(c),
                      Expanded(child: _ringArea(c)),
                      _controls(c),
                      _bottomRow(c),
                    ]),
                  ),
                ]),
              ),
            );
          },
        );
      },
    );
  }

  Color _accent(CoachController c) => switch (c.phase) {
        CoachPhase.countdown => AppColors.fire,
        CoachPhase.resting => AppColors.sky,
        _ => AppColors.lime,
      };

  // ───────────────────────── 상단
  Widget _topBar(CoachController c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Row(children: [
        RoundIcon(Icons.keyboard_arrow_down_rounded, onTap: () => Navigator.pop(context)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(100)),
          child: Row(children: [
            FadeTransition(
              opacity: c.paused ? const AlwaysStoppedAnimation(1) : _pulse,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: c.paused ? AppColors.sub : AppColors.fire, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 8),
            Text(formatDuration(c.session.elapsed), style: AppText.num(15, weight: FontWeight.w700)),
          ]),
        ),
        const Spacer(),
        Pressable(
          onTap: () => _confirmFinish(c),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.fire.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(100)),
            child: const Text('종료', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
        ),
      ]),
    );
  }

  Widget _header(CoachController c) {
    final ex = c.exercise;
    final s = c.set;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          PartTag(ex.exercise.part, fontSize: 12),
          const SizedBox(width: 8),
          Text('운동 ${c.exIndex + 1}/${c.session.exercises.length}', style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Text(ex.exercise.name, key: ValueKey(ex.exercise.id), style: AppText.h1),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _SetPills(c)),
          const SizedBox(width: 12),
          Pressable(
            onTap: () => editSetSheet(context, c, c.exIndex, c.setIndex),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                if (ex.exercise.weighted && s.kg > 0) ...[
                  Text(kgText(s.kg), style: AppText.num(20, weight: FontWeight.w900)),
                  const Text(' kg', style: TextStyle(fontSize: 12, color: AppColors.sub, fontWeight: FontWeight.w700)),
                ] else
                  const Text('맨몸', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                const SizedBox(width: 6),
                const Icon(Icons.edit_rounded, size: 14, color: AppColors.sub),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }

  // ───────────────────────── 링
  Widget _ringArea(CoachController c) {
    final manual = !c.isTempo;
    final tappable = c.phase == CoachPhase.ready || (manual && c.phase == CoachPhase.working && !c.paused);
    return Center(
      child: LayoutBuilder(builder: (context, box) {
        final size = (box.biggest.shortestSide - 16).clamp(200.0, 340.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: !tappable
              ? null
              : () {
                  if (c.phase == CoachPhase.ready) {
                    c.startSet();
                  } else {
                    c.tapRep();
                  }
                },
          child: SizedBox(
            width: size,
            height: size,
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) {
                final (segments, filled, fillColor, inner, innerColor) = _ringValues(c);
                return CustomPaint(
                  painter: CoachRingPainter(
                    segments: segments,
                    filled: filled,
                    fillColor: fillColor,
                    innerProgress: inner,
                    innerColor: innerColor,
                    glow: c.paused ? 0 : (c.phase == CoachPhase.working ? 0.6 + _pulse.value * 0.4 : 0.3),
                  ),
                  child: Center(child: _ringCenter(c, size)),
                );
              },
            ),
          ),
        );
      }),
    );
  }

  (int, double, Color, double, Color) _ringValues(CoachController c) {
    switch (c.phase) {
      case CoachPhase.resting:
        final f = c.restTotal == 0 ? 0.0 : c.restRemaining / c.restTotal;
        return (0, f, AppColors.sky, 0, AppColors.sky);
      case CoachPhase.countdown:
        return (c.target, 0, AppColors.lime, c.phaseProgress, AppColors.fire);
      case CoachPhase.working:
        final partial = c.isTempo && (c.repPhase == RepPhase.up) ? c.phaseProgress : 0.0;
        return (c.target, c.reps + partial, AppColors.lime, c.isTempo ? c.phaseProgress : 0, _repColor(c.repPhase));
      case CoachPhase.ready:
      case CoachPhase.finished:
        return (c.target, 0, AppColors.lime, 0, AppColors.lime);
    }
  }

  Color _repColor(RepPhase p) => switch (p) {
        RepPhase.down => AppColors.sky,
        RepPhase.up => AppColors.lime,
        _ => AppColors.sub,
      };

  String _repLabel(RepPhase p) => switch (p) {
        RepPhase.down => '↓  내리고',
        RepPhase.holdBottom => '버티기',
        RepPhase.up => '↑  올려',
        RepPhase.holdTop => '쥐어짜기',
      };

  Widget _ringCenter(CoachController c, double size) {
    final big = size * 0.42;
    switch (c.phase) {
      case CoachPhase.ready:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: size * 0.3,
            height: size * 0.3,
            decoration: BoxDecoration(
              gradient: AppGradients.lime,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: AppColors.lime.withValues(alpha: 0.4 + _pulse.value * 0.2), blurRadius: 40)],
            ),
            child: Icon(Icons.play_arrow_rounded, color: Colors.black, size: size * 0.18),
          ),
          const SizedBox(height: 16),
          Text('${c.setIndex + 1}세트 · 목표 ${c.target}회', style: AppText.h3),
          const SizedBox(height: 4),
          const Text('탭해서 시작', style: AppText.caption),
        ]);
      case CoachPhase.countdown:
        return Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('준비', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.fire)),
          _BigNumber('${c.countdown}', size: big, color: AppColors.fire),
          Text('목표 ${c.target}회', style: AppText.caption.copyWith(fontSize: 14)),
        ]);
      case CoachPhase.working:
        final shown = AppStore.settings.countDown ? (c.target - c.reps) : c.reps;
        final label = c.paused ? '일시정지' : (c.isTempo ? _repLabel(c.repPhase) : '탭해서 카운트');
        final labelColor = c.paused ? AppColors.sub : (c.isTempo ? _repColor(c.repPhase) : AppColors.lime);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            child: Text(label, key: ValueKey(label), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: labelColor, letterSpacing: 0.5)),
          ),
          _BigNumber('$shown', size: big, color: c.paused ? AppColors.sub : AppColors.text),
          Text(AppStore.settings.countDown ? '개 남음' : '/ ${c.target}회', style: AppText.num(18, weight: FontWeight.w700, color: AppColors.sub)),
        ]);
      case CoachPhase.resting:
        final r = c.restRemaining.ceil();
        return Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('휴식', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.sky, letterSpacing: 0.5)),
          const SizedBox(height: 6),
          Text('${r ~/ 60}:${(r % 60).toString().padLeft(2, '0')}', style: AppText.num(size * 0.24, weight: FontWeight.w900)),
          const SizedBox(height: 10),
          Text('다음', style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          // 종목 이름이 길어도 한 줄로 (줄어들어 맞춤), 세트 정보는 다음 줄
          SizedBox(
            width: size * 0.6,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(c.exercise.exercise.name, maxLines: 1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            ),
          ),
          Text(
            '${c.setIndex + 1}세트 · ${c.exercise.exercise.weighted && c.set.kg > 0 ? '${kgText(c.set.kg)}kg × ' : ''}${c.target}회',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.35),
          ),
        ]);
      case CoachPhase.finished:
        return const Text('🏁', style: TextStyle(fontSize: 72));
    }
  }

  // ───────────────────────── 하단 조작
  Widget _controls(CoachController c) {
    final resting = c.phase == CoachPhase.resting;
    final ready = c.phase == CoachPhase.ready;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
      child: Column(children: [
        if (resting && c.askReserve != null) ...[
          Text('${c.session.exercises[c.askReserve!].exercise.name} 마지막 세트, 몇 개 더 할 수 있었어요?',
              textAlign: TextAlign.center, style: AppText.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text)),
          const SizedBox(height: 8),
          ReservePicker(onPick: c.setReserve),
          const SizedBox(height: 14),
        ],
        if (!ready)
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            if (resting) ...[
              _CtrlButton(label: '-10초', icon: Icons.remove_rounded, onTap: () => c.addRest(-10)),
              _CtrlButton(icon: c.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, big: true, onTap: c.togglePause),
              _CtrlButton(label: '+30초', icon: Icons.add_rounded, onTap: () => c.addRest(30)),
            ] else ...[
              _CtrlButton(label: '목표 -1', icon: Icons.remove_rounded, onTap: () => c.adjustTarget(-1)),
              _CtrlButton(icon: c.paused ? Icons.play_arrow_rounded : Icons.pause_rounded, big: true, onTap: c.togglePause),
              _CtrlButton(label: '목표 +1', icon: Icons.add_rounded, onTap: () => c.adjustTarget(1)),
            ],
          ]),
        const SizedBox(height: 16),
        if (resting)
          PrimaryButton('휴식 건너뛰고 시작', icon: Icons.skip_next_rounded, gradient: AppGradients.ocean, onTap: c.skipRest)
        else if (ready)
          PrimaryButton('${c.setIndex + 1}세트 시작', icon: Icons.play_arrow_rounded, gradient: AppGradients.lime, onTap: c.startSet)
        else
          PrimaryButton('세트 완료  ·  ${c.reps}회', icon: Icons.check_rounded, gradient: AppGradients.lime, onTap: c.completeSetNow),
      ]),
    );
  }

  Widget _bottomRow(CoachController c) {
    final s = AppStore.settings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(children: [
        Pressable(
          onTap: () => coachSettingsSheet(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(100)),
            child: Row(children: [
              Icon(s.mode == CountMode.tempo ? Icons.graphic_eq_rounded : Icons.touch_app_rounded, size: 18, color: AppColors.lime),
              const SizedBox(width: 8),
              Text(s.mode == CountMode.tempo ? '템포 ${s.tempo.label}' : '탭 카운트', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              const Icon(Icons.record_voice_over_rounded, size: 16, color: AppColors.sub),
            ]),
          ),
        ),
        const Spacer(),
        Pressable(
          onTap: () => exerciseListSheet(context, c),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(100)),
            child: Row(children: [
              const Icon(Icons.format_list_bulleted_rounded, size: 18),
              const SizedBox(width: 8),
              Text('운동 목록 ${c.session.doneSets}/${c.session.exercises.fold(0, (a, e) => a + e.sets.length)}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _BigNumber extends StatelessWidget {
  final String text;
  final double size;
  final Color color;
  const _BigNumber(this.text, {required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, a) => ScaleTransition(
        scale: Tween(begin: 0.6, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
        child: FadeTransition(opacity: a, child: child),
      ),
      child: Text(text, key: ValueKey(text), style: AppText.num(size, weight: FontWeight.w900, color: color, height: 1.05)),
    );
  }
}

class _CtrlButton extends StatelessWidget {
  final String? label;
  final IconData icon;
  final bool big;
  final VoidCallback onTap;
  const _CtrlButton({this.label, required this.icon, this.big = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = big ? 76.0 : 64.0;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Pressable(
        onTap: onTap,
        scale: 0.9,
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            color: big ? AppColors.text : AppColors.surface,
            shape: BoxShape.circle,
            border: big ? null : Border.all(color: AppColors.line),
          ),
          child: Icon(icon, size: big ? 38 : 28, color: big ? Colors.black : AppColors.text),
        ),
      ),
      const SizedBox(height: 6),
      SizedBox(height: 14, child: Text(label ?? '', style: AppText.caption.copyWith(fontSize: 11, fontWeight: FontWeight.w700))),
    ]);
  }
}

class _SetPills extends StatelessWidget {
  final CoachController c;
  const _SetPills(this.c);

  @override
  Widget build(BuildContext context) {
    final sets = c.exercise.sets;
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: sets.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (_, i) {
          final s = sets[i];
          final current = i == c.setIndex && c.phase != CoachPhase.finished;
          return Pressable(
            onTap: () => c.jumpTo(c.exIndex, i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: current ? 52 : 38,
              decoration: BoxDecoration(
                color: s.done ? AppColors.lime : (current ? AppColors.lime.withValues(alpha: 0.12) : AppColors.surface),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: current ? AppColors.lime : Colors.transparent, width: 1.5),
              ),
              alignment: Alignment.center,
              child: s.done
                  ? const Icon(Icons.check_rounded, size: 18, color: Colors.black)
                  : Text('${i + 1}', style: AppText.num(14, weight: FontWeight.w800, color: current ? AppColors.lime : AppColors.sub)),
            ),
          );
        },
      ),
    );
  }
}
