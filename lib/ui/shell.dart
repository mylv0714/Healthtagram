import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../coach/korean_count.dart';
import '../coach/voice_coach.dart';
import '../data/app_store.dart';
import '../theme/app_theme.dart';
import 'crew/crew_screen.dart';
import 'feed/feed_screen.dart';
import 'profile/profile_screen.dart';
import 'record/record_screen.dart';
import 'widgets/common.dart';
import 'workout/workout_screen.dart';
import 'workout/workout_home_screen.dart';

/// 하단 5탭: [운동] / 기록 / 피드 / 크루 / 프로필 — 운동이 메인
class Shell extends StatelessWidget {
  const Shell({super.key});

  static const _pages = [WorkoutHomeScreen(), RecordScreen(), FeedScreen(), CrewScreen(), ProfileScreen()];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppStore.tab,
      builder: (context, tab, _) => Scaffold(
        extendBody: true,
        body: SafeArea(bottom: false, child: IndexedStack(index: tab, children: _pages)),
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          // 운동 탭에서는 큰 카드로 보여주므로 미니 플레이어 숨김
          if (tab != 0) const _MiniPlayer(),
          _NavBar(tab: tab, onTab: (i) => AppStore.tab.value = i),
        ]),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTab;
  const _NavBar({required this.tab, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: EdgeInsets.only(bottom: bottom),
          decoration: BoxDecoration(
            color: AppColors.bg.withValues(alpha: 0.82),
            border: const Border(top: BorderSide(color: AppColors.line, width: 0.6)),
          ),
          height: 70 + bottom,
          child: Row(children: [
            _WorkoutTabItem(selected: tab == 0, onTap: () => onTab(0)),
            _item(1, Icons.insert_chart_rounded, Icons.insert_chart_outlined_rounded, '기록'),
            _item(2, Icons.home_rounded, Icons.home_outlined, '피드'),
            _item(3, Icons.groups_rounded, Icons.groups_outlined, '크루'),
            _item(4, Icons.person_rounded, Icons.person_outline_rounded, '프로필'),
          ]),
        ),
      ),
    );
  }

  Widget _item(int i, IconData on, IconData off, String label) {
    final sel = tab == i;
    return Expanded(
      child: Pressable(
        onTap: () => onTab(i),
        scale: 0.9,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(sel ? on : off, color: sel ? AppColors.text : AppColors.dim, size: 25),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: sel ? AppColors.text : AppColors.dim)),
        ]),
      ),
    );
  }
}

/// 운동 탭은 항상 라임색으로 강조. 선택 시 라임 알약, 운동 중이면 음파 아이콘.
class _WorkoutTabItem extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  const _WorkoutTabItem({required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Pressable(
        onTap: onTap,
        scale: 0.9,
        child: ValueListenableBuilder(
          valueListenable: AppStore.active,
          builder: (_, active, _) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 50,
              height: 30,
              decoration: BoxDecoration(
                gradient: selected ? AppGradients.lime : null,
                color: selected ? null : AppColors.lime.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(100),
                boxShadow: selected ? [BoxShadow(color: AppColors.lime.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 3))] : null,
              ),
              child: Icon(
                active != null ? Icons.graphic_eq_rounded : Icons.fitness_center_rounded,
                color: selected ? Colors.black : AppColors.lime,
                size: 20,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              active != null ? '운동 중' : '운동',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: selected ? AppColors.lime : AppColors.lime.withValues(alpha: 0.75)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 운동 중 다른 탭에 있을 때 표시되는 미니 플레이어
class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<CoachController?>(
      valueListenable: AppStore.active,
      builder: (context, c, _) {
        if (c == null) return const SizedBox.shrink();
        return ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final resting = c.phase == CoachPhase.resting;
            final status = switch (c.phase) {
              CoachPhase.resting => '휴식 ${c.restRemaining.ceil()}초',
              CoachPhase.working => '${c.reps} / ${c.target}회',
              CoachPhase.countdown => '준비 ${c.countdown}',
              CoachPhase.ready => '대기 중',
              CoachPhase.finished => '완료',
            };
            final color = resting ? AppColors.sky : AppColors.lime;
            return Pressable(
              scale: 0.98,
              onTap: () => Navigator.push(context, WorkoutScreen.route()),
              child: Container(
                margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: color.withValues(alpha: 0.35)),
                  boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, 6))],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(children: [
                  // 진행 바
                  Positioned(
                    left: 0,
                    bottom: 0,
                    right: 0,
                    child: LinearProgressIndicator(
                      value: resting ? (c.restTotal == 0 ? 0 : c.restRemaining / c.restTotal) : (c.target == 0 ? 0 : c.reps / c.target),
                      minHeight: 3,
                      backgroundColor: Colors.transparent,
                      valueColor: AlwaysStoppedAnimation(color),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(11)),
                        child: Icon(resting ? Icons.timer_rounded : Icons.graphic_eq_rounded, color: color, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(c.exercise.exercise.name, style: AppText.h3.copyWith(fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 1),
                          Text(
                            '${c.setIndex + 1}세트 · ${c.exercise.exercise.weighted && c.set.kg > 0 ? '${kgText(c.set.kg)}kg · ' : ''}$status',
                            style: AppText.num(12, weight: FontWeight.w600, color: AppColors.sub),
                          ),
                        ]),
                      ),
                      IconButton(
                        onPressed: c.phase == CoachPhase.ready ? c.startSet : c.togglePause,
                        icon: Icon(c.paused || c.phase == CoachPhase.ready ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 28),
                      ),
                    ]),
                  ),
                ]),
              ),
            );
          },
        );
      },
    );
  }
}
