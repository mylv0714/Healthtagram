import 'package:flutter/material.dart';

import '../../coach/korean_count.dart';
import '../../coach/voice_coach.dart';
import '../../coach/voice_pack.dart';
import '../../data/app_store.dart';
import '../../data/history.dart';
import '../../data/library.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../library/exercise_edit_sheet.dart';
import '../widgets/common.dart';
import 'workout_screen.dart';

// ═══════════════════════════════════════════ 운동 시작
/// 세션을 시작하고 코치 화면을 연다. 진행 중인 운동이 있으면 그 화면으로 이동.
void launchWorkout(BuildContext context, WorkoutSession s) {
  if (AppStore.active.value != null) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('진행 중인 운동이 있어요. 먼저 종료해 주세요'), duration: Duration(milliseconds: 1600)));
    Navigator.of(context).push(WorkoutScreen.route());
    return;
  }
  AppStore.startWorkout(s);
  Navigator.of(context).push(WorkoutScreen.route());
}

/// 종목 하나를 골라 바로 시작 (기본 3세트)
Future<void> startEmptyWorkout(BuildContext context) async {
  final ex = await pickExercise(context);
  if (ex == null || !context.mounted) return;
  launchWorkout(context, WorkoutSession(title: '${ex.part.label} 운동', exercises: [_defaultEntry(ex)]));
}

/// 종목을 바로 추가할 때 기본 3세트. 지난 기록이 있으면 그 무게·횟수로.
ExerciseEntry _defaultEntry(Exercise ex) {
  final last = History.I.lastLog(ex.id);
  return ExerciseEntry(ex, [
    for (var i = 0; i < 3; i++)
      () {
        final s = last == null || last.sets.isEmpty ? null : last.sets[i < last.sets.length ? i : last.sets.length - 1];
        return SetEntry(
          kg: ex.weighted ? (s?.kg ?? 20) : 0,
          targetReps: s?.target ?? (ex.weighted ? 10 : 15),
          previous: History.I.previousText(ex.id, i),
        );
      }(),
  ]);
}

// ═══════════════════════════════════════════ 보이스 코치 설정 시트
Future<void> coachSettingsSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.86,
      maxChildSize: 0.94,
      builder: (ctx, scroll) => ListenableBuilder(
        listenable: AppStore.settings,
        builder: (ctx, _) {
          final s = AppStore.settings;
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              const SheetHandle(),
              const SizedBox(height: 14),
              Row(children: [
                const Expanded(child: Text('보이스 코치', style: AppText.h1)),
                Pressable(
                  onTap: () {
                    AppStore.speaker.setRate(s.speechRate);
                    AppStore.speaker.say('하나, 둘, 셋, 넷');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(color: AppColors.lime.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(100)),
                    child: const Row(children: [
                      Icon(Icons.volume_up_rounded, color: AppColors.lime, size: 18),
                      SizedBox(width: 6),
                      Text('미리듣기', style: TextStyle(color: AppColors.lime, fontWeight: FontWeight.w800, fontSize: 13)),
                    ]),
                  ),
                ),
              ]),
              const SizedBox(height: 18),
              const Text('목소리', style: AppText.label),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.55,
                children: [
                  for (final v in VoicePack.values)
                    _VoiceCard(v, on: s.voicePack == v, onTap: () {
                      s.voicePack = v;
                      AppStore.speaker.pack = v;
                      AppStore.speaker.say('하나, 둘, 셋');
                    }),
                ],
              ),
              const SizedBox(height: 22),
              const Text('카운트 방식', style: AppText.label),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _ModeCard(
                    icon: Icons.graphic_eq_rounded,
                    title: '템포 가이드',
                    desc: '앱이 박자를 리드하며\n자동으로 세어줘요',
                    on: s.mode == CountMode.tempo,
                    onTap: () => s.mode = CountMode.tempo,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeCard(
                    icon: Icons.touch_app_rounded,
                    title: '탭 카운트',
                    desc: '한 개 할 때마다 화면을\n탭하면 읽어줘요',
                    on: s.mode == CountMode.manual,
                    onTap: () => s.mode = CountMode.manual,
                  ),
                ),
              ]),
              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                child: s.mode == CountMode.tempo ? _TempoEditor(s) : const SizedBox(width: double.infinity),
              ),
              const SizedBox(height: 18),
              Card2(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  _SwitchRow('남은 개수로 세기', '“다섯… 넷… 셋…” 거꾸로 카운트', s.countDown, (v) => s.countDown = v),
                  _SwitchRow('휴식 후 자동 시작', '휴식이 끝나면 바로 다음 세트', s.autoStartNext, (v) => s.autoStartNext = v),
                  _SwitchRow('진동 피드백', '카운트마다 짧은 진동', s.haptics, (v) => s.haptics = v),
                ]),
              ),
              const SizedBox(height: 18),
              Card2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Text('말하기 속도', style: AppText.h3),
                    const Spacer(),
                    Text('${(s.speechRate * 2).toStringAsFixed(1)}x', style: AppText.num(14, color: AppColors.lime)),
                  ]),
                  Slider(
                    value: s.speechRate,
                    min: 0.3,
                    max: 0.9,
                    onChanged: (v) => s.speechRate = v,
                    onChangeEnd: (v) {
                      AppStore.speaker.setRate(v);
                      AppStore.speaker.say('하나, 둘, 셋');
                    },
                  ),
                ]),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _VoiceCard extends StatelessWidget {
  final VoicePack v;
  final bool on;
  final VoidCallback onTap;
  const _VoiceCard(this.v, {required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: on ? v.color.withValues(alpha: 0.12) : AppColors.surface2,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? v.color : Colors.transparent, width: 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(v.emoji, style: const TextStyle(fontSize: 22)),
            const Spacer(),
            Icon(on ? Icons.graphic_eq_rounded : Icons.play_circle_outline_rounded, color: on ? v.color : AppColors.dim, size: 20),
          ]),
          const Spacer(),
          Text(v.label, style: AppText.h3.copyWith(fontSize: 15, color: on ? AppColors.text : AppColors.text.withValues(alpha: 0.85))),
          const SizedBox(height: 2),
          Text(v.desc, style: AppText.caption.copyWith(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String desc;
  final bool on;
  final VoidCallback onTap;
  const _ModeCard({required this.icon, required this.title, required this.desc, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: on ? AppColors.lime.withValues(alpha: 0.1) : AppColors.surface2,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? AppColors.lime : Colors.transparent, width: 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: on ? AppColors.lime : AppColors.sub, size: 26),
            const Spacer(),
            Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? AppColors.lime : AppColors.dim, size: 20),
          ]),
          const SizedBox(height: 14),
          Text(title, style: AppText.h3),
          const SizedBox(height: 4),
          Text(desc, style: AppText.caption.copyWith(height: 1.4)),
        ]),
      ),
    );
  }
}

class _TempoEditor extends StatelessWidget {
  final CoachSettings s;
  const _TempoEditor(this.s);

  @override
  Widget build(BuildContext context) {
    final t = s.tempo;
    final parts = [
      ('내리기', t.down, AppColors.sky, (double v) => s.tempo = t.copyWith(down: v), 0.5),
      ('아래 멈춤', t.holdBottom, AppColors.sub, (double v) => s.tempo = t.copyWith(holdBottom: v), 0.0),
      ('올리기', t.up, AppColors.lime, (double v) => s.tempo = t.copyWith(up: v), 0.5),
      ('위 멈춤', t.holdTop, AppColors.dim, (double v) => s.tempo = t.copyWith(holdTop: v), 0.0),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Card2(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('템포', style: AppText.h3),
            const SizedBox(width: 8),
            Text(t.label, style: AppText.num(15, color: AppColors.lime)),
            const Spacer(),
            Text('1회 ${t.total.toStringAsFixed(1)}초', style: AppText.caption),
          ]),
          const SizedBox(height: 14),
          // 비율 바
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: Row(children: [
                for (final p in parts)
                  if (p.$2 > 0) Expanded(flex: (p.$2 * 10).round(), child: Container(color: p.$3, margin: const EdgeInsets.only(right: 2))),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Row(children: [
            for (final p in parts)
              Expanded(
                child: Column(children: [
                  Text(p.$1, style: AppText.caption.copyWith(color: p.$3 == AppColors.dim ? AppColors.sub : p.$3, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text('${p.$2 == p.$2.roundToDouble() ? p.$2.toInt() : p.$2}초', style: AppText.num(22, weight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _Mini(Icons.remove_rounded, () => p.$4((p.$2 - 0.5).clamp(p.$5, 6))),
                    const SizedBox(width: 6),
                    _Mini(Icons.add_rounded, () => p.$4((p.$2 + 0.5).clamp(p.$5, 6))),
                  ]),
                ]),
              ),
          ]),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (name, tp) in const [
              ('근비대 2-0-1-1', Tempo(2, 0, 1, 1)),
              ('슬로우 3-1-1-0', Tempo(3, 1, 1, 0)),
              ('파워 1-0-1-0', Tempo(1, 0, 1, 0)),
              ('정지 2-2-1-0', Tempo(2, 2, 1, 0)),
            ])
              Pressable(
                onTap: () => s.tempo = tp,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: t.label == tp.label ? AppColors.text : AppColors.surface2,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: t.label == tp.label ? Colors.black : AppColors.sub)),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _Mini(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: 0.85,
        child: Container(
          width: 30,
          height: 30,
          decoration: const BoxDecoration(color: AppColors.surface2, shape: BoxShape.circle),
          child: Icon(icon, size: 16),
        ),
      );
}

class _SwitchRow extends StatelessWidget {
  final String title;
  final String desc;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow(this.title, this.desc, this.value, this.onChanged);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.h3.copyWith(fontSize: 15)),
            const SizedBox(height: 2),
            Text(desc, style: AppText.caption),
          ]),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: Colors.black,
          activeTrackColor: AppColors.lime,
          inactiveThumbColor: AppColors.sub,
          inactiveTrackColor: AppColors.surface2,
          trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════ 운동 목록 (세트 테이블)
Future<void> exerciseListSheet(BuildContext context, CoachController c) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.94,
      builder: (ctx, scroll) => ListenableBuilder(
        listenable: c,
        builder: (ctx, _) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            const SheetHandle(),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [
                Expanded(child: Text(c.session.title, style: AppText.h2)),
                Text('${formatNum(c.session.volume)}kg', style: AppText.num(15, color: AppColors.lime)),
              ]),
            ),
            const SizedBox(height: 14),
            for (var e = 0; e < c.session.exercises.length; e++) ...[
              _ExerciseTable(c: c, e: e, close: () => Navigator.pop(ctx)),
              const SizedBox(height: 12),
            ],
            PrimaryButton('운동 추가', icon: Icons.add_rounded, outlined: true, color: AppColors.lime, onTap: () async {
              final ex = await pickExercise(ctx);
              if (ex == null) return;
              c.session.exercises.add(_defaultEntry(ex));
              c.refresh();
            }),
          ],
        ),
      ),
    ),
  );
}

class _ExerciseTable extends StatelessWidget {
  final CoachController c;
  final int e;
  final VoidCallback close;
  const _ExerciseTable({required this.c, required this.e, required this.close});

  @override
  Widget build(BuildContext context) {
    final entry = c.session.exercises[e];
    const hs = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.dim, letterSpacing: 0.4);
    return Card2(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Column(children: [
        Row(children: [
          Container(width: 4, height: 18, decoration: BoxDecoration(color: entry.exercise.part.color, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Expanded(child: Text(entry.exercise.name, style: AppText.h3)),
          Text('${entry.doneSets}/${entry.sets.length}', style: AppText.num(13, color: AppColors.sub)),
        ]),
        const SizedBox(height: 12),
        const Row(children: [
          SizedBox(width: 40, child: Text('세트', style: hs, textAlign: TextAlign.center)),
          Expanded(flex: 3, child: Text('이전', style: hs, textAlign: TextAlign.center)),
          Expanded(flex: 2, child: Text('KG', style: hs, textAlign: TextAlign.center)),
          Expanded(flex: 2, child: Text('횟수', style: hs, textAlign: TextAlign.center)),
          SizedBox(width: 40, child: Icon(Icons.check_rounded, size: 14, color: AppColors.dim)),
        ]),
        const SizedBox(height: 4),
        for (var s = 0; s < entry.sets.length; s++) _row(context, entry, s),
        TextButton.icon(
          onPressed: () {
            final last = entry.sets.isEmpty ? null : entry.sets.last;
            entry.sets.add(SetEntry(kg: last?.kg ?? 20, targetReps: last?.targetReps ?? 10));
            c.refresh();
          },
          icon: const Icon(Icons.add_rounded, size: 18, color: AppColors.sub),
          label: const Text('세트 추가', style: TextStyle(color: AppColors.sub, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, ExerciseEntry entry, int s) {
    final set = entry.sets[s];
    final current = c.exIndex == e && c.setIndex == s && c.phase != CoachPhase.finished;
    final done = set.done;
    return Pressable(
      scale: 0.98,
      onTap: () {
        c.jumpTo(e, s);
        close();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(vertical: 2),
        height: 46,
        decoration: BoxDecoration(
          color: done ? AppColors.lime.withValues(alpha: 0.08) : (current ? AppColors.surface2 : Colors.transparent),
          borderRadius: BorderRadius.circular(12),
          border: current ? Border.all(color: AppColors.lime.withValues(alpha: 0.6)) : null,
        ),
        child: Row(children: [
          SizedBox(
            width: 40,
            child: Center(
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: current ? AppColors.lime : AppColors.surface2, borderRadius: BorderRadius.circular(8)),
                child: Text('${s + 1}', style: AppText.num(13, color: current ? Colors.black : AppColors.text)),
              ),
            ),
          ),
          Expanded(flex: 3, child: Text(set.previous ?? '-', textAlign: TextAlign.center, style: AppText.num(13, weight: FontWeight.w600, color: AppColors.dim))),
          Expanded(
            flex: 2,
            child: GestureDetector(
              onTap: () => editSetSheet(context, c, e, s),
              child: Text(entry.exercise.weighted ? kgText(set.kg) : '-', textAlign: TextAlign.center, style: AppText.num(16)),
            ),
          ),
          Expanded(
            flex: 2,
            child: GestureDetector(
              onTap: () => editSetSheet(context, c, e, s),
              child: Text(done ? '${set.doneReps}' : '${set.targetReps}',
                  textAlign: TextAlign.center, style: AppText.num(16, color: done && set.doneReps < set.targetReps ? AppColors.fire : AppColors.text)),
            ),
          ),
          SizedBox(
            width: 40,
            child: Icon(done ? Icons.check_circle_rounded : Icons.circle_outlined, color: done ? AppColors.lime : AppColors.surface3, size: 22),
          ),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════ 세트 편집 (무게/횟수)
Future<void> editSetSheet(BuildContext context, CoachController c, int e, int s) {
  final entry = c.session.exercises[e];
  final set = entry.sets[s];
  return showModalBottomSheet(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        void update(VoidCallback f) {
          setLocal(f);
          c.refresh();
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SheetHandle(),
              const SizedBox(height: 12),
              Text('${entry.exercise.name} · ${s + 1}세트', style: AppText.h2),
              const SizedBox(height: 20),
              if (entry.exercise.weighted) ...[
                _Stepper(
                  label: '무게',
                  value: kgText(set.kg),
                  unit: 'kg',
                  onMinus: () => update(() => set.kg = (set.kg - 2.5).clamp(0, 500)),
                  onPlus: () => update(() => set.kg = (set.kg + 2.5).clamp(0, 500)),
                  quick: [
                    ('-5', () => update(() => set.kg = (set.kg - 5).clamp(0, 500))),
                    ('+5', () => update(() => set.kg = (set.kg + 5).clamp(0, 500))),
                    ('+10', () => update(() => set.kg = (set.kg + 10).clamp(0, 500))),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              _Stepper(
                label: '목표 횟수',
                value: '${set.targetReps}',
                unit: '회',
                onMinus: () => update(() => set.targetReps = (set.targetReps - 1).clamp(1, 100)),
                onPlus: () => update(() => set.targetReps = (set.targetReps + 1).clamp(1, 100)),
                quick: [
                  for (final n in [5, 8, 10, 12, 15]) ('$n', () => update(() => set.targetReps = n)),
                ],
              ),
              const SizedBox(height: 20),
              PrimaryButton('확인', onTap: () => Navigator.pop(ctx)),
            ]),
          ),
        );
      },
    ),
  );
}

class _Stepper extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final List<(String, VoidCallback)> quick;
  const _Stepper({required this.label, required this.value, required this.unit, required this.onMinus, required this.onPlus, this.quick = const []});

  @override
  Widget build(BuildContext context) {
    return Card2(
      color: AppColors.surface2,
      child: Column(children: [
        Row(children: [
          Text(label, style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
          const Spacer(),
          for (final (t, f) in quick)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Pressable(
                onTap: f,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(100)),
                  child: Text(t, style: AppText.num(12, weight: FontWeight.w700)),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          RoundIcon(Icons.remove_rounded, onTap: onMinus, size: 52, bg: AppColors.surface3),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(value, style: AppText.num(44, weight: FontWeight.w900)),
              const SizedBox(width: 4),
              Text(unit, style: const TextStyle(fontSize: 16, color: AppColors.sub, fontWeight: FontWeight.w700)),
            ]),
          ),
          RoundIcon(Icons.add_rounded, onTap: onPlus, size: 52, bg: AppColors.surface3),
        ]),
      ]),
    );
  }
}

// ═══════════════════════════════════════════ 운동 선택
Future<Exercise?> pickExercise(BuildContext context) {
  return showModalBottomSheet<Exercise>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => const _ExercisePicker(),
  );
}

class _ExercisePicker extends StatefulWidget {
  const _ExercisePicker();
  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  BodyPart? _part;
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.replaceAll(' ', '');
    final list = Library.I.exercises.where((e) => (_part == null || e.part == _part) && (q.isEmpty || e.name.replaceAll(' ', '').contains(q))).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.94,
      builder: (ctx, scroll) => Column(children: [
        const SheetHandle(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: TextField(
            onChanged: (v) => setState(() => _q = v.trim()),
            style: const TextStyle(fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: '운동 이름 검색',
              hintStyle: const TextStyle(color: AppColors.dim),
              prefixIcon: const Icon(Icons.search_rounded, color: AppColors.sub),
              filled: true,
              fillColor: AppColors.surface2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
        ),
        SizedBox(
          height: 38,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            _chip('전체', _part == null, AppColors.text, () => setState(() => _part = null)),
            for (final p in BodyPart.values.where((p) => p != BodyPart.cardio)) _chip(p.label, _part == p, p.color, () => setState(() => _part = p)),
          ]),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            controller: scroll,
            itemCount: list.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                // 목록에 없으면 바로 만들기 (검색어를 이름으로)
                return ListTile(
                  onTap: () async {
                    final ex = await editExerciseSheet(context, initialName: _q, initialPart: _part);
                    if (ex != null && context.mounted) Navigator.pop(context, ex);
                  },
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: AppColors.lime.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.add_rounded, color: AppColors.lime),
                  ),
                  title: Text(_q.isEmpty ? '새 종목 만들기' : "'$_q' 새 종목으로 만들기", style: AppText.h3.copyWith(fontSize: 15, color: AppColors.lime)),
                  subtitle: const Text('이름·부위·휴식 시간을 내 맘대로', style: AppText.caption),
                );
              }
              final ex = list[i - 1];
              return ListTile(
                onTap: () => Navigator.pop(context, ex),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: ex.part.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                  alignment: Alignment.center,
                  child: Text(ex.name.characters.first, style: TextStyle(color: ex.part.color, fontWeight: FontWeight.w900, fontSize: 16)),
                ),
                title: Text(ex.name, style: AppText.h3.copyWith(fontSize: 15)),
                subtitle: Text('${ex.part.label} · ${ex.equipment}${ex.custom ? ' · 내 종목' : ''}', style: AppText.caption),
                trailing: const Icon(Icons.add_circle_outline_rounded, color: AppColors.sub),
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _chip(String t, bool on, Color color, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? color : AppColors.surface2, borderRadius: BorderRadius.circular(100)),
            child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Colors.black : AppColors.sub)),
          ),
        ),
      );
}
