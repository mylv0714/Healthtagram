import 'package:flutter/material.dart';

import '../../coach/korean_count.dart';
import '../../data/app_store.dart';
import '../../data/checkins.dart';
import '../../data/history.dart';
import '../../data/mock_data.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/post_art.dart';
import '../workout/workout_sheets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Post>>(
      valueListenable: AppStore.posts,
      builder: (context, posts, _) {
        final grid = posts.where((p) => p.user == me).toList();
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverAppBar(
              floating: true,
              toolbarHeight: 64,
              titleSpacing: 20,
              title: Text('@${me.handle}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              actions: [
                RoundIcon(Icons.record_voice_over_rounded, onTap: () => coachSettingsSheet(context)),
                const SizedBox(width: 8),
                RoundIcon(Icons.settings_rounded, onTap: () => showSoon(context, '설정')),
                const SizedBox(width: 16),
              ],
            ),
            SliverList.list(children: [
              _Header(postCount: grid.length),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: _BadgeRow(),
              ),
              const SectionHeader('운동 잔디', padding: EdgeInsets.fromLTRB(20, 24, 20, 12)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _Grass(),
              ),
              const SizedBox(height: 24),
              const _GridTabs(),
            ]),
            if (grid.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 36, 20, 140),
                  child: Column(children: [
                    Text('📸', style: TextStyle(fontSize: 34)),
                    SizedBox(height: 8),
                    Text('아직 올린 게시물이 없어요', style: AppText.h3),
                    SizedBox(height: 4),
                    Text('운동을 끝내고 오운완을 공유하거나 출석 인증을 올려보세요', style: AppText.caption, textAlign: TextAlign.center),
                  ]),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(2, 2, 2, 120),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 4 / 5),
                itemCount: grid.length,
                itemBuilder: (_, i) => PostMedia(grid[i], compact: true),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final int postCount;
  const _Header({required this.postCount});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const GradientAvatar(me, size: 84, ring: true),
          const SizedBox(width: 18),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _count('$postCount', '게시물'),
              _count('1,284', '팔로워'),
              _count('312', '팔로잉'),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          const Text('헬린이 탈출 중', style: AppText.h3),
          const SizedBox(width: 8),
          Tag(me.crew!, color: AppColors.lime, icon: Icons.groups_rounded),
        ]),
        const SizedBox(height: 4),
        Text('새벽 6시 헬스 · 3대 500 도전 · 바프 2027 🎯', style: AppText.body.copyWith(color: AppColors.sub)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: PrimaryButton('프로필 편집', height: 44, color: AppColors.surface2, textColor: AppColors.text, onTap: () => showSoon(context, '프로필 편집'))),
          const SizedBox(width: 8),
          Expanded(child: PrimaryButton('프로필 공유', height: 44, color: AppColors.surface2, textColor: AppColors.text, onTap: () => showSoon(context, '프로필 공유'))),
        ]),
      ]),
    );
  }

  Widget _count(String v, String label) => Column(children: [
        Text(v, style: AppText.num(20, weight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(label, style: AppText.caption),
      ]);
}

class _BadgeRow extends StatelessWidget {
  const _BadgeRow();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([History.I, CheckIns.I]), builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final h = History.I;
    final s = h.bestKg('squat'), b = h.bestKg('bench'), d = h.bestKg('deadlift');
    final total = s + b + d;
    final streak = CheckIns.I.streakAt(DateTime.now());
    return Row(children: [
      Expanded(
        flex: 3,
        child: Container(
          height: 112,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Text('3대 합계', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.sub)),
              const Spacer(),
              Text('목표 500', style: AppText.num(11, weight: FontWeight.w700, color: AppColors.dim)),
            ]),
            const SizedBox(height: 2),
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(total > 0 ? kgText(total) : '-', style: AppText.num(32, weight: FontWeight.w900, color: AppColors.lime)),
              const Text(' kg', style: AppText.caption),
            ]),
            const Spacer(),
            Row(children: [
              _lift('S', s),
              _lift('B', b),
              _lift('D', d),
            ]),
          ]),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 2,
        child: Container(
          height: 112,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(gradient: AppGradients.fire, borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('🔥', style: TextStyle(fontSize: 22)),
            const Spacer(),
            Text('$streak', style: AppText.num(30, weight: FontWeight.w900, color: Colors.white)),
            const Text('일 연속 출석', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white70)),
          ]),
        ),
      ),
    ]);
  }

  Widget _lift(String k, double kg) => Expanded(
        child: Row(children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(5)),
            child: Text(k, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 5),
          Text(kg > 0 ? kgText(kg) : '-', style: AppText.num(13, weight: FontWeight.w800, color: kg > 0 ? AppColors.text : AppColors.dim)),
        ]),
      );
}

/// GitHub 스타일 출석 잔디 (최근 26주, 단일 색상 명도 단계)
class _Grass extends StatelessWidget {
  const _Grass();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([History.I, CheckIns.I]), builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const weeks = 26;
    // 이번 주 토요일을 마지막 칸으로
    final end = today.add(Duration(days: 6 - today.weekday % 7));
    final start = end.subtract(const Duration(days: weeks * 7 - 1));
    final levels = History.I.levels(extra: CheckIns.I.list.map((c) => c.time));
    final total = levels.keys.where((d) => !d.isBefore(start)).length;
    return Card2(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LayoutBuilder(builder: (context, box) {
          const gap = 3.0;
          final cell = (box.maxWidth - gap * (weeks - 1)) / weeks;
          return Row(children: [
            for (var w = 0; w < weeks; w++) ...[
              if (w > 0) const SizedBox(width: gap),
              Column(children: [
                for (var d = 0; d < 7; d++) ...[
                  if (d > 0) const SizedBox(height: gap),
                  Builder(builder: (_) {
                    final date = start.add(Duration(days: w * 7 + d));
                    final future = date.isAfter(today);
                    final lv = levels[date] ?? 0;
                    return Container(
                      width: cell,
                      height: cell,
                      decoration: BoxDecoration(
                        color: future ? Colors.transparent : (lv == 0 ? AppColors.surface2 : AppColors.lime.withValues(alpha: 0.2 + lv * 0.2)),
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    );
                  }),
                ],
              ]),
            ],
          ]);
        }),
        const SizedBox(height: 10),
        Row(children: [
          Text('최근 6개월 $total일 운동', style: AppText.caption.copyWith(fontWeight: FontWeight.w700)),
          const Spacer(),
          const Text('적음 ', style: TextStyle(fontSize: 10, color: AppColors.dim)),
          for (var lv = 0; lv <= 4; lv++)
            Container(
              margin: const EdgeInsets.only(left: 2),
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: lv == 0 ? AppColors.surface2 : AppColors.lime.withValues(alpha: 0.2 + lv * 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          const Text(' 많음', style: TextStyle(fontSize: 10, color: AppColors.dim)),
        ]),
      ]),
    );
  }
}

class _GridTabs extends StatelessWidget {
  const _GridTabs();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.line))),
      child: Row(children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.text, width: 2))),
            child: const Icon(Icons.grid_on_rounded, size: 22),
          ),
        ),
        const Expanded(child: Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Icon(Icons.fitness_center_rounded, size: 22, color: AppColors.dim))),
        const Expanded(child: Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Icon(Icons.accessibility_new_rounded, size: 22, color: AppColors.dim))),
      ]),
    );
  }
}
