import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 단일 시리즈 추이 그래프 (체중 또는 체지방).
/// 2px 선 + 마지막 점 강조, 옅은 가로 격자 3줄, 탭/드래그로 그날 값 보기.
class TrendChart extends StatefulWidget {
  final List<(DateTime, double)> data;
  final Color color;
  final String unit;
  final double height;
  const TrendChart({super.key, required this.data, required this.color, required this.unit, this.height = 170});

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  int? _sel;

  String _v(double v) => v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    if (d.length < 2) {
      return SizedBox(
        height: widget.height * 0.6,
        child: Center(child: Text(d.isEmpty ? '기록이 쌓이면 그래프가 그려져요' : '두 번 이상 기록하면 변화가 보여요', style: AppText.caption)),
      );
    }
    final sel = _sel ?? d.length - 1;
    final (date, value) = d[sel];
    final first = d.first.$2;
    final diff = value - first;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text(_v(value), style: AppText.num(28, weight: FontWeight.w900)),
        Text(' ${widget.unit}', style: AppText.caption),
        const SizedBox(width: 10),
        if (sel > 0)
          Text('${diff >= 0 ? '+' : ''}${_v(diff)} (첫 기록 대비)',
              style: AppText.num(12.5, weight: FontWeight.w700, color: diff <= 0 ? AppColors.lime : AppColors.fire)),
        const Spacer(),
        Text('${date.month}/${date.day}', style: AppText.num(12, weight: FontWeight.w700, color: AppColors.sub)),
      ]),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, box) {
        // 날짜 비율로 놓인 점 중 손가락에 가장 가까운 점
        void pick(Offset p) {
          final xs = _TrendPainter.xs(d, box.maxWidth);
          var i = 0;
          for (var k = 1; k < xs.length; k++) {
            if ((xs[k] - p.dx).abs() < (xs[i] - p.dx).abs()) i = k;
          }
          if (i != _sel) setState(() => _sel = i);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (e) => pick(e.localPosition),
          onHorizontalDragUpdate: (e) => pick(e.localPosition),
          child: SizedBox(
            width: box.maxWidth,
            height: widget.height,
            child: CustomPaint(painter: _TrendPainter(d, widget.color, sel)),
          ),
        );
      }),
      const SizedBox(height: 6),
      Row(children: [
        Text('${d.first.$1.month}/${d.first.$1.day}', style: AppText.num(10.5, weight: FontWeight.w600, color: AppColors.dim)),
        const Spacer(),
        Text('${d.last.$1.month}/${d.last.$1.day}', style: AppText.num(10.5, weight: FontWeight.w600, color: AppColors.dim)),
      ]),
    ]);
  }
}

class _TrendPainter extends CustomPainter {
  final List<(DateTime, double)> d;
  final Color color;
  final int sel;
  _TrendPainter(this.d, this.color, this.sel);

  static const padX = 8.0;

  /// 가로 위치는 날짜 간격에 비례 (띄엄띄엄 잰 날도 실제 기간대로 보이게)
  static List<double> xs(List<(DateTime, double)> d, double width) {
    final t0 = d.first.$1.millisecondsSinceEpoch.toDouble();
    final span = (d.last.$1.millisecondsSinceEpoch - t0).toDouble();
    return [
      for (var i = 0; i < d.length; i++)
        span <= 0 ? padX + (width - 2 * padX) * i / math.max(1, d.length - 1) : padX + (width - 2 * padX) * (d[i].$1.millisecondsSinceEpoch - t0) / span,
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    var lo = d.map((e) => e.$2).reduce(math.min);
    var hi = d.map((e) => e.$2).reduce(math.max);
    final pad = math.max(0.5, (hi - lo) * 0.25);
    lo -= pad;
    hi += pad;
    const top = 6.0, bottom = 6.0;
    final h = size.height - top - bottom;
    final x = xs(d, size.width);
    Offset pt(int i) => Offset(x[i], top + h * (1 - (d[i].$2 - lo) / (hi - lo)));

    // 옅은 가로 격자 + 값 라벨
    final grid = Paint()
      ..color = AppColors.line.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    for (var g = 0; g < 3; g++) {
      final y = top + h * g / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      final v = hi - (hi - lo) * g / 2;
      final tp = TextPainter(
        text: TextSpan(text: v.toStringAsFixed(1), style: AppText.num(9.5, weight: FontWeight.w600, color: AppColors.dim)),
        textDirection: TextDirection.ltr,
      )..layout();
      // 왼쪽 안쪽에 둬서 선택 점·날짜와 겹치지 않게 (맨 아래 줄은 선 위에)
      tp.paint(canvas, Offset(0, g == 2 ? y - tp.height - 2 : y + 2));
    }

    // 면 채움 (아주 옅게) + 선
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < d.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    final fill = Path.from(path)
      ..lineTo(pt(d.length - 1).dx, size.height)
      ..lineTo(pt(0).dx, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)])
            .createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );

    // 선택한 점: 세로 안내선 + 8px 점(바탕색 테두리)
    final p = pt(sel);
    canvas.drawLine(Offset(p.dx, top), Offset(p.dx, size.height), Paint()
      ..color = AppColors.sub.withValues(alpha: 0.35)
      ..strokeWidth = 1);
    canvas.drawCircle(p, 6, Paint()..color = AppColors.surface);
    canvas.drawCircle(p, 4.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrendPainter o) => o.d != d || o.sel != sel || o.color != color;
}
