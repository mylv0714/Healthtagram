import 'package:flutter/material.dart';

import '../../data/community.dart';
import '../../data/league.dart';
import '../../models/routine.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';

/// 크루 대항전 순위 한 줄
class LeagueRow extends StatelessWidget {
  final int rank;
  final CrewStanding s;
  final bool mine;
  const LeagueRow(this.rank, this.s, {super.key, this.mine = false});

  @override
  Widget build(BuildContext context) {
    final medal = const {1: '🥇', 2: '🥈', 3: '🥉'}[rank];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: mine ? AppColors.lime.withValues(alpha: 0.08) : null,
        borderRadius: BorderRadius.circular(14),
        border: mine ? Border.all(color: AppColors.lime.withValues(alpha: 0.4)) : null,
      ),
      child: Row(children: [
        SizedBox(
          width: 30,
          child: medal != null ? Text(medal, style: const TextStyle(fontSize: 20)) : Text('$rank', style: AppText.num(15, weight: FontWeight.w900, color: AppColors.sub)),
        ),
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(gradient: routinePalettes[s.palette % routinePalettes.length], borderRadius: BorderRadius.circular(11)),
          child: Text(s.emblem, style: const TextStyle(fontSize: 18)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.h3.copyWith(fontSize: 15)),
            Text('${s.members}명 · 출석 ${s.days}회', style: AppText.caption.copyWith(fontSize: 12)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(s.avgDays.toStringAsFixed(1), style: AppText.num(18, weight: FontWeight.w900, color: mine ? AppColors.lime : AppColors.text)),
          Text('일/인', style: AppText.caption.copyWith(fontSize: 11)),
        ]),
      ]),
    );
  }
}

/// 크루 대항전: 이번 주 / 지난주 순위
class LeagueScreen extends StatefulWidget {
  const LeagueScreen({super.key});
  static Route<void> route() => MaterialPageRoute(builder: (_) => const LeagueScreen());

  @override
  State<LeagueScreen> createState() => _LeagueScreenState();
}

class _LeagueScreenState extends State<LeagueScreen> {
  int _week = 0; // 0 이번 주, 1 지난주
  late Future<List<CrewStanding>> _future = Community.I.league(week: _week);

  void _set(int w) => setState(() {
        _week = w;
        _future = Community.I.league(week: w);
      });

  @override
  Widget build(BuildContext context) {
    final mine = {for (final c in Community.I.myCrews) c.id};
    return Scaffold(
      appBar: AppBar(title: const Text('크루 대항전'), titleSpacing: 0),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        physics: const BouncingScrollPhysics(),
        children: [
          Text('크루원 1인당 평균 출석일로 겨뤄요 · 2명 이상 크루 · 월요일 0시에 새로 시작', style: AppText.caption.copyWith(fontSize: 12.5)),
          const SizedBox(height: 12),
          Row(children: [
            for (final (i, t) in const ['이번 주', '지난주'].indexed) ...[
              Pressable(
                onTap: () => _set(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(color: _week == i ? AppColors.text : AppColors.surface2, borderRadius: BorderRadius.circular(100)),
                  child: Text(t, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _week == i ? Colors.black : AppColors.sub)),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ]),
          const SizedBox(height: 14),
          FutureBuilder<List<CrewStanding>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: AppColors.lime)));
              }
              final list = snap.data ?? const [];
              if (list.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(child: Text('아직 순위에 든 크루가 없어요.\n2명 이상 모인 크루가 출석하면 순위가 생겨요', textAlign: TextAlign.center, style: AppText.caption)),
                );
              }
              return Card2(
                padding: const EdgeInsets.all(6),
                child: Column(children: [
                  for (var i = 0; i < list.length; i++) LeagueRow(i + 1, list[i], mine: mine.contains(list[i].crewId)),
                ]),
              );
            },
          ),
        ],
      ),
    );
  }
}
