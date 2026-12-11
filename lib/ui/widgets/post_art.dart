import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/body.dart';
import '../../models/checkin.dart';
import '../../models/social.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../record/report_art.dart';
import 'common.dart';

/// 운동 기록으로 자동 생성되는 "오운완 카드"
class WorkoutCardArt extends StatelessWidget {
  final WorkoutSummary w;
  final bool compact;
  const WorkoutCardArt(this.w, {super.key, this.compact = false});

  Color get _accent => w.parts.isEmpty ? AppColors.lime : w.parts.first.color;

  @override
  Widget build(BuildContext context) {
    final accent = _accent;
    final second = w.parts.length > 1 ? w.parts[1].color : AppColors.violet;
    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 3 : 24),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1D24), Color(0xFF0F1115)]),
        ),
        child: Stack(children: [
          Positioned(top: -90, right: -70, child: GlowBlob(accent, size: 300, opacity: 0.45)),
          Positioned(bottom: -120, left: -80, child: GlowBlob(second, size: 300, opacity: 0.28)),
          // 대각선 텍스처
          Positioned.fill(child: CustomPaint(painter: _StripePainter(accent.withValues(alpha: 0.05)))),
          compact ? _compact(accent) : _full(accent),
        ]),
      ),
    );
  }

  Widget _compact(Color accent) => Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.check_circle_rounded, color: accent, size: 16),
          const Spacer(),
          Text(formatNum(w.volume), style: AppText.num(20, weight: FontWeight.w900)),
          Text('kg · ${w.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppColors.sub, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _full(Color accent) {
    final d = w.date;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Tag('오운완', color: accent, icon: Icons.check_rounded, filled: true, fontSize: 12),
          const SizedBox(width: 8),
          Text('${d.month}.${d.day.toString().padLeft(2, '0')}', style: AppText.num(13, weight: FontWeight.w700, color: AppColors.sub)),
          const Spacer(),
          if (w.prs > 0) Tag('PR ${w.prs}', color: AppColors.fire, icon: Icons.emoji_events_rounded, fontSize: 12),
        ]),
        const SizedBox(height: 18),
        Text(w.title, style: AppText.h1.copyWith(fontSize: 30)),
        const Spacer(),
        Text('TOTAL VOLUME', style: AppText.label.copyWith(color: accent.withValues(alpha: 0.9))),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(formatNum(w.volume), style: AppText.num(64, weight: FontWeight.w900)),
          const SizedBox(width: 6),
          Text('kg', style: AppText.num(22, weight: FontWeight.w800, color: AppColors.sub)),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          _stat('${w.minutes}', '분'),
          _divider(),
          _stat('${w.sets}', '세트'),
          _divider(),
          Expanded(child: Wrap(spacing: 6, children: [for (final p in w.parts) PartTag(p)])),
        ]),
        const SizedBox(height: 16),
        Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
        const SizedBox(height: 12),
        for (final (name, best) in w.lines.take(4))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3.5),
            child: Row(children: [
              Container(width: 4, height: 4, decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
              const SizedBox(width: 10),
              Expanded(child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text))),
              Text(best, style: AppText.num(14, weight: FontWeight.w700, color: AppColors.sub)),
            ]),
          ),
      ]),
    );
  }

  Widget _stat(String v, String unit) => Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(v, style: AppText.num(20, weight: FontWeight.w800)),
        const SizedBox(width: 3),
        Text(unit, style: const TextStyle(fontSize: 12, color: AppColors.sub, fontWeight: FontWeight.w600)),
      ]);

  Widget _divider() => Container(margin: const EdgeInsets.symmetric(horizontal: 12), width: 1, height: 14, color: AppColors.line);
}

/// 몸 변화 카드 (비포·애프터). 사진이 없으면 숫자 카드로 그린다.
/// [before]/[after] 를 주면 URL 대신 그 이미지를 쓴다 (공유 전 미리보기).
class BodyShowArt extends StatelessWidget {
  final BodyShow b;
  final bool compact;
  final ImageProvider? before;
  final ImageProvider? after;
  const BodyShowArt(this.b, {super.key, this.compact = false, this.before, this.after});

  ImageProvider? get _before => before ?? (b.beforeUrl == null ? null : NetworkImage(b.beforeUrl!));
  ImageProvider? get _after => after ?? (b.afterUrl == null ? null : NetworkImage(b.afterUrl!));

  String get _span => b.days < 14 ? '${b.days}일' : '${b.weeks}주';

  static String _delta(double d) => '${d > 0 ? '+' : d < 0 ? '−' : '±'}${d.abs().toStringAsFixed(1)}';

  @override
  Widget build(BuildContext context) {
    final photos = _before != null && _after != null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 3 : 24),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B1F4A), Color(0xFF131019), Color(0xFF3A1A2A)]),
        ),
        child: compact
            ? (photos ? Image(image: _after!, fit: BoxFit.cover) : const Center(child: Icon(Icons.accessibility_new_rounded, size: 54, color: Colors.white24)))
            : Stack(children: [
                if (photos)
                  Row(children: [
                    Expanded(child: Image(image: _before!, fit: BoxFit.cover, height: double.infinity, errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.surface2))),
                    Container(width: 2, color: Colors.black),
                    Expanded(child: Image(image: _after!, fit: BoxFit.cover, height: double.infinity, errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.surface2))),
                  ])
                else ...[
                  Positioned(top: -60, left: -40, child: GlowBlob(AppColors.violet, size: 280, opacity: 0.5)),
                  Positioned(bottom: -80, right: -60, child: GlowBlob(AppColors.pink, size: 280, opacity: 0.4)),
                  Positioned.fill(bottom: 90, child: _hero()),
                ],
                Positioned(
                  top: 14,
                  left: 0,
                  right: 0,
                  child: Center(child: Tag('$_span의 변화', color: AppColors.violet, icon: Icons.trending_down_rounded, filled: true, fontSize: 12)),
                ),
                // 날짜는 얼굴을 가리지 않게 아래쪽, 수치 바로 위에
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (photos) ...[
                      Row(children: [
                        Expanded(child: Center(child: _date('${b.from.month}/${b.from.day}'))),
                        Expanded(child: Center(child: _date('${b.to.month}/${b.to.day}'))),
                      ]),
                      const SizedBox(height: 8),
                    ],
                    _stats(),
                  ]),
                ),
              ]),
      ),
    );
  }

  Widget _date(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(100)),
        child: Text(label, style: AppText.num(12, weight: FontWeight.w800, color: Colors.white)),
      );

  /// 사진 없이 숫자만 자랑할 때: 체중 변화를 크게
  Widget _hero() {
    final d = b.weightDelta ?? b.fatDelta;
    final unit = b.weightDelta != null ? 'kg' : '%p';
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.accessibility_new_rounded, size: 64, color: Colors.white24),
        const SizedBox(height: 6),
        if (d != null)
          Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(_delta(d), style: AppText.num(64, weight: FontWeight.w900, color: Colors.white)),
            Text(unit, style: AppText.num(20, weight: FontWeight.w800, color: Colors.white70)),
          ]),
        Text(b.weightDelta != null ? '체중' : '체지방', style: AppText.label.copyWith(color: Colors.white70)),
      ]),
    );
  }

  Widget _stats() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white10)),
        child: Row(children: [
          Expanded(child: _metric('체중', b.weightFrom, b.weightTo, 'kg')),
          Container(width: 1, height: 34, color: Colors.white12),
          Expanded(child: _metric('체지방', b.fatFrom, b.fatTo, '%')),
        ]),
      );

  Widget _metric(String label, double? from, double? to, String unit) {
    final has = to != null;
    final delta = from != null && to != null ? to - from : null;
    return Column(children: [
      Text(label, style: AppText.caption),
      const SizedBox(height: 4),
      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(has ? to.toStringAsFixed(1) : '-', style: AppText.num(21, weight: FontWeight.w900)),
        if (has) Text(unit, style: const TextStyle(fontSize: 12, color: AppColors.sub)),
      ]),
      if (delta != null) Text('${_delta(delta)}${unit == '%' ? '%p' : unit}', style: AppText.num(12, weight: FontWeight.w800, color: delta <= 0 ? AppColors.lime : AppColors.fire)),
    ]);
  }
}

class _StripePainter extends CustomPainter {
  final Color color;
  _StripePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += 14) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_StripePainter old) => old.color != color;
}

/// 게시물 미디어 (타입에 따라 아트 선택)
class PostMedia extends StatelessWidget {
  final Post post;
  final bool compact;
  const PostMedia(this.post, {super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    if (post.workout != null) return WorkoutCardArt(post.workout!, compact: compact);
    if (post.body != null) return BodyShowArt(post.body!, compact: compact);
    if (post.checkIn != null) return CheckInArt(post.checkIn!, compact: compact);
    if (post.report != null) return WeekReportArt(post.report!, compact: compact);
    return Container(color: AppColors.surface2);
  }
}

/// 출석 인증 카드. 사진 인증이면 사진 위에, 아니면 디자인 카드 위에 도장을 찍는다.
class CheckInArt extends StatelessWidget {
  final CheckIn c;
  final bool compact;
  const CheckInArt(this.c, {super.key, this.compact = false});

  static const _wd = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final color = c.method.color;
    final local = c.photoPath != null && File(c.photoPath!).existsSync() ? File(c.photoPath!) : null;
    final ImageProvider? photo = local != null
        ? ResizeImage(FileImage(local), width: compact ? 300 : 1080)
        : (c.photoUrl != null ? ResizeImage(NetworkImage(c.photoUrl!), width: compact ? 300 : 1080) : null);
    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 3 : 24),
      child: Stack(fit: StackFit.expand, children: [
        if (photo != null) ...[
          Image(
            image: photo,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.surface2),
            loadingBuilder: (_, child, p) => p == null ? child : const ColoredBox(color: AppColors.surface2),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.35, 1],
                colors: [Color(0x55000000), Color(0x00000000), Color(0xE6000000)],
              ),
            ),
          ),
        ] else ...[
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1D24), Color(0xFF0F1115)]),
            ),
          ),
          Positioned(top: -100, left: -60, child: GlowBlob(color, size: 320, opacity: 0.4)),
          Positioned(bottom: -140, right: -90, child: GlowBlob(AppColors.lime, size: 300, opacity: 0.2)),
          Positioned.fill(child: CustomPaint(painter: _StripePainter(color.withValues(alpha: 0.05)))),
        ],
        // 4:5 기준 디자인 크기로 그린 뒤 실제 크기에 맞춰 축소/확대
        compact ? _compact(color) : FittedBox(child: SizedBox(width: 340, height: 425, child: _full(color, photo != null))),
      ]),
    );
  }

  Widget _compact(Color color) => Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.verified_rounded, color: color, size: 16),
          const Spacer(),
          Text(c.timeText, style: AppText.num(20, weight: FontWeight.w900)),
          Text('출석 · ${c.gym}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: AppColors.sub, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _full(Color color, bool hasPhoto) {
    final d = c.time;
    final dim = hasPhoto ? Colors.white70 : AppColors.sub;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Tag('출석 인증', color: color, icon: Icons.verified_rounded, filled: true, fontSize: 12),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text('${d.month}.${d.day.toString().padLeft(2, '0')} (${_wd[d.weekday - 1]})', style: AppText.num(13, weight: FontWeight.w700, color: dim)),
          ),
          const Spacer(),
          CheckInStamp(color: color, size: hasPhoto ? 92 : 112),
        ]),
        const Spacer(),
        Text('CHECK-IN', style: AppText.label.copyWith(color: color, letterSpacing: 2)),
        const SizedBox(height: 2),
        Text(c.timeText, style: AppText.num(hasPhoto ? 64 : 84, weight: FontWeight.w900, height: 1.0)),
        const SizedBox(height: 8),
        Row(children: [
          Icon(Icons.place_rounded, size: 18, color: color),
          const SizedBox(width: 4),
          Flexible(child: Text(c.gym, style: AppText.h2.copyWith(fontSize: 19), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 16),
        Container(height: 1, color: Colors.white.withValues(alpha: 0.1)),
        const SizedBox(height: 14),
        Row(children: [
          const Text('🔥', style: TextStyle(fontSize: 17)),
          const SizedBox(width: 4),
          Text('${c.streak}일 연속', style: AppText.num(16, weight: FontWeight.w900, color: AppColors.fire)),
          const Spacer(),
          Icon(c.method.icon, size: 15, color: dim),
          const SizedBox(width: 4),
          Text(
            c.method == CheckInMethod.gps && c.distanceM != null ? 'GPS · 헬스장 ${c.distanceM}m' : c.method.label,
            style: AppText.num(12.5, weight: FontWeight.w700, color: dim),
          ),
        ]),
      ]),
    );
  }
}

/// 원형 "출석" 도장. 테두리를 따라 문구가 돈다.
class CheckInStamp extends StatelessWidget {
  final Color color;
  final double size;
  const CheckInStamp({super.key, required this.color, this.size = 112});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.18,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StampPainter(color),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.check_rounded, color: color, size: size * 0.2),
              Text('출석', style: TextStyle(fontSize: size * 0.19, fontWeight: FontWeight.w900, color: color, height: 1.05, letterSpacing: -0.5)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _StampPainter extends CustomPainter {
  final Color color;
  _StampPainter(this.color);

  static const _text = 'HEALTHTAGRAM · CHECK-IN · ';

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    final band = size.shortestSide * 0.13;
    canvas.drawCircle(c, r - band - 2, Paint()..color = color.withValues(alpha: 0.1));
    final ring = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(c, r, ring..strokeWidth = 2.4);
    canvas.drawCircle(c, r - band - 2, ring..strokeWidth = 1.2);

    final fs = size.shortestSide * 0.085;
    final chars = _text.characters.toList();
    final step = 2 * math.pi / chars.length;
    for (var i = 0; i < chars.length; i++) {
      final tp = TextPainter(
        text: TextSpan(text: chars[i], style: TextStyle(fontSize: fs, fontWeight: FontWeight.w800, color: color, fontFamily: 'Pretendard')),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(i * step);
      canvas.translate(0, -(r - band / 2 - 1));
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_StampPainter old) => old.color != color;
}
