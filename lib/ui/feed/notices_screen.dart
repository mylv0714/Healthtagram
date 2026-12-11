import 'package:flutter/material.dart';

import '../../data/community.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../crew/meetup_sheets.dart';
import '../profile/user_screen.dart';
import '../widgets/common.dart';
import 'comments_sheet.dart';

/// 알림함: 댓글 · 리액션 · 팔로우 · 번개. 열면 모두 읽음 처리.
class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key});
  static Route<void> route() => MaterialPageRoute(builder: (_) => const NoticesScreen());

  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  /// 화면을 연 순간 안 읽었던 알림 (읽음 처리 후에도 이번엔 강조해서 보여 준다)
  late final Set<String> _fresh = {for (final n in Community.I.notices) if (!n.read) n.id};

  @override
  void initState() {
    super.initState();
    Community.I.loadNotices().then((_) => Community.I.markAllRead());
  }

  Future<void> _open(Notice n) async {
    final cm = Community.I;
    switch (n.kind) {
      case NoticeKind.follow:
      case NoticeKind.nudge:
        if (n.actor != null) await Navigator.push(context, UserScreen.route(n.actor!));
      case NoticeKind.comment:
      case NoticeKind.reaction:
        final p = n.postId == null ? null : await cm.postById(n.postId!);
        if (!mounted) return;
        if (p == null) return _gone('게시물이 삭제됐어요');
        if (n.kind == NoticeKind.comment) {
          await commentsSheet(context, p);
        } else {
          await postSheet(context, p);
        }
      case NoticeKind.meetupJoin:
      case NoticeKind.meetupNew:
        final m = n.meetupId == null ? null : await cm.meetupById(n.meetupId!);
        if (!mounted) return;
        if (m == null) return _gone('취소된 번개예요');
        await meetupDetailSheet(context, m);
    }
  }

  void _gone(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  static String _section(DateTime t) {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month, now.day).difference(DateTime(t.year, t.month, t.day)).inDays;
    if (d == 0) return '오늘';
    if (d == 1) return '어제';
    if (d < 7) return '이번 주';
    return '이전';
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return '방금';
    if (d.inHours < 1) return '${d.inMinutes}분';
    if (d.inDays < 1) return '${d.inHours}시간';
    if (d.inDays < 7) return '${d.inDays}일';
    return '${t.month}/${t.day}';
  }

  static (IconData, Color) _badge(NoticeKind k) => switch (k) {
        NoticeKind.comment => (Icons.chat_bubble_rounded, AppColors.sky),
        NoticeKind.reaction => (Icons.local_fire_department_rounded, AppColors.fire),
        NoticeKind.follow => (Icons.person_add_alt_1_rounded, AppColors.violet),
        NoticeKind.meetupJoin || NoticeKind.meetupNew => (Icons.bolt_rounded, AppColors.lime),
        NoticeKind.nudge => (Icons.touch_app_rounded, AppColors.fire),
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('알림'), titleSpacing: 0),
      body: ListenableBuilder(
        listenable: Community.I,
        builder: (context, _) {
          final list = Community.I.notices;
          if (list.isEmpty) {
            return const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('🔔', style: TextStyle(fontSize: 36)),
                SizedBox(height: 8),
                Text('아직 알림이 없어요', style: AppText.h3),
                SizedBox(height: 4),
                Text('댓글·리액션·팔로우·번개 소식이 여기에 모여요', style: AppText.caption),
              ]),
            );
          }
          final rows = <Widget>[];
          String? last;
          for (final n in list) {
            final s = _section(n.createdAt);
            if (s != last) {
              rows.add(Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 6), child: Text(s, style: AppText.label)));
              last = s;
            }
            rows.add(_row(n));
          }
          return RefreshIndicator(
            color: AppColors.lime,
            backgroundColor: AppColors.surface2,
            onRefresh: Community.I.loadNotices,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()), padding: const EdgeInsets.only(bottom: 40), children: rows),
          );
        },
      ),
    );
  }

  Widget _row(Notice n) {
    final (icon, color) = _badge(n.kind);
    final fresh = _fresh.contains(n.id);
    final who = n.actor;
    return InkWell(
      onTap: () => _open(n),
      child: Container(
        color: fresh ? AppColors.lime.withValues(alpha: 0.05) : null,
        padding: const EdgeInsets.fromLTRB(20, 10, 16, 10),
        child: Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            who == null
                ? Container(width: 44, height: 44, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface2))
                : GradientAvatar(who, size: 44),
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: color, border: Border.all(color: AppColors.bg, width: 2)),
                child: Icon(icon, size: 11, color: Colors.black),
              ),
            ),
          ]),
          const SizedBox(width: 14),
          Expanded(
            child: RichText(
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              text: TextSpan(
                style: const TextStyle(fontFamily: 'Pretendard', fontSize: 14, height: 1.4, color: AppColors.text),
                children: [
                  TextSpan(text: who?.name ?? '누군가', style: const TextStyle(fontWeight: FontWeight.w800)),
                  TextSpan(text: n.text),
                  TextSpan(text: '  ${_ago(n.createdAt)}', style: const TextStyle(color: AppColors.dim, fontSize: 12.5)),
                ],
              ),
            ),
          ),
          if (fresh) ...[
            const SizedBox(width: 8),
            Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.lime)),
          ],
        ]),
      ),
    );
  }
}
