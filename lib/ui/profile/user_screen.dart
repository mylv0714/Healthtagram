import 'package:flutter/material.dart';

import '../../data/community.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../feed/feed_screen.dart';
import '../widgets/common.dart';
import '../widgets/post_art.dart';

/// 다른 사람 프로필: 팔로우 / 게시물 / 팔로워 / 연속 출석
class UserScreen extends StatefulWidget {
  final UserLite user;
  const UserScreen({super.key, required this.user});

  static Route<void> route(UserLite u) => MaterialPageRoute(builder: (_) => UserScreen(user: u));

  @override
  State<UserScreen> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen> {
  List<Post> _posts = [];
  (int, int, int) _counts = (0, 0, 0);
  int _streak = 0;
  String _bio = '';
  bool _loading = true;
  (int, int) _meetups = (0, 0);

  String get _id => widget.user.id!;
  bool get _isMe => _id == Community.I.uid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cm = Community.I;
    try {
      final r = await Future.wait([cm.postsOf(_id), cm.countsOf(_id), cm.streakOf(_id), cm.profileOf(_id), cm.meetupAttendance(_id)]);
      if (!mounted) return;
      setState(() {
        _posts = r[0] as List<Post>;
        _counts = r[1] as (int, int, int);
        _streak = r[2] as int;
        _bio = (r[3] as Map<String, dynamic>?)?['bio'] as String? ?? '';
        _meetups = r[4] as (int, int);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.user;
    return Scaffold(
      appBar: AppBar(title: Text(u.name), titleSpacing: 0),
      body: ListenableBuilder(
        listenable: Community.I,
        builder: (context, _) {
          final following = Community.I.following.contains(_id);
          return ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(children: [
                  GradientAvatar(u, size: 84, ring: true),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                      _count('${_counts.$1}', '게시물'),
                      _count('${_counts.$2}', '팔로워'),
                      _count('${_counts.$3}', '팔로잉'),
                    ]),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Row(children: [
                  Text(u.name, style: AppText.h3),
                  const SizedBox(width: 8),
                  if (_streak > 0) Tag('🔥 $_streak일 연속 출석', color: AppColors.fire),
                  if (_meetups.$1 > 0) ...[
                    const SizedBox(width: 6),
                    Tag('⚡ 번개 참석 ${_meetups.$2}/${_meetups.$1}', color: AppColors.lime),
                  ],
                ]),
              ),
              if (_bio.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 0), child: Text(_bio, style: AppText.body.copyWith(color: AppColors.sub))),
              if (!_isMe)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: PrimaryButton(
                    following ? '팔로잉' : '팔로우',
                    icon: following ? Icons.check_rounded : Icons.person_add_alt_1_rounded,
                    height: 46,
                    gradient: following ? null : AppGradients.lime,
                    color: AppColors.surface2,
                    textColor: following ? AppColors.text : Colors.black,
                    onTap: () async {
                      await Community.I.toggleFollow(_id);
                      final c = await Community.I.countsOf(_id);
                      if (mounted) setState(() => _counts = c);
                    },
                  ),
                ),
              const SizedBox(height: 18),
              if (_loading)
                const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppColors.lime)))
              else if (_posts.isEmpty)
                const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('아직 게시물이 없어요', style: AppText.caption)))
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 40),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 4 / 5),
                  itemCount: _posts.length,
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => postSheet(context, _posts[i]),
                    child: PostMedia(_posts[i], compact: true),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _count(String v, String label) => Column(children: [
        Text(v, style: AppText.num(20, weight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(label, style: AppText.caption),
      ]);
}

/// 게시물 하나 크게 보기
Future<void> postSheet(BuildContext context, Post p) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      builder: (_, scroll) => ListView(controller: scroll, children: [const SheetHandle(), PostCard(p)]),
    ),
  );
}

/// 닉네임으로 사람 찾기
Future<void> peopleSearchSheet(BuildContext context) {
  return showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const _PeopleSearch());
}

class _PeopleSearch extends StatefulWidget {
  const _PeopleSearch();
  @override
  State<_PeopleSearch> createState() => _PeopleSearchState();
}

class _PeopleSearchState extends State<_PeopleSearch> {
  List<UserLite> _result = [];
  bool _searched = false;
  int _seq = 0;

  Future<void> _search(String q) async {
    final seq = ++_seq;
    final r = await Community.I.searchUsers(q);
    if (!mounted || seq != _seq) return;
    setState(() {
      _result = r;
      _searched = q.trim().isNotEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: ListenableBuilder(
          listenable: Community.I,
          builder: (context, _) => Column(children: [
            const SheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
              child: TextField(
                autofocus: true,
                onChanged: _search,
                style: const TextStyle(fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: '닉네임으로 찾기',
                  hintStyle: const TextStyle(color: AppColors.dim),
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.sub),
                  filled: true,
                  fillColor: AppColors.surface2,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
            ),
            Expanded(
              child: _result.isEmpty
                  ? Center(child: Text(_searched ? '찾는 사람이 없어요' : '같이 운동하는 친구의 닉네임을 입력해 보세요', style: AppText.caption))
                  : ListView(children: [
                      for (final u in _result)
                        ListTile(
                          onTap: () => Navigator.push(context, UserScreen.route(u)),
                          leading: GradientAvatar(u, size: 40),
                          title: Text(u.name, style: AppText.h3),
                          trailing: TextButton(
                            onPressed: () => Community.I.toggleFollow(u.id!),
                            child: Text(
                              Community.I.following.contains(u.id) ? '팔로잉' : '팔로우',
                              style: TextStyle(fontWeight: FontWeight.w800, color: Community.I.following.contains(u.id) ? AppColors.sub : AppColors.lime),
                            ),
                          ),
                        ),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }
}
