import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../coach/korean_count.dart';
import '../../data/app_store.dart';
import '../../data/checkins.dart';
import '../../data/history.dart';
import '../../data/reminder.dart';
import '../../models/history.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import 'report_screen.dart';
import '../widgets/common.dart';

/// 기록 탭: 이번 주 목표 / 달력 / 주간 볼륨 / 부위 비중 / 최고 기록 / 운동 목록 — 모두 실제 기록
class RecordScreen extends StatelessWidget {
  const RecordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([History.I, CheckIns.I]),
      builder: (context, _) {
        final h = History.I;
        final empty = h.records.isEmpty;
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverAppBar(
              floating: true,
              toolbarHeight: 64,
              titleSpacing: 20,
              title: const Text('기록'),
              actions: [
                RoundIcon(Icons.flag_rounded, onTap: () => _goalSheet(context)),
                const SizedBox(width: 16),
              ],
            ),
            SliverList.list(children: [
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _WeekHero()),
              if (!empty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Card2(
                    onTap: () => Navigator.push(context, ReportScreen.route(History.weekStart(DateTime.now()))),
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                    child: const Row(children: [
                      Icon(Icons.insights_rounded, color: AppColors.sky),
                      SizedBox(width: 12),
                      Expanded(child: Text('주간 리포트', style: AppText.h3)),
                      Text('지난 주도 볼 수 있어요', style: AppText.caption),
                      Icon(Icons.chevron_right_rounded, color: AppColors.sub),
                    ]),
                  ),
                ),
              if (empty) const Padding(padding: EdgeInsets.fromLTRB(16, 14, 16, 0), child: _EmptyCard()),
              const SectionHeader('운동 달력'),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _MonthCalendar()),
              if (!empty) ...[
                const SectionHeader('주간 볼륨'),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _WeeklyVolumeChart()),
                const SectionHeader('부위별 비중 · 최근 4주'),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _PartSplit()),
                const SectionHeader('최고 기록'),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _BestLifts()),
                SectionHeader('운동 기록 ${h.records.length}회'),
                for (final r in h.records.take(30)) _RecordTile(r),
              ],
              const SizedBox(height: 120),
            ]),
          ],
        );
      },
    );
  }
}

Future<void> _goalSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: History.I,
      builder: (ctx, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            const Text('주간 목표', style: AppText.h1),
            const SizedBox(height: 4),
            Text('일주일(월~일)에 며칠 운동할까요?', style: AppText.body.copyWith(color: AppColors.sub)),
            const SizedBox(height: 18),
            Row(children: [
              for (var d = 1; d <= 7; d++) ...[
                Expanded(
                  child: Pressable(
                    onTap: () => History.I.goal = d,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: History.I.weeklyGoal == d ? AppColors.lime : AppColors.surface2,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text('$d', style: AppText.num(18, weight: FontWeight.w900, color: History.I.weeklyGoal == d ? Colors.black : AppColors.text)),
                    ),
                  ),
                ),
                if (d < 7) const SizedBox(width: 6),
              ],
            ]),
            const SizedBox(height: 22),
            // 운동 알림: 정한 시간에, 아직 운동 안 한 날만
            ListenableBuilder(
              listenable: Reminder.I,
              builder: (ctx, _) {
                final r = Reminder.I;
                return Card2(
                  color: AppColors.surface2,
                  padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                  radius: 18,
                  child: Row(children: [
                    const Icon(Icons.alarm_rounded, color: AppColors.lime),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('운동 알림', style: AppText.h3),
                        Text(r.on ? '매일 · 운동한 날은 안 울려요' : '정한 시간에 오늘 운동을 알려 줘요', style: AppText.caption),
                      ]),
                    ),
                    if (r.on)
                      TextButton(
                        onPressed: () async {
                          final t = await showTimePicker(context: ctx, initialTime: TimeOfDay(hour: r.hour, minute: r.minute));
                          if (t != null) await r.set(hour: t.hour, minute: t.minute);
                        },
                        child: Text(r.timeLabel, style: AppText.num(14, weight: FontWeight.w800, color: AppColors.lime)),
                      ),
                    Switch(value: r.on, activeThumbColor: AppColors.lime, onChanged: (v) => r.set(on: v)),
                  ]),
                );
              },
            ),
          ]),
        ),
      ),
    ),
  );
}

// ─────────────────────────────────────────── 이번 주
class _WeekHero extends StatelessWidget {
  const _WeekHero();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([History.I, CheckIns.I]), builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final h = History.I;
    final now = DateTime.now();
    final done = h.daysInWeek(now);
    final goal = h.weeklyGoal;
    final weeks = h.weeklyVolume(2, now);
    final thisV = weeks.last.$2, lastV = weeks.first.$2;
    final streak = h.goalWeekStreak(now);
    final left = goal - done;
    return Card2(
      padding: const EdgeInsets.all(20),
      child: Row(children: [
        SizedBox(
          width: 96,
          height: 96,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(size: const Size(96, 96), painter: _ArcPainter((done / goal).clamp(0.0, 1.0))),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$done', style: AppText.num(32, weight: FontWeight.w900)),
              Text('/ $goal일', style: AppText.caption.copyWith(fontSize: 11)),
            ]),
          ]),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(left > 0 ? '이번 주 목표까지 $left일' : '이번 주 목표 달성! 🎉', style: AppText.h3),
            const SizedBox(height: 4),
            Text(
              thisV > 0
                  ? '이번 주 볼륨 ${formatNum(thisV)}kg${lastV > 0 ? ' · 지난주의 ${(thisV / lastV * 100).round()}%' : ''}'
                  : (lastV > 0 ? '지난주 볼륨 ${formatNum(lastV)}kg' : '운동을 끝내면 볼륨이 쌓여요'),
              style: AppText.caption.copyWith(height: 1.4),
            ),
            const SizedBox(height: 12),
            if (streak > 0)
              Row(children: [
                const Text('🔥', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 4),
                Text('$streak주 연속 목표 달성', style: AppText.num(13, weight: FontWeight.w800, color: AppColors.fire)),
              ])
            else
              Pressable(
                onTap: () => _goalSheet(context),
                child: Text('주 $goal회 목표 · 바꾸기', style: AppText.num(13, weight: FontWeight.w700, color: AppColors.sub)),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _ArcPainter extends CustomPainter {
  final double v;
  _ArcPainter(this.v);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 6);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()
      ..color = AppColors.surface2
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9);
    if (v > 0) {
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * v, false, Paint()
        ..color = AppColors.lime
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_ArcPainter o) => o.v != v;
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    return Card2(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(children: [
        const Text('📒', style: TextStyle(fontSize: 40)),
        const SizedBox(height: 10),
        const Text('아직 운동 기록이 없어요', style: AppText.h3),
        const SizedBox(height: 4),
        Text('운동을 끝내면 세트·무게·신기록이 자동으로 쌓이고\n다음엔 지난 기록을 보고 무게를 제안해 드려요',
            textAlign: TextAlign.center, style: AppText.caption.copyWith(height: 1.5)),
        const SizedBox(height: 16),
        PrimaryButton('운동하러 가기', icon: Icons.play_arrow_rounded, height: 48, gradient: AppGradients.lime, onTap: () => AppStore.tab.value = 0),
      ]),
    );
  }
}

// ─────────────────────────────────────────── 달력
class _MonthCalendar extends StatefulWidget {
  const _MonthCalendar();
  @override
  State<_MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<_MonthCalendar> {
  int _offset = 0; // 0 = 이번 달

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([History.I, CheckIns.I]), builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final now = DateTime.now();
    final month = DateTime(now.year, now.month - _offset, 1);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = month.weekday % 7; // 일요일 시작
    const wd = ['일', '월', '화', '수', '목', '금', '토'];
    final levels = History.I.levels(extra: CheckIns.I.list.map((c) => c.time));
    final byDay = <DateTime, List<WorkoutRecord>>{};
    for (final r in History.I.records) {
      byDay.putIfAbsent(History.day(r.start), () => []).add(r);
    }
    final count = levels.keys.where((d) => d.year == month.year && d.month == month.month).length;

    return Card2(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => setState(() => _offset++), icon: const Icon(Icons.chevron_left_rounded, color: AppColors.sub)),
          Expanded(
            child: Column(children: [
              Text('${month.year}년 ${month.month}월', style: AppText.h3),
              Text('$count일 운동', style: AppText.caption),
            ]),
          ),
          IconButton(
            onPressed: _offset == 0 ? null : () => setState(() => _offset--),
            icon: Icon(Icons.chevron_right_rounded, color: _offset == 0 ? AppColors.line : AppColors.sub),
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Center(
                child: Text(wd[i], style: AppText.caption.copyWith(fontWeight: FontWeight.w700, color: i == 0 ? AppColors.fire.withValues(alpha: 0.8) : AppColors.sub)),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: lead + days,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 6, crossAxisSpacing: 6),
          itemBuilder: (_, i) {
            if (i < lead) return const SizedBox();
            final d = i - lead + 1;
            final date = DateTime(month.year, month.month, d);
            final lv = levels[date] ?? 0;
            final future = date.isAfter(now);
            final today = History.day(now) == date;
            final on = lv > 0;
            final recs = byDay[date];
            return GestureDetector(
              onTap: recs == null ? null : () => recordSheet(context, recs.first),
              child: Container(
                decoration: BoxDecoration(
                  color: on ? AppColors.lime.withValues(alpha: 0.25 + lv * 0.18) : Colors.transparent,
                  shape: BoxShape.circle,
                  border: today ? Border.all(color: AppColors.text, width: 1.5) : null,
                ),
                alignment: Alignment.center,
                child: Text('$d', style: AppText.num(13, weight: FontWeight.w700, color: on ? Colors.black : (future ? AppColors.dim : AppColors.sub))),
              ),
            );
          },
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────── 주간 볼륨
/// 단일 시리즈 막대 → 범례 없음, 탭하면 그 주 값
class _WeeklyVolumeChart extends StatefulWidget {
  const _WeeklyVolumeChart();
  @override
  State<_WeeklyVolumeChart> createState() => _WeeklyVolumeChartState();
}

class _WeeklyVolumeChartState extends State<_WeeklyVolumeChart> {
  static const _weeks = 8;
  int _sel = _weeks - 1;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: History.I, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final data = History.I.weeklyVolume(_weeks, DateTime.now());
    final maxV = math.max(1.0, data.map((e) => e.$2).reduce(math.max));
    String label(int i) => '${data[i].$1.month}/${data[i].$1.day}';
    final v = data[_sel].$2;
    final prev = _sel > 0 ? data[_sel - 1].$2 : 0.0;
    final diff = prev <= 0 ? null : (v - prev) / prev * 100;
    return Card2(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_sel == _weeks - 1 ? '이번 주 (진행 중)' : '${label(_sel)} 주', style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(formatNum(v), style: AppText.num(30, weight: FontWeight.w900)),
          const SizedBox(width: 4),
          const Text('kg', style: AppText.caption),
          const SizedBox(width: 10),
          if (diff != null)
            Text('${diff >= 0 ? '▲' : '▼'} ${diff.abs().toStringAsFixed(0)}%',
                style: AppText.num(13, weight: FontWeight.w800, color: diff >= 0 ? AppColors.lime : AppColors.sub)),
        ]),
        const SizedBox(height: 18),
        SizedBox(
          height: 140,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < _weeks; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _sel = i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      width: 18,
                      height: math.max(3, 112 * data[i].$2 / maxV),
                      decoration: BoxDecoration(
                        color: i == _sel ? AppColors.lime : (data[i].$2 > 0 ? AppColors.surface3 : AppColors.surface2),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(label(i), style: AppText.num(10, weight: FontWeight.w600, color: i == _sel ? AppColors.text : AppColors.dim)),
                  ]),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────── 부위 비중
/// 2px 간격 누적 막대 + 이름·퍼센트 직접 표기
class _PartSplit extends StatelessWidget {
  const _PartSplit();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: History.I, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final m = History.I.setsByPart(28, DateTime.now());
    final total = m.values.fold(0, (a, b) => a + b);
    final data = [for (final p in BodyPart.values) if ((m[p] ?? 0) > 0) (p, m[p]!)];
    if (total == 0) {
      return const Card2(child: Text('최근 4주 기록이 없어요', style: AppText.caption));
    }
    // 주요 부위 중 가장 적게 한 곳 (세트 10개 이상 쌓였을 때만 조언)
    const main = [BodyPart.chest, BodyPart.back, BodyPart.legs, BodyPart.shoulders, BodyPart.arms];
    final weakest = main.reduce((a, b) => (m[a] ?? 0) <= (m[b] ?? 0) ? a : b);
    final weakPct = (m[weakest] ?? 0) / total;
    return Card2(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 14,
            child: Row(children: [
              for (var i = 0; i < data.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                Expanded(flex: data[i].$2, child: Container(color: data[i].$1.color)),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(runSpacing: 10, children: [
          for (final (p, n) in data)
            SizedBox(
              width: 104,
              child: Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 6),
                Text(p.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(width: 4),
                Text('${(n / total * 100).round()}%', style: AppText.num(13, weight: FontWeight.w700, color: AppColors.sub)),
              ]),
            ),
        ]),
        if (total >= 10 && weakPct < 0.1) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.tips_and_updates_rounded, size: 18, color: Color(0xFFFFC83D)),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${weakest.label} 비중이 ${(weakPct * 100).round()}%로 낮아요. 이번 주에 한 번 넣어볼까요?',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.4)),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

// ─────────────────────────────────────────── 최고 기록
class _BestLifts extends StatelessWidget {
  const _BestLifts();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: History.I, builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final h = History.I;
    // 종목별 최고 추정 1RM 상위 5개 (무게 종목)
    final best = <String, (String, double, double)>{};
    for (final r in h.records) {
      for (final e in r.exercises) {
        if (!e.weighted || e.maxKg <= 0) continue;
        final cur = best[e.exerciseId];
        if (cur == null || e.bestE1rm > cur.$2) best[e.exerciseId] = (e.name, e.bestE1rm, e.maxKg);
      }
    }
    final top = best.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    final recentPrs = [for (final r in h.records) for (final p in r.prs) (r.start, p)].take(3).toList();
    return Card2(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (top.isEmpty) const Text('무게를 기록한 종목이 아직 없어요', style: AppText.caption),
        for (final (name, e1, maxKg) in top.take(5))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text('최고 ${kgText(maxKg)}kg', style: AppText.num(12.5, weight: FontWeight.w600, color: AppColors.sub)),
              const SizedBox(width: 12),
              SizedBox(
                width: 86,
                child: Text('1RM ${kgText((e1 * 2).round() / 2)}', textAlign: TextAlign.right, style: AppText.num(14, weight: FontWeight.w900, color: AppColors.lime)),
              ),
            ]),
          ),
        if (recentPrs.isNotEmpty) ...[
          const Divider(height: 22, color: AppColors.line),
          for (final (t, p) in recentPrs)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                const Text('🏆', style: TextStyle(fontSize: 13)),
                const SizedBox(width: 6),
                Expanded(child: Text('${p.name} ${p.label} ${p.valueText}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                Text('${t.month}/${t.day}', style: AppText.num(12, weight: FontWeight.w600, color: AppColors.sub)),
              ]),
            ),
        ],
      ]),
    );
  }
}

// ─────────────────────────────────────────── 운동 목록 + 상세
class _RecordTile extends StatelessWidget {
  final WorkoutRecord r;
  const _RecordTile(this.r);

  static const _wd = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final parts = r.parts;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Card2(
        onTap: () => recordSheet(context, r),
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [parts.first.color, parts.last.color.withValues(alpha: 0.6)]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.fitness_center_rounded, color: Colors.black87, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(r.title, style: AppText.h3, overflow: TextOverflow.ellipsis)),
                if (r.prs.isNotEmpty) ...[const SizedBox(width: 6), Tag('PR ${r.prs.length}', color: AppColors.fire, icon: Icons.emoji_events_rounded)],
              ]),
              const SizedBox(height: 3),
              Text('${r.start.month}월 ${r.start.day}일 (${_wd[r.start.weekday - 1]}) · ${r.minutes}분 · ${r.sets}세트', style: AppText.caption),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(formatNum(r.volume), style: AppText.num(16, weight: FontWeight.w800)),
            const Text('kg', style: AppText.caption),
          ]),
        ]),
      ),
    );
  }
}

/// 운동 상세: 종목별 세트, 신기록, 삭제
Future<void> recordSheet(BuildContext context, WorkoutRecord r) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.94,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text(r.title, style: AppText.h1)),
            RoundIcon(Icons.delete_outline_rounded, size: 40, color: AppColors.fire, bg: AppColors.surface2, onTap: () async {
              final ok = await showDialog<bool>(
                context: ctx,
                builder: (d) => AlertDialog(
                  backgroundColor: AppColors.surface2,
                  title: const Text('기록 삭제', style: AppText.h2),
                  content: Text('이 운동 기록을 지울까요?', style: AppText.body.copyWith(color: AppColors.sub)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
                    TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('삭제', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800))),
                  ],
                ),
              );
              if (ok == true && ctx.mounted) {
                History.I.delete(r.id);
                Navigator.pop(ctx);
              }
            }),
          ]),
          const SizedBox(height: 4),
          Text(
            '${r.start.year}.${r.start.month}.${r.start.day} ${r.start.hour.toString().padLeft(2, '0')}:${r.start.minute.toString().padLeft(2, '0')} · ${r.minutes}분',
            style: AppText.body.copyWith(color: AppColors.sub),
          ),
          const SizedBox(height: 16),
          Row(children: [
            _mini('볼륨', '${formatNum(r.volume)}kg'),
            const SizedBox(width: 8),
            _mini('세트', '${r.sets}'),
            const SizedBox(width: 8),
            _mini('횟수', '${r.reps}'),
          ]),
          for (final e in r.exercises) ...[
            const SizedBox(height: 18),
            Row(children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: e.part.color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(child: Text(e.name, style: AppText.h3)),
              if (r.prs.any((p) => p.exerciseId == e.exerciseId)) const Tag('PR', color: AppColors.fire, icon: Icons.emoji_events_rounded),
            ]),
            const SizedBox(height: 8),
            for (var i = 0; i < e.sets.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  SizedBox(width: 28, child: Text('${i + 1}', style: AppText.num(13, color: AppColors.dim))),
                  Text(
                    e.weighted && e.sets[i].kg > 0 ? '${kgText(e.sets[i].kg)}kg × ${e.sets[i].reps}' : '${e.sets[i].reps}회',
                    style: AppText.num(15, weight: FontWeight.w700),
                  ),
                  const SizedBox(width: 8),
                  if (!e.sets[i].hitTarget) Text('목표 ${e.sets[i].target}', style: AppText.num(12, weight: FontWeight.w600, color: AppColors.sub)),
                ]),
              ),
          ],
        ],
      ),
    ),
  );
}

Widget _mini(String label, String v) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.caption),
          const SizedBox(height: 2),
          Text(v, style: AppText.num(17, weight: FontWeight.w900)),
        ]),
      ),
    );
