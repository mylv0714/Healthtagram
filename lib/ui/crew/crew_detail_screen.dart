import 'package:flutter/material.dart';

import '../../data/community.dart';
import '../../models/checkin.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../checkin/checkin_sheet.dart';
import '../feed/feed_screen.dart';
import 'meetup_sheets.dart';
import '../widgets/common.dart';

/// 크루 상세: 이번 주 챌린지 / 오늘 출석 / 주간 출석 랭킹 / 크루 피드
class CrewDetailScreen extends StatefulWidget {
  final Crew crew;
  const CrewDetailScreen({super.key, required this.crew});

  static Route<void> route(Crew c) => MaterialPageRoute(builder: (_) => CrewDetailScreen(crew: c));

  @override
  State<CrewDetailScreen> createState() => _CrewDetailScreenState();
}

class _CrewDetailScreenState extends State<CrewDetailScreen> {
  List<CrewRank> _ranks = [];
  List<Post> _posts = [];
  bool _loading = true;
  bool _busy = false;

  Crew get c => Community.I.crew(widget.crew.id) ?? widget.crew;
  bool get _member => c.joined;
  bool get _owner => c.owner == Community.I.uid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cm = Community.I;
    try {
      final r = await Future.wait([
        if (_member) cm.ranking(c.id) else Future.value(<CrewRank>[]),
        cm.crewPosts(c.id),
      ]);
      if (!mounted) return;
      setState(() {
        _ranks = r[0] as List<CrewRank>;
        _posts = r[1] as List<Post>;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleJoin() async {
    setState(() => _busy = true);
    final err = _member ? await Community.I.leaveCrew(c) : await Community.I.joinCrew(c);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      _load();
    }
  }

  Future<void> _ownerMenu() async {
    final cm = Community.I;
    var target = c.weeklyTarget;
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SheetHandle(),
              const SizedBox(height: 14),
              const Text('크루 관리', style: AppText.h1),
              const SizedBox(height: 16),
              Card2(
                color: AppColors.surface2,
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('주간 출석 챌린지', style: AppText.h3),
                      Text(target == 0 ? '자동 · 크루원 수 × 3회' : '매주 $target회', style: AppText.caption),
                    ]),
                  ),
                  IconButton(onPressed: () => set(() => target = (target - 5).clamp(0, 999)), icon: const Icon(Icons.remove_rounded)),
                  SizedBox(width: 40, child: Text(target == 0 ? '자동' : '$target', textAlign: TextAlign.center, style: AppText.num(16, weight: FontWeight.w900))),
                  IconButton(onPressed: () => set(() => target = target == 0 ? 10 : target + 5), icon: const Icon(Icons.add_rounded)),
                ]),
              ),
              const SizedBox(height: 14),
              PrimaryButton('저장', onTap: () async {
                await cm.updateCrew(c, weeklyTarget: target);
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
              }),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: ctx,
                      builder: (d) => AlertDialog(
                        backgroundColor: AppColors.surface2,
                        title: Text('${c.name} 삭제', style: AppText.h2),
                        content: Text('크루와 크루 태그가 모두 사라져요.', style: AppText.body.copyWith(color: AppColors.sub)),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
                          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('삭제', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800))),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    await cm.deleteCrew(c);
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) Navigator.pop(context);
                  },
                  child: const Text('크루 삭제', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Community.I,
      builder: (context, _) {
        final today = _ranks.where((r) => r.todayAt != null).toList()..sort((a, b) => a.todayAt!.compareTo(b.todayAt!));
        final total = _ranks.fold(0, (a, r) => a + r.days);
        return Scaffold(
          body: RefreshIndicator(
            color: AppColors.lime,
            backgroundColor: AppColors.surface2,
            onRefresh: _load,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 220,
                  backgroundColor: AppColors.bg,
                  leading: Padding(
                    padding: const EdgeInsets.all(6),
                    child: RoundIcon(Icons.arrow_back_rounded, onTap: () => Navigator.pop(context), bg: Colors.black26),
                  ),
                  actions: [
                    if (_owner) Padding(padding: const EdgeInsets.all(6), child: RoundIcon(Icons.tune_rounded, onTap: _ownerMenu, bg: Colors.black26)),
                    const SizedBox(width: 6),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Container(
                      decoration: BoxDecoration(gradient: c.gradient),
                      child: Stack(children: [
                        Positioned(right: -10, bottom: -20, child: Text(c.emblem, style: const TextStyle(fontSize: 160))),
                        Positioned(
                          left: 20,
                          bottom: 20,
                          right: 120,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(100)),
                              child: Text('${c.type.label} 크루 · 멤버 ${formatNum(c.members)}명',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                            ),
                            const SizedBox(height: 8),
                            Text(c.name, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.8)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
                SliverList.list(children: [
                  if (c.desc.isNotEmpty)
                    Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 0), child: Text(c.desc, style: AppText.body.copyWith(color: AppColors.sub))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Row(children: [
                      Expanded(
                        child: PrimaryButton(
                          _busy ? '잠시만요…' : (_member ? '오늘 출석 인증' : '크루 가입하기'),
                          icon: _member ? Icons.where_to_vote_rounded : Icons.group_add_rounded,
                          height: 50,
                          gradient: AppGradients.lime,
                          onTap: _busy ? null : (_member ? () async {
                                  await checkInSheet(context);
                                  _load();
                                } : _toggleJoin),
                        ),
                      ),
                      if (_member && !_owner) ...[
                        const SizedBox(width: 10),
                        RoundIcon(Icons.logout_rounded, size: 50, color: AppColors.sub, onTap: _busy ? null : _toggleJoin),
                      ],
                    ]),
                  ),
                  if (_member) ...[
                    SectionHeader('이번 주 크루 챌린지'),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Card2(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                            Text('$total', style: AppText.num(34, weight: FontWeight.w900, color: AppColors.lime)),
                            Text(' / ${c.target}회 출석', style: AppText.num(15, weight: FontWeight.w700, color: AppColors.sub)),
                            const Spacer(),
                            Text(total >= c.target ? '달성! 🎉' : '${c.target - total}회 남음', style: AppText.num(13, weight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: c.target <= 0 ? 0 : (total / c.target).clamp(0.0, 1.0),
                              minHeight: 8,
                              backgroundColor: AppColors.surface3,
                              valueColor: const AlwaysStoppedAnimation(AppColors.lime),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text('크루원이 출석할 때마다 1회씩 채워져요 · 일요일 자정 마감', style: AppText.caption),
                        ]),
                      ),
                    ),
                    SectionHeader('⚡ 크루 번개', action: '번개 열기', onAction: () => createMeetupSheet(context, crew: c)),
                    if (Community.I.meetupsOf(c.id).isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text('잡힌 번개가 없어요. 같이 운동할 날을 잡아 보세요', style: AppText.caption),
                      )
                    else
                      for (final m in Community.I.meetupsOf(c.id))
                        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: MeetupCard(m, showCrew: false)),
                    SectionHeader('오늘 출석 ${today.length} / ${c.members}'),
                    SizedBox(
                      height: 112,
                      child: today.isEmpty
                          ? Center(child: Text(_loading ? '불러오는 중…' : '아직 아무도 출석하지 않았어요. 첫 출석의 주인공이 돼 보세요!', style: AppText.caption))
                          : ListView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              children: [for (final r in today) _TodayTile(r, me: r.user.id == Community.I.uid)],
                            ),
                    ),
                    // 아직 출석 전인 크루원: 콕 찌르기
                    if (_ranks.any((r) => r.todayAt == null && r.user.id != Community.I.uid)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                        child: Text('아직 출석 전 · 콕 찔러서 불러 보세요', style: AppText.caption.copyWith(fontSize: 12.5)),
                      ),
                      SizedBox(
                        height: 46,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            for (final r in _ranks.where((r) => r.todayAt == null && r.user.id != Community.I.uid))
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Pressable(
                                  onTap: () async {
                                    final err = await Community.I.nudge(r.user.id!);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? '${r.user.name}님을 콕 찔렀어요 👉')));
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
                                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(100)),
                                    child: Row(children: [
                                      GradientAvatar(r.user, size: 32),
                                      const SizedBox(width: 8),
                                      Text(r.user.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                                      const SizedBox(width: 6),
                                      const Text('👉 콕', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.fire)),
                                    ]),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SectionHeader('이번 주 출석 랭킹'),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Card2(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(children: [
                          if (_ranks.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(_loading ? '불러오는 중…' : '기록이 없어요', style: AppText.caption)),
                          for (var i = 0; i < _ranks.length; i++) _rankRow(i + 1, _ranks[i]),
                        ]),
                      ),
                    ),
                  ],
                  SectionHeader('크루 피드 ${_posts.length}'),
                  if (_posts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                      child: Text(_loading ? '불러오는 중…' : '크루에 올린 오운완·출석 인증이 여기 모여요', style: AppText.caption),
                    ),
                  for (final p in _posts) PostCard(p, key: ValueKey(p.id)),
                  const SizedBox(height: 60),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _rankRow(int rank, CrewRank r) {
    final isMe = r.user.id == Community.I.uid;
    final medal = rank <= 3 && r.days > 0 ? ['🥇', '🥈', '🥉'][rank - 1] : null;
    return Container(
      color: isMe ? AppColors.lime.withValues(alpha: 0.06) : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        SizedBox(
          width: 28,
          child: medal != null ? Text(medal, style: const TextStyle(fontSize: 18)) : Text('$rank', style: AppText.num(15, color: AppColors.sub)),
        ),
        GradientAvatar(r.user, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Row(children: [
            Flexible(child: Text(r.user.name, style: AppText.h3.copyWith(fontSize: 15), overflow: TextOverflow.ellipsis)),
            if (isMe) ...[const SizedBox(width: 6), const Tag('나', color: AppColors.lime)],
          ]),
        ),
        // 요일별 출석 막대 대신 일수 점
        Row(children: [
          for (var d = 0; d < 7; d++)
            Container(
              margin: const EdgeInsets.only(left: 3),
              width: 6,
              height: 14,
              decoration: BoxDecoration(color: d < r.days ? AppColors.lime : AppColors.surface3, borderRadius: BorderRadius.circular(2)),
            ),
        ]),
        const SizedBox(width: 10),
        SizedBox(width: 28, child: Text('${r.days}일', textAlign: TextAlign.right, style: AppText.num(13, weight: FontWeight.w800))),
      ]),
    );
  }
}

class _TodayTile extends StatelessWidget {
  final CrewRank r;
  final bool me;
  const _TodayTile(this.r, {required this.me});

  @override
  Widget build(BuildContext context) {
    final m = r.todayMethod;
    final t = r.todayAt!;
    return Container(
      width: 86,
      margin: const EdgeInsets.only(right: 10),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: me ? AppColors.lime.withValues(alpha: 0.1) : AppColors.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          GradientAvatar(r.user, size: 40),
          if (m != null)
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: m.color, shape: BoxShape.circle, border: Border.all(color: AppColors.surface, width: 2)),
                child: Icon(m.icon, size: 10, color: Colors.black),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        Text(me ? '나' : r.user.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 1),
        Text('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}', style: AppText.num(12, weight: FontWeight.w700, color: AppColors.sub)),
      ]),
    );
  }
}
