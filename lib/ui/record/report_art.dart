import 'package:flutter/material.dart';

import '../../models/report.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';

/// 주간 리포트 카드 (4:5). 피드·공유 미리보기·리포트 화면에서 같이 쓴다.
class WeekReportArt extends StatelessWidget {
  final WeekReport r;
  final bool compact;
  const WeekReportArt(this.r, {super.key, this.compact = false});

  static String _kg(double v) => v >= 10000 ? '${(v / 1000).toStringAsFixed(1)}t' : '${v.round()}kg';
  static String _signed(double v, {int digits = 1}) => '${v > 0 ? '+' : v < 0 ? '−' : '±'}${v.abs().toStringAsFixed(digits)}';

  @override
  Widget build(BuildContext context) {
    final ratio = r.goal <= 0 ? 0.0 : (r.workouts / r.goal).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 3 : 24),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0F2A2E), Color(0xFF101318), Color(0xFF1E1A3A)]),
        ),
        child: Stack(children: [
          Positioned(top: -70, right: -50, child: GlowBlob(AppColors.sky, size: 260, opacity: 0.35)),
          Positioned(bottom: -90, left: -60, child: GlowBlob(AppColors.lime, size: 260, opacity: 0.22)),
          if (compact)
            Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${r.workouts}/${r.goal}', style: AppText.num(30, weight: FontWeight.w900)),
                Text(r.title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white70)),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Tag('주간 리포트', color: AppColors.sky, icon: Icons.insights_rounded, filled: true, fontSize: 12),
                  const Spacer(),
                  Text(r.range, style: AppText.num(13, weight: FontWeight.w700, color: AppColors.sub)),
                ]),
                const SizedBox(height: 14),
                Text(r.title, style: AppText.h1.copyWith(fontSize: 26)),
                const Spacer(),
                // 운동 횟수 / 목표
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text('${r.workouts}', style: AppText.num(72, weight: FontWeight.w900, color: r.goalMet ? AppColors.lime : AppColors.text)),
                  Text(' / ${r.goal}회 운동', style: AppText.num(18, weight: FontWeight.w800, color: AppColors.sub)),
                  const Spacer(),
                  if (r.goalMet) const Text('목표 달성 🎯', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppColors.lime)),
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: Colors.white12,
                    valueColor: const AlwaysStoppedAnimation(AppColors.lime),
                  ),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  _stat('볼륨', _kg(r.volume), r.volumeChange == null ? null : '${_signed(r.volumeChange! * 100, digits: 0)}%', (r.volumeChange ?? 0) >= 0),
                  _stat('세트', '${r.sets}', null, true),
                  _stat('신기록', '${r.prs}', null, true),
                  if (r.weightDelta != null)
                    _stat('체중', '${_signed(r.weightDelta!)}kg', null, r.weightDelta! <= 0)
                  else
                    _stat('출석', '${r.checkins}일', null, true),
                ]),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white10)),
                  child: Row(children: [
                    const Text('⚡', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(r.coachLine, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, height: 1.35))),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _stat(String label, String value, String? delta, bool good) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.caption.copyWith(fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: AppText.num(19, weight: FontWeight.w900))),
          if (delta != null) Text(delta, style: AppText.num(11.5, weight: FontWeight.w800, color: good ? AppColors.lime : AppColors.fire)),
        ]),
      );
}
