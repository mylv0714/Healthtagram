import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/app_store.dart';
import '../../data/checkins.dart';
import '../../data/community.dart';
import '../../data/history.dart';
import '../auth/auth_screen.dart';
import '../../models/history.dart';
import '../../models/checkin.dart';
import '../../models/social.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import 'reserve_picker.dart';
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
  CheckIn? _checkIn;

  /// 운동 기록 (요약 화면이 뜨면 바로 저장되므로 공유 없이 닫아도 남는다)
  WorkoutRecord? _record;

  @override
  void initState() {
    super.initState();
    // 저장소 변경 알림이 빌드 도중에 나가지 않도록 첫 프레임 뒤에 저장
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final s = widget.session;
      setState(() => _record = History.I.save(s));
      CheckIn? ci = CheckIns.I.today;
      if (s.elapsed.inMinutes >= 10 || s.doneSets >= 3) {
        try {
          ci = await CheckIns.I.add(method: CheckInMethod.workout, gymName: CheckIns.I.gym?.name ?? '헬스장');
        } on CheckInError {
          ci = CheckIns.I.today;
        }
      }
      if (mounted) setState(() => _checkIn = ci);
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    _caption.dispose();
    super.dispose();
  }

  /// 함께 올릴 크루 (기본: 첫 번째 내 크루)
  late final Set<String> _crews = {if (Community.I.myCrews.isNotEmpty) Community.I.myCrews.first.id};
  bool _sharing = false;

  Future<void> _done({required bool share}) async {
    final s = widget.session;
    _record ??= History.I.save(s);
    if (share) {
      if (!await AuthScreen.ensure(context)) return;
      if (!mounted) return;
      setState(() => _sharing = true);
      final err = await AppStore.share(s, _caption.text.trim(), crewIds: _crews.toList());
      if (!mounted) return;
      setState(() => _sharing = false);
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
        return;
      }
    }
    if (!mounted) return;
    AppStore.endWorkout();
    if (share) AppStore.tab.value = 2; // 피드
    Navigator.of(context).popUntil((r) => r.isFirst);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(share ? '오운완이 피드에 올라갔어요 🔥' : '수고했어요! 오늘 운동 끝 💪')));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final summary = WorkoutSummary.fromSession(s, prs: _record?.prs.length ?? 0);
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
              if (_record case final rec? when rec.prs.isNotEmpty) ...[
                const SizedBox(height: 10),
                _PrCard(rec.prs),
              ],
              if (_record case final rec? when History.I.autoProgress) ...[
                const SizedBox(height: 10),
                _ReserveCard(rec, onChanged: () => setState(() => _record = History.I.byId(rec.id))),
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
              if (Community.I.myCrews.isNotEmpty) ...[
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final cr in Community.I.myCrews)
                    Pressable(
                      onTap: () => setState(() => _crews.contains(cr.id) ? _crews.remove(cr.id) : _crews.add(cr.id)),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: _crews.contains(cr.id) ? AppColors.lime.withValues(alpha: 0.14) : AppColors.surface,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: _crews.contains(cr.id) ? AppColors.lime : Colors.transparent),
                        ),
                        child: Text('${cr.emblem} ${cr.name}',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _crews.contains(cr.id) ? AppColors.lime : AppColors.sub)),
                      ),
                    ),
                ]),
                const SizedBox(height: 16),
              ],
              PrimaryButton(
                _sharing ? '올리는 중…' : '피드에 오운완 공유',
                icon: Icons.send_rounded,
                gradient: AppGradients.lime,
                onTap: _sharing ? null : () => _done(share: true),
              ),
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

/// 이번 운동에서 갱신한 개인 최고 기록
class _PrCard extends StatelessWidget {
  final List<PrHit> prs;
  const _PrCard(this.prs);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.fire.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.fire.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('🏆', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 6),
          Text('신기록 ${prs.length}개', style: AppText.h3.copyWith(color: AppColors.fire)),
        ]),
        const SizedBox(height: 8),
        for (final p in prs)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text(p.label, style: AppText.caption),
              const SizedBox(width: 8),
              Text(p.valueText, style: AppText.num(15, weight: FontWeight.w900, color: AppColors.fire)),
              const SizedBox(width: 6),
              Text('(이전 ${p.previousText})',
                  style: AppText.num(12, weight: FontWeight.w600, color: AppColors.sub)),
            ]),
          ),
      ]),
    );
  }
}

/// 종목별 마지막 세트 여유 → 다음 무게 판단. 운동 중 답한 값은 미리 골라져 있다.
class _ReserveCard extends StatelessWidget {
  final WorkoutRecord rec;
  final VoidCallback onChanged;
  const _ReserveCard(this.rec, {required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('마지막 세트, 몇 개 더 할 수 있었어요?', style: AppText.h3),
        const SizedBox(height: 2),
        const Text('다음 무게를 정할 때 반영돼요', style: AppText.caption),
        for (final e in rec.exercises) ...[
          const SizedBox(height: 12),
          Text(e.name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.sub)),
          const SizedBox(height: 6),
          ReservePicker(
            value: e.reserve,
            onPick: (r) {
              History.I.setReserve(rec.id, e.exerciseId, r);
              onChanged();
            },
          ),
        ],
      ]),
    );
  }
}
