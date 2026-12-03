import 'package:flutter/material.dart';

import '../../data/checkins.dart';
import '../../data/mock_data.dart';
import '../../models/checkin.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../checkin/checkin_sheet.dart';
import '../widgets/common.dart';

class CrewDetailScreen extends StatefulWidget {
  final Crew crew;
  const CrewDetailScreen({super.key, required this.crew});

  @override
  State<CrewDetailScreen> createState() => _CrewDetailScreenState();
}

class _CrewDetailScreenState extends State<CrewDetailScreen> {
  late bool _member = myCrews.contains(widget.crew);

  @override
  Widget build(BuildContext context) {
    final c = widget.crew;
    final ranking = [
      (uJihoon, 6, 42100),
      (uDohyun, 5, 38900),
      (uMinjae, 5, 36400),
      (me, 4, 31800),
      (uSeoyeon, 4, 22700),
      (uYuna, 3, 18200),
    ];
    return Scaffold(
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 220,
            backgroundColor: AppColors.bg,
            leading: Padding(
              padding: const EdgeInsets.all(6),
              child: RoundIcon(Icons.arrow_back_rounded, onTap: () => Navigator.pop(context), bg: Colors.black26),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(gradient: c.gradient),
                child: Stack(children: [
                  Positioned(right: -10, bottom: -20, child: Text(c.emblem, style: const TextStyle(fontSize: 160))),
                  Positioned(
                    left: 20,
                    bottom: 20,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Text(c.desc, style: AppText.body.copyWith(color: AppColors.sub)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Row(children: [
                Expanded(
                  child: PrimaryButton(
                    _member ? '크루 채팅' : '크루 가입하기',
                    icon: _member ? Icons.chat_rounded : Icons.group_add_rounded,
                    height: 50,
                    gradient: _member ? null : AppGradients.lime,
                    color: AppColors.surface2,
                    textColor: _member ? AppColors.text : Colors.black,
                    onTap: () => _member ? showSoon(context, '크루 채팅') : setState(() => _member = true),
                  ),
                ),
                const SizedBox(width: 10),
                RoundIcon(Icons.ios_share_rounded, size: 50, onTap: () => showSoon(context, '공유')),
              ]),
            ),
            SectionHeader('오늘 출석 인증', action: '인증하기', onAction: () => checkInSheet(context)),
            _TodayCheckIns(crew: c.name, member: _member),
            const SectionHeader('이번 주 출석 랭킹'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card2(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(children: [
                  for (var i = 0; i < ranking.length; i++) _rankRow(i + 1, ranking[i].$1, ranking[i].$2, ranking[i].$3),
                ]),
              ),
            ),
            const SectionHeader('공지'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card2(
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('📌', style: TextStyle(fontSize: 18)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('이번 주 토요일 오전 10시 단체 하체 데이! 끝나고 근처 브런치 같이 가요. 참여는 번개 탭에서 신청해주세요 🙌',
                        style: AppText.body.copyWith(height: 1.55)),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 60),
          ]),
        ],
      ),
    );
  }

  Widget _rankRow(int rank, UserLite u, int days, int volume) {
    final isMe = u == me;
    final medal = switch (rank) { 1 => '🥇', 2 => '🥈', 3 => '🥉', _ => null };
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(color: isMe ? AppColors.lime.withValues(alpha: 0.08) : null, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        SizedBox(
          width: 30,
          child: medal != null
              ? Text(medal, style: const TextStyle(fontSize: 20))
              : Text('$rank', style: AppText.num(16, weight: FontWeight.w800, color: AppColors.sub)),
        ),
        GradientAvatar(u, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(isMe ? '나' : u.name, style: AppText.h3.copyWith(fontSize: 15, color: isMe ? AppColors.lime : AppColors.text)),
            Text('볼륨 ${formatNum(volume)}kg', style: AppText.caption),
          ]),
        ),
        Row(children: [
          for (var d = 0; d < 7; d++)
            Container(
              margin: const EdgeInsets.only(left: 3),
              width: 8,
              height: 18,
              decoration: BoxDecoration(color: d < days ? AppColors.lime : AppColors.surface3, borderRadius: BorderRadius.circular(3)),
            ),
        ]),
        const SizedBox(width: 10),
        Text('$days일', style: AppText.num(14, weight: FontWeight.w800)),
      ]),
    );
  }
}

/// 오늘 출석 인증한 크루원 (시간순). 내 인증은 이 크루에 공유했을 때 포함.
class _TodayCheckIns extends StatelessWidget {
  final String crew;
  final bool member;
  const _TodayCheckIns({required this.crew, required this.member});

  static final _mock = [
    (uJihoon, '05:58', CheckInMethod.gps),
    (uDohyun, '06:05', CheckInMethod.photo),
    (uMinjae, '07:12', CheckInMethod.gps),
    (uSeoyeon, '12:40', CheckInMethod.workout),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CheckIns.I,
      builder: (context, _) {
        final t = CheckIns.I.today;
        final mine = t != null && t.shared && t.crews.contains(crew);
        final rows = [
          ..._mock.map((m) => (m.$1, m.$2, m.$3)),
          if (mine) (me, t.timeText, t.method),
        ]..sort((a, b) => a.$2.compareTo(b.$2));
        return SizedBox(
          height: 112,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              if (member && !mine)
                Pressable(
                  onTap: () => checkInSheet(context),
                  child: Container(
                    width: 86,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.lime.withValues(alpha: 0.6), width: 1.5),
                      color: AppColors.lime.withValues(alpha: 0.06),
                    ),
                    child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.where_to_vote_rounded, color: AppColors.lime, size: 26),
                      SizedBox(height: 6),
                      Text('나도 인증', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.lime)),
                    ]),
                  ),
                ),
              for (final (u, time, m) in rows)
                Container(
                  width: 86,
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: u == me ? AppColors.lime.withValues(alpha: 0.1) : AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(children: [
                    Stack(clipBehavior: Clip.none, children: [
                      GradientAvatar(u, size: 40),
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
                    Text(u == me ? '나' : u.name, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 1),
                    Text(time, style: AppText.num(12, weight: FontWeight.w700, color: AppColors.sub)),
                  ]),
                ),
            ],
          ),
        );
      },
    );
  }
}
