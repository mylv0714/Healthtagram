import 'package:flutter/material.dart';

import '../../data/backend.dart';
import '../../data/community.dart';
import '../../models/routine.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_screen.dart';
import '../checkin/checkin_sheet.dart';
import 'meetup_sheets.dart';
import '../../data/league.dart';
import 'league_screen.dart';
import '../widgets/common.dart';
import 'crew_detail_screen.dart';

/// 크루 탭: 출석 배너 / 이번 주 크루 챌린지 / 내 크루 / 크루 찾기
class CrewScreen extends StatefulWidget {
  const CrewScreen({super.key});
  @override
  State<CrewScreen> createState() => _CrewScreenState();
}

class _CrewScreenState extends State<CrewScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Backend.I, Community.I]),
      builder: (context, _) {
        final signed = Backend.I.signedIn;
        final cm = Community.I;
        final others = cm.otherCrews.where((c) => _q.isEmpty || c.name.contains(_q) || c.desc.contains(_q)).toList();
        return RefreshIndicator(
          color: AppColors.lime,
          backgroundColor: AppColors.surface2,
          onRefresh: cm.refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverAppBar(
                floating: true,
                toolbarHeight: 64,
                titleSpacing: 20,
                title: const Text('크루'),
                actions: [
                  if (signed) RoundIcon(Icons.add_rounded, onTap: () => createCrewSheet(context), bg: AppColors.lime, color: Colors.black),
                  const SizedBox(width: 16),
                ],
              ),
              if (!signed)
                const SliverToBoxAdapter(
                  child: SignInPrompt(
                    emoji: '🤝',
                    title: '크루와 같이 출석해요',
                    desc: '헬스장 친구, 같은 목표를 가진 사람들과 크루를 만들고\n매일 출석을 인증하며 주간 챌린지를 채워보세요',
                  ),
                )
              else
                SliverList.list(children: [
                  const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 12), child: CheckInBanner()),
                  if (cm.myCrews.isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _NoCrewBanner(onCreate: () => createCrewSheet(context)))
                  else
                    SizedBox(
                      height: 176,
                      child: PageView(
                        controller: PageController(viewportFraction: cm.myCrews.length > 1 ? 0.92 : 1),
                        padEnds: false,
                        children: [
                          for (final c in cm.myCrews)
                            Padding(padding: const EdgeInsets.only(left: 16, right: 4), child: _ChallengeBanner(c)),
                        ],
                      ),
                    ),
                  if (cm.myCrews.isNotEmpty) ...[
                    const SectionHeader('내 크루'),
                    SizedBox(
                      height: 178,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: cm.myCrews.length + 1,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (_, i) => i == cm.myCrews.length ? _NewCrewCard(onTap: () => createCrewSheet(context)) : _MyCrewCard(cm.myCrews[i]),
                      ),
                    ),
                  ],
                  SectionHeader('⚡ 다가오는 번개', action: '번개 열기', onAction: () => createMeetupSheet(context)),
                  if (cm.meetups.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Card2(
                        onTap: () => createMeetupSheet(context),
                        padding: const EdgeInsets.all(16),
                        child: const Row(children: [
                          Text('⚡', style: TextStyle(fontSize: 26)),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('같이 운동할 사람 모으기', style: AppText.h3),
                              SizedBox(height: 2),
                              Text('오늘 저녁 하체 같이? 번개를 열면 크루원에게 알림이 가요', style: AppText.caption),
                            ]),
                          ),
                          Icon(Icons.add_circle_rounded, color: AppColors.lime),
                        ]),
                      ),
                    )
                  else
                    for (final m in cm.meetups.take(5))
                      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: MeetupCard(m)),
                  SectionHeader('🏆 크루 대항전', action: '전체 순위', onAction: () => Navigator.push(context, LeagueScreen.route())),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _LeaguePreview()),
                  SectionHeader(cm.myCrews.isEmpty ? '크루 둘러보기' : '다른 크루'),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: TextField(
                      onChanged: (v) => setState(() => _q = v.trim()),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: '크루 이름으로 찾기',
                        hintStyle: const TextStyle(color: AppColors.dim),
                        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.sub),
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  if (cm.loading && cm.crews.isEmpty)
                    const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator(color: AppColors.lime)))
                  else if (others.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: Text(_q.isEmpty ? '아직 다른 크루가 없어요. 첫 크루를 만들어 보세요!' : "'$_q' 크루가 없어요", style: AppText.caption, textAlign: TextAlign.center),
                    ),
                  for (final c in others) _CrewTile(c),
                  const SizedBox(height: 120),
                ]),
            ],
          ),
        );
      },
    );
  }
}

/// 이번 주 크루 챌린지: 크루원 출석 합계 / 목표
/// 크루 대항전 상위 3팀 + (밖에 있으면) 내 크루
class _LeaguePreview extends StatefulWidget {
  const _LeaguePreview();
  @override
  State<_LeaguePreview> createState() => _LeaguePreviewState();
}

class _LeaguePreviewState extends State<_LeaguePreview> {
  late Future<List<CrewStanding>> _f = Community.I.league();
  int _crewCount = -1;

  @override
  Widget build(BuildContext context) {
    // 크루 가입/탈퇴·새로고침 뒤에는 다시 불러온다
    if (_crewCount != Community.I.crews.length) {
      if (_crewCount >= 0) _f = Community.I.league();
      _crewCount = Community.I.crews.length;
    }
    return FutureBuilder<List<CrewStanding>>(
      future: _f,
      builder: (context, snap) {
        final list = snap.data ?? const <CrewStanding>[];
        if (snap.connectionState != ConnectionState.done) return const SizedBox(height: 60);
        if (list.isEmpty) {
          return Card2(
            padding: const EdgeInsets.all(16),
            child: Text('2명 이상 모인 크루가 출석하면 이번 주 순위가 생겨요', style: AppText.caption.copyWith(fontSize: 13)),
          );
        }
        final mine = {for (final c in Community.I.myCrews) c.id};
        final rows = <(int, CrewStanding)>[for (var i = 0; i < list.length && i < 3; i++) (i + 1, list[i])];
        for (var i = 3; i < list.length; i++) {
          if (mine.contains(list[i].crewId)) rows.add((i + 1, list[i]));
        }
        return Card2(
          padding: const EdgeInsets.all(6),
          onTap: () => Navigator.push(context, LeagueScreen.route()),
          child: Column(children: [for (final (r, s) in rows) LeagueRow(r, s, mine: mine.contains(s.crewId))]),
        );
      },
    );
  }
}

class _ChallengeBanner extends StatelessWidget {
  final Crew c;
  const _ChallengeBanner(this.c);

  @override
  Widget build(BuildContext context) {
    final cm = Community.I;
    final total = cm.weekTotal(c.id);
    final target = c.target;
    final ranks = cm.ranks[c.id] ?? const [];
    final today = ranks.where((r) => r.todayAt != null).length;
    final daysLeft = 7 - DateTime.now().weekday;
    final pct = target <= 0 ? 0.0 : (total / target).clamp(0.0, 1.0);
    return Pressable(
      onTap: () => Navigator.push(context, CrewDetailScreen.route(c)),
      scale: 0.98,
      child: Container(
        decoration: BoxDecoration(gradient: c.gradient, borderRadius: BorderRadius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Positioned(right: 10, top: 2, child: Transform.rotate(angle: 0.18, child: Text(c.emblem, style: const TextStyle(fontSize: 76)))),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(100)),
                child: Text('이번 주 크루 챌린지 · ${daysLeft == 0 ? '오늘 마감' : 'D-$daysLeft'}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 80),
                child: Text('${c.name}\n출석 $target회 채우기',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, height: 1.2, color: Colors.white, letterSpacing: -0.6)),
              ),
              const Spacer(),
              Row(children: [
                Text('$total', style: AppText.num(15, weight: FontWeight.w900, color: Colors.white)),
                Text(' / $target회', style: AppText.num(13, weight: FontWeight.w700, color: Colors.white70)),
                const Spacer(),
                Text('오늘 ${c.members}명 중 $today명 출석', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white70)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 7,
                  width: double.infinity,
                  child: Stack(children: [
                    Container(color: Colors.black.withValues(alpha: 0.25)),
                    FractionallySizedBox(widthFactor: pct, child: Container(color: Colors.white)),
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

class _NoCrewBanner extends StatelessWidget {
  final VoidCallback onCreate;
  const _NoCrewBanner({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: AppGradients.fire, borderRadius: BorderRadius.circular(26)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('혼자보다 같이 🔥', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.6)),
        const SizedBox(height: 6),
        const Text('크루에 들어가면 매주 출석 챌린지에 함께 도전하고\n크루원이 출석하면 알림을 받아요',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white70, height: 1.45)),
        const SizedBox(height: 16),
        Pressable(
          onTap: onCreate,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(100)),
            child: const Text('+ 크루 만들기', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ]),
    );
  }
}

class _MyCrewCard extends StatelessWidget {
  final Crew c;
  const _MyCrewCard(this.c);

  @override
  Widget build(BuildContext context) {
    final cm = Community.I;
    final rank = cm.myRank(c.id);
    final me = (cm.ranks[c.id] ?? const []).where((r) => r.user.id == cm.uid).firstOrNull;
    final pct = c.target <= 0 ? 0.0 : (cm.weekTotal(c.id) / c.target).clamp(0.0, 1.0);
    return Pressable(
      scale: 0.97,
      onTap: () => Navigator.push(context, CrewDetailScreen.route(c)),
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
              Text(c.name, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text('멤버 ${formatNum(c.members)}명${rank > 0 ? ' · 이번 주 $rank위' : ''}${me != null ? ' · 나 ${me.days}일' : ''}', style: AppText.caption),
              const SizedBox(height: 12),
              Row(children: [
                const Text('크루 챌린지', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.sub)),
                const Spacer(),
                Text('${(pct * 100).round()}%', style: AppText.num(12, weight: FontWeight.w800, color: AppColors.lime)),
              ]),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: pct,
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

class _NewCrewCard extends StatelessWidget {
  final VoidCallback onTap;
  const _NewCrewCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 130,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.lime.withValues(alpha: 0.5), width: 1.5),
          color: AppColors.lime.withValues(alpha: 0.05),
        ),
        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.add_rounded, color: AppColors.lime, size: 32),
          SizedBox(height: 6),
          Text('새 크루', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.lime)),
        ]),
      ),
    );
  }
}

class _CrewTile extends StatelessWidget {
  final Crew c;
  const _CrewTile(this.c);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Card2(
        onTap: () => Navigator.push(context, CrewDetailScreen.route(c)),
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
              if (c.desc.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(c.desc, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 3),
              Text('멤버 ${formatNum(c.members)}명 · 주 ${c.target}회 챌린지', style: AppText.num(11, weight: FontWeight.w600, color: AppColors.dim)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.sub),
        ]),
      ),
    );
  }
}

// ═══════════════════════════════════════════ 크루 만들기
const _emblems = ['💪', '🔥', '🏋️', '🌅', '🌙', '📸', '🦍', '⚡', '🦵', '🎯', '🏃', '🥇', '🧘', '🍗', '🌱', '👑'];

Future<void> createCrewSheet(BuildContext context) {
  return showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const _CreateCrew());
}

class _CreateCrew extends StatefulWidget {
  const _CreateCrew();
  @override
  State<_CreateCrew> createState() => _CreateCrewState();
}

class _CreateCrewState extends State<_CreateCrew> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  CrewType _type = CrewType.gym;
  String _emblem = '💪';
  int _palette = 1;
  int _target = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 2) return setState(() => _error = '크루 이름은 2자 이상');
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await Community.I.createCrew(name: name, type: _type, desc: _desc.text, emblem: _emblem, palette: _palette, weeklyTarget: _target);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$_emblem $name 크루를 만들었어요')));
    } else {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final grad = routinePalettes[_palette];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + MediaQuery.viewPaddingOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            const Text('새 크루', style: AppText.h1),
            const SizedBox(height: 16),
            Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(gradient: grad, borderRadius: BorderRadius.circular(20)),
                child: Text(_emblem, style: const TextStyle(fontSize: 32)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(children: [
                  TextField(
                    controller: _name,
                    maxLength: 20,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                    decoration: const InputDecoration(hintText: '크루 이름', counterText: '', border: InputBorder.none, isDense: true, hintStyle: TextStyle(color: AppColors.dim)),
                  ),
                  TextField(
                    controller: _desc,
                    maxLength: 80,
                    style: AppText.body.copyWith(color: AppColors.sub),
                    decoration: const InputDecoration(hintText: '한 줄 소개 (선택)', counterText: '', border: InputBorder.none, isDense: true, hintStyle: TextStyle(color: AppColors.dim)),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: 18),
            const Text('종류', style: AppText.label),
            const SizedBox(height: 8),
            Row(children: [
              for (final t in CrewType.values) ...[
                Pressable(
                  onTap: () => setState(() => _type = t),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(color: _type == t ? AppColors.text : AppColors.surface2, borderRadius: BorderRadius.circular(100)),
                    child: Row(children: [
                      Icon(t.icon, size: 15, color: _type == t ? Colors.black : AppColors.sub),
                      const SizedBox(width: 5),
                      Text(t.label, style: TextStyle(fontWeight: FontWeight.w700, color: _type == t ? Colors.black : AppColors.sub)),
                    ]),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ]),
            const SizedBox(height: 18),
            const Text('엠블럼 · 색', style: AppText.label),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in _emblems)
                Pressable(
                  onTap: () => setState(() => _emblem = e),
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _emblem == e ? AppColors.surface3 : AppColors.surface2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _emblem == e ? AppColors.text.withValues(alpha: 0.6) : Colors.transparent),
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 20)),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              for (var i = 0; i < routinePalettes.length; i++) ...[
                Pressable(
                  onTap: () => setState(() => _palette = i),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      gradient: routinePalettes[i],
                      shape: BoxShape.circle,
                      border: Border.all(color: _palette == i ? AppColors.text : Colors.transparent, width: 2.5),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
            ]),
            const SizedBox(height: 18),
            Card2(
              color: AppColors.surface2,
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('주간 출석 챌린지', style: AppText.h3),
                    const SizedBox(height: 2),
                    Text(_target == 0 ? '자동 · 크루원 수 × 3회' : '크루 전체가 매주 $_target회 출석', style: AppText.caption),
                  ]),
                ),
                IconButton(onPressed: () => setState(() => _target = (_target - 5).clamp(0, 999)), icon: const Icon(Icons.remove_rounded)),
                SizedBox(width: 44, child: Text(_target == 0 ? '자동' : '$_target', textAlign: TextAlign.center, style: AppText.num(16, weight: FontWeight.w900))),
                IconButton(onPressed: () => setState(() => _target = _target == 0 ? 10 : _target + 5), icon: const Icon(Icons.add_rounded)),
              ]),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.fire, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 20),
            PrimaryButton(_busy ? '만드는 중…' : '크루 만들기', icon: Icons.groups_rounded, gradient: AppGradients.lime, onTap: _busy ? null : _save),
          ]),
        ),
      ),
    );
  }
}
