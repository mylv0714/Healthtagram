import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/backend.dart';
import '../../data/checkins.dart';
import '../../data/community.dart';
import '../../models/social.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_screen.dart';
import '../checkin/checkin_sheet.dart';
import '../profile/user_screen.dart';
import '../widgets/common.dart';
import '../widgets/post_art.dart';
import 'comments_sheet.dart';
import 'notices_screen.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Backend.I, Community.I]),
      builder: (context, _) {
        final cm = Community.I;
        final signed = Backend.I.signedIn;
        return RefreshIndicator(
          color: AppColors.lime,
          backgroundColor: AppColors.surface2,
          onRefresh: cm.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverAppBar(
                floating: true,
                snap: true,
                toolbarHeight: 64,
                titleSpacing: 20,
                title: const _Wordmark(),
                actions: [
                  if (signed) ...[
                    RoundIcon(
                      Icons.notifications_rounded,
                      onTap: () => Navigator.push(context, NoticesScreen.route()),
                      badge: cm.unread == 0
                          ? null
                          : Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              constraints: const BoxConstraints(minWidth: 18),
                              decoration: BoxDecoration(color: AppColors.fire, borderRadius: BorderRadius.circular(100), border: Border.all(color: AppColors.bg, width: 2)),
                              child: Text(cm.unread > 99 ? '99+' : '${cm.unread}', textAlign: TextAlign.center, style: AppText.num(10.5, weight: FontWeight.w900, color: Colors.white)),
                            ),
                    ),
                    const SizedBox(width: 8),
                    RoundIcon(Icons.person_search_rounded, onTap: () => peopleSearchSheet(context)),
                  ],
                  const SizedBox(width: 16),
                ],
              ),
              if (!signed)
                const SliverToBoxAdapter(
                  child: SignInPrompt(
                    emoji: '🔥',
                    title: '오운완을 자랑할 시간',
                    desc: '운동을 끝내면 자동으로 만들어지는 오운완 카드와\n출석 인증을 친구·크루와 나눠 보세요',
                  ),
                )
              else ...[
                const SliverToBoxAdapter(child: _StoryRow()),
                const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 6), child: CheckInBanner())),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: _Segmented(items: const ['팔로잉', '전체', '내 크루'], index: cm.filter, onChanged: cm.setFilter),
                  ),
                ),
                if (cm.feed.isEmpty)
                  SliverToBoxAdapter(child: _EmptyFeed(filter: cm.filter, loading: cm.loading, error: cm.error))
                else
                  SliverList.builder(
                    itemCount: cm.feed.length,
                    itemBuilder: (_, i) => PostCard(cm.feed[i], key: ValueKey(cm.feed[i].id)),
                  ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  final int filter;
  final bool loading;
  final String? error;
  const _EmptyFeed({required this.filter, required this.loading, this.error});

  @override
  Widget build(BuildContext context) {
    if (loading) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: AppColors.lime)));
    final (emoji, title, desc) = error != null
        ? ('📡', '피드를 불러오지 못했어요', error!)
        : switch (filter) {
            0 => ('👀', '아직 피드가 조용해요', '오운완을 공유하거나 사람을 찾아 팔로우해 보세요'),
            2 => ('🤝', '크루 피드가 비어 있어요', '크루에 가입하고 출석·오운완을 크루에 올려 보세요'),
            _ => ('🌱', '첫 게시물의 주인공이 돼 보세요', '운동을 끝내면 오운완 카드를 공유할 수 있어요'),
          };
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 36, 24, 0),
      child: Column(children: [
        Text(emoji, style: const TextStyle(fontSize: 40)),
        const SizedBox(height: 10),
        Text(title, style: AppText.h3),
        const SizedBox(height: 4),
        Text(desc, style: AppText.caption, textAlign: TextAlign.center),
        if (filter == 0 && error == null) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: 200,
            child: PrimaryButton('사람 찾기', icon: Icons.person_search_rounded, height: 46, outlined: true, color: AppColors.lime, onTap: () => peopleSearchSheet(context)),
          ),
        ],
      ]),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(gradient: AppGradients.lime, borderRadius: BorderRadius.circular(9)),
        child: const Icon(Icons.bolt_rounded, color: Colors.black, size: 22),
      ),
      const SizedBox(width: 9),
      RichText(
        text: const TextSpan(
          style: TextStyle(fontFamily: 'Pretendard', fontSize: 23, fontWeight: FontWeight.w900, letterSpacing: -1, color: AppColors.text),
          children: [TextSpan(text: 'health'), TextSpan(text: 'tagram', style: TextStyle(color: AppColors.lime))],
        ),
      ),
    ]);
  }
}

class _StoryRow extends StatelessWidget {
  const _StoryRow();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 104,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          if (Backend.I.me case final me?) _story(context, UserLite.fromProfile(me.id, me.nickname, me.palette, today: CheckIns.I.today != null), label: '나', add: CheckIns.I.today == null),
          for (final f in Community.I.stories) _story(context, f),
        ],
      ),
    );
  }

  Widget _story(BuildContext context, UserLite u, {String? label, bool add = false}) {
    return Pressable(
      onTap: () => add ? checkInSheet(context) : (u.id == null ? null : Navigator.push(context, UserScreen.route(u))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            GradientAvatar(u, size: 58, ring: true, active: u.workedOutToday),
            if (add)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(color: AppColors.lime, shape: BoxShape.circle, border: Border.all(color: AppColors.bg, width: 2.5)),
                  child: const Icon(Icons.add_rounded, size: 15, color: Colors.black),
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Text(label ?? u.name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: u.workedOutToday ? AppColors.text : AppColors.sub)),
        ]),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  const _Segmented({required this.items, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < items.length; i++)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Pressable(
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: i == index ? AppColors.text : AppColors.surface,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(items[i], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: i == index ? Colors.black : AppColors.sub)),
            ),
          ),
        ),
    ]);
  }
}

class PostCard extends StatefulWidget {
  final Post post;
  const PostCard(this.post, {super.key});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _burst = false;

  Post get p => widget.post;

  void _toggle(String kind) {
    HapticFeedback.lightImpact();
    Community.I.react(p, kind).then((_) {
      if (mounted) setState(() {});
    });
    setState(() {});
  }

  void _openUser() {
    if (p.user.id != null) Navigator.push(context, UserScreen.route(p.user));
  }

  Future<void> _menu() async {
    final mine = p.user.id == Community.I.uid;
    if (!mine) return _openUser();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: AppColors.surface2,
        title: const Text('게시물 삭제', style: AppText.h2),
        content: Text('이 게시물을 지울까요?', style: AppText.body.copyWith(color: AppColors.sub)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('삭제', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok == true) await Community.I.deletePost(p);
  }

  void _doubleTapFire() {
    if (!p.mine.contains('fire')) _toggle('fire');
    setState(() => _burst = true);
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _burst = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // 헤더
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            GestureDetector(onTap: _openUser, child: GradientAvatar(p.user, size: 38)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                GestureDetector(onTap: _openUser, child: Text(p.user.name, style: AppText.h3)),
                const SizedBox(height: 2),
                Row(children: [
                  if (p.user.crew != null) ...[
                    Icon(Icons.groups_rounded, size: 13, color: AppColors.lime.withValues(alpha: 0.8)),
                    const SizedBox(width: 3),
                    Text(p.user.crew!, style: TextStyle(fontSize: 12, color: AppColors.lime.withValues(alpha: 0.8), fontWeight: FontWeight.w600)),
                    const Text('  ·  ', style: AppText.caption),
                  ],
                  Text(p.timeAgo, style: AppText.caption),
                ]),
              ]),
            ),
            IconButton(onPressed: _menu, icon: const Icon(Icons.more_horiz_rounded, color: AppColors.sub)),
          ]),
        ),
        const SizedBox(height: 12),
        // 미디어
        GestureDetector(
          onDoubleTap: _doubleTapFire,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: AspectRatio(
              aspectRatio: 4 / 5,
              child: Stack(fit: StackFit.expand, children: [
                PostMedia(p),
                Center(
                  child: AnimatedScale(
                    scale: _burst ? 1.0 : 0.3,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    child: AnimatedOpacity(
                      opacity: _burst ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Text('🔥', style: TextStyle(fontSize: 110)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // 리액션
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            _ReactionPill('🔥', p.reactions['fire'] ?? 0, p.mine.contains('fire'), AppColors.fire, () => _toggle('fire')),
            const SizedBox(width: 8),
            _ReactionPill('💪', p.reactions['muscle'] ?? 0, p.mine.contains('muscle'), AppColors.lime, () => _toggle('muscle')),
            const SizedBox(width: 8),
            _ReactionPill('👏', p.reactions['clap'] ?? 0, p.mine.contains('clap'), AppColors.sky, () => _toggle('clap')),
            const SizedBox(width: 8),
            _CommentPill(p.comments, () => commentsSheet(context, p)),
            const Spacer(),
            if (p.crewIds.isNotEmpty)
              for (final c in p.crewIds.map(Community.I.crew).whereType<Crew>().take(2))
                Padding(padding: const EdgeInsets.only(left: 4), child: Text(c.emblem, style: const TextStyle(fontSize: 18))),
          ]),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: p.comments > 0 ? () => commentsSheet(context, p) : null, child: _Caption(p)),
        ),
      ]),
    );
  }
}

class _CommentPill extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _CommentPill(this.count, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.88,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(100)),
        child: Row(children: [
          const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: AppColors.sub),
          const SizedBox(width: 5),
          Text('$count', style: AppText.num(13, weight: FontWeight.w800)),
        ]),
      ),
    );
  }
}

class _ReactionPill extends StatelessWidget {
  final String emoji;
  final int count;
  final bool on;
  final Color color;
  final VoidCallback onTap;
  const _ReactionPill(this.emoji, this.count, this.on, this.color, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      haptic: false,
      scale: 0.88,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: on ? color.withValues(alpha: 0.18) : AppColors.surface,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: on ? color.withValues(alpha: 0.6) : Colors.transparent, width: 1.2),
        ),
        child: Row(children: [
          AnimatedScale(scale: on ? 1.15 : 1, duration: const Duration(milliseconds: 180), child: Text(emoji, style: const TextStyle(fontSize: 15))),
          const SizedBox(width: 5),
          Text('$count', style: AppText.num(13, weight: FontWeight.w800, color: on ? color : AppColors.text)),
        ]),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  final Post p;
  const _Caption(this.p);

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[TextSpan(text: '${p.user.name}  ', style: const TextStyle(fontWeight: FontWeight.w800))];
    final words = p.caption.split(' ');
    for (final w in words) {
      spans.add(TextSpan(text: '$w ', style: w.startsWith('#') ? const TextStyle(color: AppColors.lime, fontWeight: FontWeight.w700) : null));
    }
    final tags = switch (p.type) {
      PostType.body => ['#바프준비', '#눈바디'],
      PostType.report => ['#주간리포트', if (p.report?.goalMet ?? false) '#목표달성'],
      PostType.checkin => ['#출석체크', '#헬스장출석', if (p.checkIn != null && p.checkIn!.streak >= 7) '#${p.checkIn!.streak}일연속'],
      _ => ['#오운완', if (p.workout != null && p.workout!.parts.isNotEmpty) '#${p.workout!.parts.first.label}운동'],
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      RichText(
        text: TextSpan(style: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, height: 1.5, color: AppColors.text), children: spans),
      ),
      const SizedBox(height: 4),
      Text(tags.join(' '), style: const TextStyle(fontSize: 13, color: AppColors.lime, fontWeight: FontWeight.w600)),
      if (p.comments > 0) ...[
        const SizedBox(height: 6),
        Text('댓글 ${p.comments}개 모두 보기', style: AppText.caption.copyWith(fontSize: 13)),
      ],
    ]);
  }
}
