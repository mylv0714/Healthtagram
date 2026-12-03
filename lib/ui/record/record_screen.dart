import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/mock_data.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';

class RecordScreen extends StatelessWidget {
  const RecordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverAppBar(
          floating: true,
          toolbarHeight: 64,
          titleSpacing: 20,
          title: const Text('기록'),
          actions: [
            RoundIcon(Icons.monitor_weight_outlined, onTap: () => showSoon(context, '신체 기록')),
            const SizedBox(width: 16),
          ],
        ),
        SliverList.list(children: [
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _WeekHero()),
          const SectionHeader('12월'),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _MonthCalendar()),
          const SectionHeader('주간 볼륨'),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _WeeklyVolumeChart()),
          const SectionHeader('부위별 비중 · 최근 4주'),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _PartSplit()),
          SectionHeader('최근 운동', action: '전체보기', onAction: () => showSoon(context, '전체 기록')),
          for (final w in recentWorkouts) _RecentTile(w),
          const SizedBox(height: 120),
        ]),
      ],
    );
  }
}

class _WeekHero extends StatelessWidget {
  const _WeekHero();

  @override
  Widget build(BuildContext context) {
    const done = 3, goal = 5;
    return Card2(
      padding: const EdgeInsets.all(20),
      child: Row(children: [
        SizedBox(
          width: 96,
          height: 96,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(size: const Size(96, 96), painter: _ArcPainter(done / goal)),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text('$done', style: AppText.num(32, weight: FontWeight.w900)),
              Text('/ $goal일', style: AppText.caption.copyWith(fontSize: 11)),
            ]),
          ]),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('이번 주 목표까지 2일', style: AppText.h3),
            const SizedBox(height: 4),
            Text('이번 주 볼륨 24,300kg · 지난주의 59%', style: AppText.caption.copyWith(height: 1.4)),
            const SizedBox(height: 12),
            Row(children: [
              const Text('🔥', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 4),
              Text('23일 연속 주 3회+', style: AppText.num(13, weight: FontWeight.w800, color: AppColors.fire)),
            ]),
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
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * v, false, Paint()
      ..color = AppColors.lime
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_ArcPainter o) => o.v != v;
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar();

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, 1);
    final days = DateTime(now.year, now.month + 1, 0).day;
    final lead = first.weekday % 7; // 일요일 시작
    const wd = ['일', '월', '화', '수', '목', '금', '토'];
    // 이번 달 + 지난달 말 기록을 함께 보여주기 위해 한 달 전 데이터를 이번 달 날짜에 매핑
    int? level(int d) {
      final date = DateTime(now.year, now.month, d);
      if (date.isAfter(now)) return null;
      return activityHistory[date] ?? activityHistory[date.subtract(const Duration(days: 28))];
    }

    return Card2(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Column(children: [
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
            final lv = level(d);
            final today = d == now.day;
            final on = lv != null && lv > 0;
            return Container(
              decoration: BoxDecoration(
                color: on ? AppColors.lime.withValues(alpha: 0.25 + lv * 0.18) : Colors.transparent,
                shape: BoxShape.circle,
                border: today ? Border.all(color: AppColors.text, width: 1.5) : null,
              ),
              alignment: Alignment.center,
              child: Text('$d', style: AppText.num(13, weight: FontWeight.w700, color: on ? Colors.black : (DateTime(now.year, now.month, d).isAfter(now) ? AppColors.dim : AppColors.sub))),
            );
          },
        ),
      ]),
    );
  }
}

/// 주간 볼륨 막대 (단일 시리즈 → 범례 없음, 탭하면 값 툴팁)
class _WeeklyVolumeChart extends StatefulWidget {
  const _WeeklyVolumeChart();
  @override
  State<_WeeklyVolumeChart> createState() => _WeeklyVolumeChartState();
}

class _WeeklyVolumeChartState extends State<_WeeklyVolumeChart> {
  int _sel = weeklyVolumes.length - 1;

  @override
  Widget build(BuildContext context) {
    final maxV = weeklyVolumes.reduce(math.max);
    final now = DateTime.now();
    String label(int i) {
      final d = now.subtract(Duration(days: 7 * (weeklyVolumes.length - 1 - i) + now.weekday - 1));
      return '${d.month}/${d.day}';
    }

    final v = weeklyVolumes[_sel];
    final prev = _sel > 0 ? weeklyVolumes[_sel - 1] : null;
    final diff = prev == null ? null : (v - prev) / prev * 100;
    return Card2(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_sel == weeklyVolumes.length - 1 ? '이번 주 (진행 중)' : '${label(_sel)} 주', style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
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
            for (var i = 0; i < weeklyVolumes.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque, // 막대보다 넓은 터치 영역
                  onTap: () => setState(() => _sel = i),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      width: 18,
                      height: 112 * weeklyVolumes[i] / maxV,
                      decoration: BoxDecoration(
                        color: i == _sel ? AppColors.lime : AppColors.surface3,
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

/// 부위별 비중: 2px 간격 누적 막대 + 범례(이름·퍼센트 직접 표기)
class _PartSplit extends StatelessWidget {
  const _PartSplit();

  @override
  Widget build(BuildContext context) {
    const data = [(BodyPart.chest, 26), (BodyPart.back, 28), (BodyPart.legs, 24), (BodyPart.shoulders, 12), (BodyPart.arms, 10)];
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
          for (final (p, pct) in data)
            SizedBox(
              width: 104,
              child: Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: p.color, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 6),
                Text(p.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(width: 4),
                Text('$pct%', style: AppText.num(13, weight: FontWeight.w700, color: AppColors.sub)),
              ]),
            ),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(14)),
          child: const Row(children: [
            Icon(Icons.tips_and_updates_rounded, size: 18, color: Color(0xFFFFC83D)),
            SizedBox(width: 8),
            Expanded(child: Text('어깨 · 팔 비중이 낮아요. 이번 주에 한 번 더 넣어볼까요?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.4))),
          ]),
        ),
      ]),
    );
  }
}

class _RecentTile extends StatelessWidget {
  final RecentWorkout w;
  const _RecentTile(this.w);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Card2(
        onTap: () => showSoon(context, '운동 상세'),
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [w.parts.first.color, w.parts.last.color.withValues(alpha: 0.6)]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.fitness_center_rounded, color: Colors.black87, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(w.title, style: AppText.h3, overflow: TextOverflow.ellipsis)),
                if (w.pr) ...[const SizedBox(width: 6), const Tag('PR', color: AppColors.fire, icon: Icons.emoji_events_rounded)],
              ]),
              const SizedBox(height: 3),
              Text('${w.date} · ${w.minutes}분', style: AppText.caption),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(formatNum(w.volume), style: AppText.num(16, weight: FontWeight.w800)),
            const Text('kg', style: AppText.caption),
          ]),
        ]),
      ),
    );
  }
}
