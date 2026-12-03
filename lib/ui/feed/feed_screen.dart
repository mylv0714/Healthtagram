import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/app_store.dart';
import '../../data/mock_data.dart';
import '../../models/social.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../checkin/checkin_sheet.dart';
import '../widgets/common.dart';
import '../widgets/post_art.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  int _filter = 0;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Post>>(
      valueListenable: AppStore.posts,
      builder: (context, posts, _) {
        final shown = switch (_filter) {
          2 => posts.where((p) => p.user.crew == me.crew || p.user == me).toList(),
          _ => posts,
        };
        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverAppBar(
              floating: true,
              snap: true,
              toolbarHeight: 64,
              titleSpacing: 20,
              title: const _Wordmark(),
              actions: [
                RoundIcon(Icons.search_rounded, onTap: () => showSoon(context, '검색')),
                const SizedBox(width: 8),
                RoundIcon(
                  Icons.notifications_none_rounded,
                  onTap: () => showSoon(context, '알림'),
                  badge: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: AppColors.fire, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.bg, width: 2)),
                    child: const Text('3', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
            const SliverToBoxAdapter(child: _StoryRow()),
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 6), child: CheckInBanner())),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: _Segmented(
                  items: const ['팔로잉', '추천', '내 크루'],
                  index: _filter,
                  onChanged: (i) => setState(() => _filter = i),
                ),
              ),
            ),
            SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) => PostCard(shown[i], key: ValueKey(shown[i].id)),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        );
      },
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
          _story(context, me, label: '내 기록', add: true),
          for (final f in friends) _story(context, f),
        ],
      ),
    );
  }

  Widget _story(BuildContext context, UserLite u, {String? label, bool add = false}) {
    return Pressable(
      onTap: () => showSoon(context, '오늘의 운동 스토리'),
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
    setState(() {
      if (p.mine.remove(kind)) {
        p.reactions[kind] = (p.reactions[kind] ?? 1) - 1;
      } else {
        p.mine.add(kind);
        p.reactions[kind] = (p.reactions[kind] ?? 0) + 1;
      }
    });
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
            GradientAvatar(p.user, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(p.user.name, style: AppText.h3),
                  const SizedBox(width: 6),
                  Text('@${p.user.handle}', style: AppText.caption),
                ]),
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
            IconButton(onPressed: () => showSoon(context, '더보기'), icon: const Icon(Icons.more_horiz_rounded, color: AppColors.sub)),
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
            const Spacer(),
            Pressable(
              onTap: () => showSoon(context, '댓글'),
              child: Row(children: [
                const Icon(Icons.chat_bubble_outline_rounded, size: 21, color: AppColors.sub),
                const SizedBox(width: 5),
                Text('${p.comments}', style: AppText.num(14, weight: FontWeight.w700, color: AppColors.sub)),
              ]),
            ),
            const SizedBox(width: 16),
            const Icon(Icons.bookmark_border_rounded, size: 23, color: AppColors.sub),
          ]),
        ),
        const SizedBox(height: 10),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: _Caption(p)),
      ]),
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
