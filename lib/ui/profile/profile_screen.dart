import 'package:flutter/material.dart';

import '../../coach/korean_count.dart';
import '../../data/checkins.dart';
import '../../data/cloud_sync.dart';
import '../../data/history.dart';
import '../../data/backend.dart';
import '../../data/body_store.dart';
import '../../models/body.dart';
import '../body/body_photo.dart';
import '../body/body_screen.dart';
import '../../data/community.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_screen.dart';
import '../widgets/common.dart';
import '../widgets/post_art.dart';
import '../workout/workout_sheets.dart';
import 'user_screen.dart';

/// 프로필 탭: 내 정보(로그인 시) / 3대·연속 출석 / 운동 잔디 / 내 게시물
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<Post> _posts = [];
  (int, int, int) _counts = (0, 0, 0);
  String? _loadedFor;
  int _feedLen = -1;

  Future<void> _load() async {
    final id = Community.I.uid;
    if (id == null || !Backend.I.signedIn) return;
    try {
      final r = await Future.wait([Community.I.postsOf(id), Community.I.countsOf(id)]);
      if (!mounted) return;
      setState(() {
        _posts = r[0] as List<Post>;
        _counts = r[1] as (int, int, int);
        _loadedFor = id;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Backend.I, Community.I]),
      builder: (context, _) {
        final me = Backend.I.me;
        // 로그인 계정이 바뀌었거나 피드가 바뀌면(공유/삭제) 다시 불러오기
        if (me != null && (_loadedFor != me.id || _feedLen != Community.I.feed.length)) {
          _feedLen = Community.I.feed.length;
          WidgetsBinding.instance.addPostFrameCallback((_) => _load());
        }
        return RefreshIndicator(
          color: AppColors.lime,
          backgroundColor: AppColors.surface2,
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverAppBar(
                floating: true,
                toolbarHeight: 64,
                titleSpacing: 20,
                title: Text(me != null ? me.nickname : '내 기록', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                actions: [
                  RoundIcon(Icons.record_voice_over_rounded, onTap: () => coachSettingsSheet(context)),
                  if (me != null) ...[
                    const SizedBox(width: 8),
                    RoundIcon(Icons.settings_rounded, onTap: () => _settings(context)),
                  ],
                  const SizedBox(width: 16),
                ],
              ),
              SliverList.list(children: [
                if (me != null) _Header(me: me, counts: _counts, onEdit: () => _editProfile(context)) else const SignInPrompt(
                  emoji: '🙋',
                  title: '내 프로필 만들기',
                  desc: '가입하면 오운완·출석 인증을 올리고\n친구를 팔로우하고 크루에 들어갈 수 있어요',
                ),
                const Padding(padding: EdgeInsets.fromLTRB(16, 20, 16, 0), child: _BadgeRow()),
                const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 0), child: _BodyCard()),
                const SectionHeader('운동 잔디', padding: EdgeInsets.fromLTRB(20, 24, 20, 12)),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _Grass()),
                if (me != null) SectionHeader('내 게시물 ${_posts.length}', padding: const EdgeInsets.fromLTRB(20, 24, 20, 12)),
              ]),
              if (me != null && _posts.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 140),
                    child: Column(children: [
                      Text('📸', style: TextStyle(fontSize: 34)),
                      SizedBox(height: 8),
                      Text('아직 올린 게시물이 없어요', style: AppText.h3),
                      SizedBox(height: 4),
                      Text('운동을 끝내고 오운완을 공유하거나 출석 인증을 올려보세요', style: AppText.caption, textAlign: TextAlign.center),
                    ]),
                  ),
                ),
              if (me != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(2, 2, 2, 120),
                  sliver: SliverGrid.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 2, crossAxisSpacing: 2, childAspectRatio: 4 / 5),
                    itemCount: _posts.length,
                    itemBuilder: (_, i) => GestureDetector(onTap: () => postSheet(context, _posts[i]), child: PostMedia(_posts[i], compact: true)),
                  ),
                )
              else
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
        );
      },
    );
  }

  void _settings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SheetHandle(),
          ListTile(
            leading: const Icon(Icons.edit_rounded),
            title: const Text('프로필 편집', style: TextStyle(fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(ctx);
              _editProfile(context);
            },
          ),
          ListenableBuilder(
            listenable: CloudSync.I,
            builder: (ctx, _) {
              final cs = CloudSync.I;
              final last = cs.lastSync;
              final when = last == null
                  ? '아직 백업 전'
                  : '마지막 백업 ${last.month}/${last.day} ${last.hour.toString().padLeft(2, '0')}:${last.minute.toString().padLeft(2, '0')}';
              return ListTile(
                leading: cs.syncing
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.lime))
                    : const Icon(Icons.cloud_done_rounded, color: AppColors.lime),
                title: const Text('운동 기록 백업', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(cs.error ?? '$when · 운동 ${History.I.records.length}회 · 자동 백업 중', style: AppText.caption),
                onTap: cs.syncing
                    ? null
                    : () async {
                        final r = await cs.syncAll();
                        if (!context.mounted || r == null) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(cs.error ?? '백업 완료 · 올림 ${r.uploaded} · 받음 ${r.downloaded}'),
                        ));
                      },
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.person_search_rounded),
            title: const Text('사람 찾기', style: TextStyle(fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(ctx);
              peopleSearchSheet(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: AppColors.fire),
            title: const Text('로그아웃', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.fire)),
            subtitle: const Text('운동 기록은 이 기기에 그대로 남아요', style: AppText.caption),
            onTap: () async {
              Navigator.pop(ctx);
              await Backend.I.signOut();
              Community.I.clear();
              setState(() {
                _posts = [];
                _counts = (0, 0, 0);
                _loadedFor = null;
              });
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _editProfile(BuildContext context) async {
    final me = Backend.I.me;
    if (me == null) return;
    final nick = TextEditingController(text: me.nickname);
    final bio = TextEditingController(text: me.bio);
    var palette = me.palette;
    String? error;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.viewPaddingOf(ctx).bottom),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SheetHandle(),
              const SizedBox(height: 14),
              const Text('프로필 편집', style: AppText.h1),
              const SizedBox(height: 16),
              Row(children: [
                GradientAvatar(UserLite.fromProfile(me.id, nick.text.isEmpty ? me.nickname : nick.text, palette), size: 56),
                const SizedBox(width: 14),
                Expanded(child: PalettePicker(value: palette, onChanged: (v) => set(() => palette = v))),
              ]),
              const SizedBox(height: 16),
              TextField(
                controller: nick,
                maxLength: 16,
                onChanged: (_) => set(() => error = null),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                decoration: InputDecoration(labelText: '닉네임', errorText: error, filled: true, fillColor: AppColors.surface2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bio,
                maxLength: 80,
                style: const TextStyle(fontWeight: FontWeight.w600),
                decoration: InputDecoration(labelText: '한 줄 소개', hintText: '예) 새벽 6시 헬스 · 3대 500 도전', filled: true, fillColor: AppColors.surface2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
              ),
              const SizedBox(height: 14),
              PrimaryButton('저장', icon: Icons.check_rounded, onTap: () async {
                final err = await Backend.I.updateProfile(
                  nickname: nick.text.trim() == me.nickname ? null : nick.text,
                  bio: bio.text,
                  palette: palette,
                );
                if (err != null) {
                  set(() => error = err);
                } else if (ctx.mounted) {
                  Navigator.pop(ctx);
                  Community.I.refresh();
                }
              }),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Profile me;
  final (int, int, int) counts;
  final VoidCallback onEdit;
  const _Header({required this.me, required this.counts, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final crews = Community.I.myCrews;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          GradientAvatar(me.lite, size: 84, ring: true, active: CheckIns.I.today != null),
          const SizedBox(width: 18),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _count('${counts.$1}', '게시물'),
              _count('${counts.$2}', '팔로워'),
              _count('${counts.$3}', '팔로잉'),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(me.nickname, style: AppText.h3),
          for (final c in crews.take(3)) Tag('${c.emblem} ${c.name}', color: AppColors.lime),
        ]),
        if (me.bio.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(me.bio, style: AppText.body.copyWith(color: AppColors.sub)),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: PrimaryButton('프로필 편집', height: 44, color: AppColors.surface2, textColor: AppColors.text, onTap: onEdit)),
          const SizedBox(width: 8),
          Expanded(child: PrimaryButton('사람 찾기', height: 44, color: AppColors.surface2, textColor: AppColors.text, onTap: () => peopleSearchSheet(context))),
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

/// 몸 변화 요약 카드 → 몸 변화 화면
class _BodyCard extends StatelessWidget {
  const _BodyCard();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: BodyStore.I, builder: (context, _) => _body(context));
  }

  Widget _body(BuildContext context) {
    final b = BodyStore.I;
    final w = b.weightSeries();
    final latest = b.latest;
    final photoLog = b.withPhotos.firstOrNull;
    final photo = photoLog?.photo(BodyPose.front) ?? photoLog?.photos.firstOrNull;
    final delta = w.length >= 2 ? w.last.$2 - w.first.$2 : null;
    return Card2(
      onTap: () => Navigator.push(context, BodyScreen.route()),
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Container(
          width: 52,
          height: 64,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), gradient: photo == null ? AppGradients.violet : null),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: photo == null ? const Icon(Icons.accessibility_new_rounded, color: Colors.white) : BodyPhotoView(photoLog!, photo, cacheWidth: 160),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('몸 변화', style: AppText.h3),
            const SizedBox(height: 3),
            if (latest == null)
              const Text('체중과 눈바디를 기록해 보세요', style: AppText.caption)
            else
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                if (w.isNotEmpty) Text('${w.last.$2.toStringAsFixed(1)}kg', style: AppText.num(17, weight: FontWeight.w900)),
                if (delta != null) ...[
                  const SizedBox(width: 6),
                  Text('${delta > 0 ? '+' : delta < 0 ? '−' : '±'}${delta.abs().toStringAsFixed(1)}',
                      style: AppText.num(12.5, weight: FontWeight.w800, color: delta <= 0 ? AppColors.lime : AppColors.fire)),
                ],
                const SizedBox(width: 8),
                Flexible(child: Text('눈바디 ${b.withPhotos.length}일', overflow: TextOverflow.ellipsis, style: AppText.caption)),
              ]),
          ]),
        ),
        if (b.today == null)
          Pressable(
            onTap: () => bodyEntrySheet(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(gradient: AppGradients.lime, borderRadius: BorderRadius.circular(100)),
              child: const Text('오늘 기록', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.black)),
            ),
          )
        else
          const Icon(Icons.chevron_right_rounded, color: AppColors.dim),
      ]),
    );
  }
}
