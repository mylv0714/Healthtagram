import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../data/checkins.dart';
import '../../models/checkin.dart';
import '../../models/social.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/post_art.dart';

class SummaryScreen extends StatefulWidget {
  final WorkoutSession session;
  const SummaryScreen({super.key, required this.session});

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  final _caption = TextEditingController(text: '오늘도 오운완 💪');

  /// 운동 기록 기반 자동 출석 (오늘 이미 인증했으면 기존 기록)
  late final CheckIn? _checkIn = (widget.session.elapsed.inMinutes >= 10 || widget.session.doneSets >= 3)
      ? CheckIns.I.add(method: CheckInMethod.workout, gymName: CheckIns.I.gym?.name ?? '헬스장')
      : CheckIns.I.today;

  @override
  void dispose() {
    _confetti.dispose();
    _caption.dispose();
    super.dispose();
  }

  void _done({required bool share}) {
    final s = widget.session;
    if (share) AppStore.share(s, _caption.text.trim());
    AppStore.endWorkout();
    if (share) AppStore.tab.value = 2; // 피드
    Navigator.of(context).popUntil((r) => r.isFirst);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(share ? '오운완이 피드에 올라갔어요 🔥' : '수고했어요! 오늘 운동 끝 💪')));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final summary = WorkoutSummary.fromSession(s);
    return Scaffold(
      body: Stack(children: [
        Positioned(top: -200, left: -100, right: -100, child: Center(child: GlowBlob(AppColors.lime, size: 560, opacity: 0.14))),
        SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(children: [
                const Spacer(),
                RoundIcon(Icons.close_rounded, onTap: () => _done(share: false)),
              ]),
              const SizedBox(height: 4),
              const Text('🏆', style: TextStyle(fontSize: 44)),
              const SizedBox(height: 8),
              const Text('오늘도 해냈어요!', style: AppText.h1),
              const SizedBox(height: 6),
              Text('${formatDuration(s.elapsed)} 동안 ${s.totalReps}회를 들어 올렸어요', style: AppText.body.copyWith(color: AppColors.sub)),
              const SizedBox(height: 20),
              Row(children: [
                _Stat('볼륨', formatNum(s.volume), 'kg', AppColors.lime),
                const SizedBox(width: 10),
                _Stat('세트', '${s.doneSets}', '세트', AppColors.sky),
                const SizedBox(width: 10),
                _Stat('시간', '${summary.minutes}', '분', AppColors.fire),
              ]),
              if (_checkIn case final ci?) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: AppColors.lime.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.lime.withValues(alpha: 0.3)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.verified_rounded, color: AppColors.lime, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        ci.method == CheckInMethod.workout ? '운동 기록으로 오늘 출석 인증됨' : '오늘 ${ci.timeText}에 이미 출석했어요',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                    Text('🔥 ${ci.streak}일째', style: AppText.num(13, weight: FontWeight.w800, color: AppColors.fire)),
                  ]),
                ),
              ],
              const SizedBox(height: 24),
              Row(children: [
                const Text('오운완 카드', style: AppText.h2),
                const SizedBox(width: 8),
                Tag('자동 생성', color: AppColors.lime, icon: Icons.auto_awesome_rounded),
              ]),
              const SizedBox(height: 12),
              AspectRatio(aspectRatio: 4 / 5, child: WorkoutCardArt(summary)),
              const SizedBox(height: 16),
              TextField(
                controller: _caption,
                maxLines: 3,
                minLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: '한마디 남기기',
                  filled: true,
                  fillColor: AppColors.surface,
                  prefixIcon: const Icon(Icons.edit_note_rounded, color: AppColors.sub),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 20),
              PrimaryButton('피드에 오운완 공유', icon: Icons.send_rounded, gradient: AppGradients.lime, onTap: () => _done(share: true)),
              const SizedBox(height: 10),
              PrimaryButton('공유 없이 완료', outlined: true, color: AppColors.sub, onTap: () => _done(share: false)),
            ],
          ),
        ),
        IgnorePointer(child: AnimatedBuilder(animation: _confetti, builder: (_, _) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_confetti.value)))),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value, unit;
  final Color color;
  const _Stat(this.label, this.value, this.unit, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Card2(
          padding: const EdgeInsets.all(14),
          radius: 20,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppText.caption.copyWith(color: color, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(value, style: AppText.num(24, weight: FontWeight.w900)),
                const SizedBox(width: 3),
                Text(unit, style: AppText.caption),
              ]),
            ),
          ]),
        ),
      );
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  _ConfettiPainter(this.t);

  static final _rand = math.Random(7);
  static final _pieces = List.generate(70, (i) => (_rand.nextDouble(), _rand.nextDouble() * 0.5, _rand.nextDouble(), i % 5));
  static const _colors = [AppColors.lime, AppColors.fire, AppColors.sky, AppColors.violet, AppColors.pink];

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final fade = t < 0.75 ? 1.0 : (1 - (t - 0.75) / 0.25);
    for (final (x, delay, spin, ci) in _pieces) {
      final lt = ((t - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (lt <= 0) continue;
      final px = x * size.width + math.sin(lt * 8 + spin * 6) * 24;
      final py = -20 + lt * (size.height * 0.9);
      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(lt * 10 * (spin - 0.5));
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-4, -7, 8, 14), const Radius.circular(2)),
        Paint()..color = _colors[ci].withValues(alpha: fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}
