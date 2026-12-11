import 'package:flutter/material.dart';

import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';

/// 여유 횟수 고르기: 한계 / 1~2개 / 3개 이상
class ReservePicker extends StatelessWidget {
  final Reserve? value;
  final ValueChanged<Reserve> onPick;
  const ReservePicker({super.key, this.value, required this.onPick});

  static const _colors = {Reserve.limit: AppColors.fire, Reserve.some: AppColors.lime, Reserve.plenty: AppColors.sky};

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (final r in Reserve.values) ...[
        Expanded(
          child: Pressable(
            onTap: () => onPick(r),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: value == r ? _colors[r]!.withValues(alpha: 0.18) : AppColors.surface2,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: value == r ? _colors[r]! : Colors.transparent, width: 1.4),
              ),
              child: Text(r.label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: value == r ? _colors[r] : AppColors.text)),
            ),
          ),
        ),
        if (r != Reserve.plenty) const SizedBox(width: 8),
      ],
    ]);
  }
}
