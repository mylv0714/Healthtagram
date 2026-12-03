import 'package:flutter/material.dart';

import '../../data/mock_data.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../checkin/checkin_sheet.dart';
import '../widgets/common.dart';
import 'crew_detail_screen.dart';

class CrewScreen extends StatelessWidget {
  const CrewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverAppBar(
          floating: true,
          toolbarHeight: 64,
          titleSpacing: 20,
          title: const Text('크루'),
          actions: [
            RoundIcon(Icons.search_rounded, onTap: () => showSoon(context, '크루 검색')),
            const SizedBox(width: 8),
            RoundIcon(Icons.add_rounded, onTap: () => showSoon(context, '크루 만들기'), bg: AppColors.lime, color: Colors.black),
            const SizedBox(width: 16),
          ],
        ),
        SliverList.list(children: [
          const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 12), child: CheckInBanner()),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _ChallengeBanner()),
          const SectionHeader('내 크루'),
          SizedBox(
            height: 178,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: myCrews.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _MyCrewCard(myCrews[i]),
            ),
          ),
          SectionHeader('⚡ 같이 운동해요', action: '번개 열기', onAction: () => showSoon(context, '번개 모집')),
          for (final m in meetups) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: _MeetupCard(m)),
          const SectionHeader('내 주변 추천 크루'),
          for (final c in recommendedCrews) _RecommendTile(c),
          const SizedBox(height: 120),
        ]),
      ],
    );
  }
}

class _ChallengeBanner extends StatelessWidget {
  const _ChallengeBanner();

  @override
  Widget build(BuildContext context) {
    const cur = 1240, goal = 3000;
    return Pressable(
      onTap: () => showSoon(context, '챌린지'),
      scale: 0.98,
      child: Container(
        height: 170,
        decoration: BoxDecoration(gradient: AppGradients.fire, borderRadius: BorderRadius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(right: 14, top: 6, child: Opacity(opacity: 0.95, child: Transform.rotate(angle: 0.18, child: const Text('💪', style: TextStyle(fontSize: 84))))),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(100)),
                  child: const Text('12월 챌린지 · D-29', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ]),
              const SizedBox(height: 10),
              const Text('한 달 푸쉬업\n3,000개', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.15, color: Colors.white, letterSpacing: -0.6)),
              const Spacer(),
              Row(children: [
                Text(formatNum(cur), style: AppText.num(15, weight: FontWeight.w900, color: Colors.white)),
                Text(' / ${formatNum(goal)}', style: AppText.num(13, weight: FontWeight.w700, color: Colors.white70)),
                const Spacer(),
                const Text('4,812명 참여 중', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white70)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 7,
                  width: double.infinity,
                  child: Stack(children: [
                    Container(color: Colors.black.withValues(alpha: 0.25)),
                    FractionallySizedBox(widthFactor: cur / goal, child: Container(color: Colors.white)),
                  ]),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _MyCrewCard extends StatelessWidget {
  final Crew c;
  const _MyCrewCard(this.c);

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.97,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CrewDetailScreen(crew: c))),
      child: Container(
        width: 250,
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            height: 64,
            decoration: BoxDecoration(gradient: c.gradient),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Text(c.emblem, style: const TextStyle(fontSize: 30)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(100)),
                child: Row(children: [
                  Icon(c.type.icon, size: 12, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(c.type.label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: AppText.h3),
              const SizedBox(height: 2),
              Text('멤버 ${formatNum(c.members)}명 · 내 순위 ${c.myRank}위', style: AppText.caption),
              const SizedBox(height: 12),
              Row(children: [
                const Text('주간 목표', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.sub)),
                const Spacer(),
                Text('${c.weeklyGoalPct}%', style: AppText.num(12, weight: FontWeight.w800, color: AppColors.lime)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: c.weeklyGoalPct / 100,
                  minHeight: 6,
                  backgroundColor: AppColors.surface3,
                  valueColor: const AlwaysStoppedAnimation(AppColors.lime),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _MeetupCard extends StatefulWidget {
  final Meetup m;
  const _MeetupCard(this.m);
  @override
  State<_MeetupCard> createState() => _MeetupCardState();
}

class _MeetupCardState extends State<_MeetupCard> {
  bool _joined = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final count = m.joined.length + (_joined ? 1 : 0);
    return Card2(
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Container(
          width: 62,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            Text(m.day, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: m.day == '토' || m.day == '일' ? AppColors.fire : AppColors.lime)),
            const SizedBox(height: 2),
            Text(m.date, style: AppText.num(15, weight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(m.time, style: AppText.num(11, weight: FontWeight.w600, color: AppColors.sub)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.title, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.place_rounded, size: 13, color: AppColors.sub),
              const SizedBox(width: 2),
              Flexible(child: Text('${m.place} · ${m.distance}', style: AppText.caption, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              for (final p in m.parts) ...[PartTag(p), const SizedBox(width: 4)],
              const SizedBox(width: 4),
              _AvatarStack([...m.joined, if (_joined) me]),
              const SizedBox(width: 6),
              Text('$count/${m.capacity}', style: AppText.num(12, weight: FontWeight.w700, color: AppColors.sub)),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Pressable(
          onTap: () => setState(() => _joined = !_joined),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _joined ? AppColors.lime : Colors.transparent,
              borderRadius: BorderRadius.circular(100),
              border: Border.all(color: AppColors.lime, width: 1.5),
            ),
            child: Text(_joined ? '참여중' : '참여', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _joined ? Colors.black : AppColors.lime)),
          ),
        ),
      ]),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  final List<UserLite> users;
  const _AvatarStack(this.users);

  @override
  Widget build(BuildContext context) {
    final shown = users.take(3).toList();
    return SizedBox(
      width: 22.0 + (shown.length - 1) * 14,
      height: 24,
      child: Stack(children: [
        for (var i = 0; i < shown.length; i++)
          Positioned(
            left: i * 14.0,
            child: Container(
              padding: const EdgeInsets.all(1.5),
              decoration: const BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
              child: GradientAvatar(shown[i], size: 20),
            ),
          ),
      ]),
    );
  }
}

class _RecommendTile extends StatelessWidget {
  final Crew c;
  const _RecommendTile(this.c);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Card2(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CrewDetailScreen(crew: c))),
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(gradient: c.gradient, borderRadius: BorderRadius.circular(16)),
            alignment: Alignment.center,
            child: Text(c.emblem, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(c.name, style: AppText.h3, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 6),
                Tag(c.type.label, icon: c.type.icon),
              ]),
              const SizedBox(height: 3),
              Text(c.desc, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Text('멤버 ${formatNum(c.members)}명', style: AppText.num(11, weight: FontWeight.w600, color: AppColors.dim)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.sub),
        ]),
      ),
    );
  }
}

