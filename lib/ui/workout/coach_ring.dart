import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 운동 진행 링.
/// - 바깥 링: 목표 횟수만큼 분절된 세그먼트 (완료 = 라임)
/// - 안쪽 링: 현재 템포 구간 진행률 / 휴식 남은 시간
class CoachRingPainter extends CustomPainter {
  final int segments;
  final double filled; // 완료한 세그먼트 수 (소수 = 진행 중)
  final Color fillColor;
  final double innerProgress; // 0..1
  final Color innerColor;
  final double glow; // 0..1 펄스

  CoachRingPainter({
    required this.segments,
    required this.filled,
    required this.fillColor,
    required this.innerProgress,
    required this.innerColor,
    this.glow = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 14;
    const stroke = 16.0;
    const start = -math.pi / 2;

    // 바깥 배경 글로우
    if (glow > 0) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = fillColor.withValues(alpha: 0.18 * glow)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke + 26
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
      );
    }

    final track = Paint()
      ..color = AppColors.surface2
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = fillColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final fillGlow = Paint()
      ..color = fillColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

    final rect = Rect.fromCircle(center: c, radius: r);
    if (segments <= 0 || segments > 40) {
      // 연속 링
      canvas.drawArc(rect, 0, math.pi * 2, false, track);
      final sweep = math.pi * 2 * (segments <= 0 ? filled : (filled / segments)).clamp(0.0, 1.0);
      if (sweep > math.pi * 2 - 0.02) {
        // 꽉 찬 링: 둥근 끝이 겹쳐 생기는 홈 방지
        canvas.drawCircle(c, r, fillGlow..strokeCap = StrokeCap.butt);
        canvas.drawCircle(c, r, fill..strokeCap = StrokeCap.butt);
      } else if (sweep > 0.001) {
        canvas.drawArc(rect, start, sweep, false, fillGlow);
        canvas.drawArc(rect, start, sweep, false, fill);
      }
    } else {
      final gap = segments == 1 ? 0.0 : math.min(0.22, (math.pi * 2 / segments) * 0.32);
      final seg = (math.pi * 2 - gap * segments) / segments;
      for (var i = 0; i < segments; i++) {
        final a = start + i * (seg + gap) + gap / 2;
        canvas.drawArc(rect, a, seg, false, track);
        final f = (filled - i).clamp(0.0, 1.0);
        if (f > 0) {
          canvas.drawArc(rect, a, seg * f, false, fillGlow);
          canvas.drawArc(rect, a, seg * f, false, fill);
        }
      }
    }

    // 안쪽 링
    final ir = r - 30;
    final irect = Rect.fromCircle(center: c, radius: ir);
    canvas.drawArc(
      irect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = AppColors.surface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    if (innerProgress > 0) {
      canvas.drawArc(
        irect,
        start,
        math.pi * 2 * innerProgress.clamp(0, 1),
        false,
        Paint()
          ..color = innerColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(CoachRingPainter o) =>
      o.segments != segments ||
      o.filled != filled ||
      o.fillColor != fillColor ||
      o.innerProgress != innerProgress ||
      o.innerColor != innerColor ||
      o.glow != glow;
}
