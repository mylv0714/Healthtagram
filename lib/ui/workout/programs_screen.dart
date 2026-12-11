import 'package:flutter/material.dart';

import '../../data/history.dart';
import '../../data/library.dart';
import '../../data/programs.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';

/// 프로그램 고르기: 몇 주 동안 정해진 순서대로 루틴을 돌린다
class ProgramsScreen extends StatelessWidget {
  const ProgramsScreen({super.key});
  static Route<void> route() => MaterialPageRoute(builder: (_) => const ProgramsScreen());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('프로그램'), titleSpacing: 0),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        physics: const BouncingScrollPhysics(),
        children: [
          Text('정해진 순서대로 루틴을 돌리고, 목표를 채울 때마다 무게가 올라가요', style: AppText.caption.copyWith(fontSize: 13)),
          const SizedBox(height: 14),
          for (final p in programs) ...[_ProgramTile(p), const SizedBox(height: 12)],
        ],
      ),
    );
  }
}

class _ProgramTile extends StatelessWidget {
  final Program p;
  const _ProgramTile(this.p);

  @override
  Widget build(BuildContext context) {
    final rs = p.routines();
    final active = Library.I.program?.programId == p.id;
    return Card2(
      onTap: () => _detail(context, p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Tag(p.level, color: AppColors.lime, fontSize: 11.5),
          const SizedBox(width: 6),
          Tag('${p.weeks}주 · 주 ${p.perWeek}회', color: AppColors.sky, fontSize: 11.5),
          const Spacer(),
          if (active) const Tag('진행 중', color: AppColors.fire, filled: true, fontSize: 11.5),
        ]),
        const SizedBox(height: 10),
        Text(p.name, style: AppText.h2),
        const SizedBox(height: 4),
        Text(p.desc, style: AppText.caption.copyWith(fontSize: 13, height: 1.4)),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in rs)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(gradient: r.gradient, borderRadius: BorderRadius.circular(100)),
              child: Text(r.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.black)),
            ),
        ]),
      ]),
    );
  }
}

Future<void> _detail(BuildContext context, Program p) {
  final rs = p.routines();
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          Text(p.name, style: AppText.h1),
          const SizedBox(height: 4),
          Text('${p.level} · ${p.weeks}주 · 주 ${p.perWeek}회', style: AppText.caption.copyWith(fontSize: 13)),
          const SizedBox(height: 10),
          Text(p.desc, style: AppText.body.copyWith(color: AppColors.sub)),
          const SizedBox(height: 16),
          for (final r in rs) ...[
            Card2(
              color: AppColors.surface2,
              padding: const EdgeInsets.all(14),
              radius: 18,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(gradient: r.gradient, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text(r.name, style: AppText.h3),
                  const SizedBox(width: 6),
                  Expanded(child: Text(r.subtitle, style: AppText.caption, overflow: TextOverflow.ellipsis)),
                ]),
                const SizedBox(height: 8),
                for (final i in r.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(children: [
                      Expanded(child: Text(Library.I.exercise(i.exerciseId).name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))),
                      Text('${i.sets.length}×${i.sets.first.reps}', style: AppText.num(13, weight: FontWeight.w700, color: AppColors.sub)),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 4),
          Text('· 시작하면 루틴이 내 루틴에 추가되고, 주간 목표가 주 ${p.perWeek}회로 바뀌어요\n· 처음 무게는 가볍게 잡혀 있어요. 지난 기록이 있으면 그 무게에서 이어 가요',
              style: AppText.caption.copyWith(height: 1.5)),
          const SizedBox(height: 16),
          PrimaryButton('이 프로그램 시작', icon: Icons.flag_rounded, gradient: AppGradients.lime, onTap: () async {
            final cur = Library.I.program?.program;
            if (cur != null && cur.id != p.id) {
              final ok = await showDialog<bool>(
                context: ctx,
                builder: (d) => AlertDialog(
                  backgroundColor: AppColors.surface2,
                  title: const Text('프로그램 바꾸기', style: AppText.h2),
                  content: Text('진행 중인 ${cur.name}을(를) 끝내고 ${p.name}을(를) 시작할까요?', style: AppText.body.copyWith(color: AppColors.sub)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
                    TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('바꾸기', style: TextStyle(color: AppColors.lime, fontWeight: FontWeight.w800))),
                  ],
                ),
              );
              if (ok != true) return;
            }
            Library.I.startProgram(p);
            if (!ctx.mounted) return;
            Navigator.of(ctx)
              ..pop()
              ..pop();
            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('${p.name} 시작! 오늘은 ${rs.first.name}부터 💪')));
          }),
        ],
      ),
    ),
  );
}

/// 운동 홈: 진행 중인 프로그램 (없으면 고르러 가기)
class ProgramCard extends StatelessWidget {
  const ProgramCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([Library.I, History.I]), builder: (context, _) => _body(context));

  Widget _body(BuildContext context) {
    final ap = Library.I.program;
    final p = ap?.program;
    if (ap == null || p == null) {
      return Card2(
        onTap: () => Navigator.push(context, ProgramsScreen.route()),
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        radius: 20,
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: AppColors.lime.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
            child: const Icon(Icons.flag_rounded, color: AppColors.lime, size: 19),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('프로그램으로 운동하기', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
              SizedBox(height: 1),
              Text('5×5 · 상하체 분할 · 3분할, 몇 주짜리 계획', style: TextStyle(fontSize: 11.5, color: AppColors.sub, fontWeight: FontWeight.w600)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.sub),
        ]),
      );
    }
    final pr = progressOf(ap, History.I.records, DateTime.now());
    final next = Library.I.routine(nextRoutineId(ap, History.I.records) ?? '');
    return Card2(
      onTap: () => _manage(context, p, pr.finished),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      radius: 20,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.flag_rounded, color: AppColors.lime, size: 18),
          const SizedBox(width: 6),
          Expanded(child: Text(p.name, style: AppText.h3)),
          Text(pr.finished ? '완주! 🎉' : '${pr.week}주차 / ${p.weeks}주', style: AppText.num(13, weight: FontWeight.w800, color: AppColors.lime)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (pr.sessions / (p.weeks * p.perWeek)).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: AppColors.surface3,
            valueColor: const AlwaysStoppedAnimation(AppColors.lime),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          pr.finished ? '${pr.sessions}회 완료 · 끝내고 다음 프로그램을 골라 보세요' : '${pr.sessions}회 완료 · 다음은 ${next?.name ?? '-'}',
          style: AppText.caption.copyWith(fontSize: 12.5),
        ),
      ]),
    );
  }

  Future<void> _manage(BuildContext context, Program p, bool finished) {
    return showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            Text(p.name, style: AppText.h1),
            const SizedBox(height: 16),
            PrimaryButton('다른 프로그램 보기', icon: Icons.list_rounded, outlined: true, color: AppColors.sky, onTap: () {
              Navigator.pop(ctx);
              Navigator.push(context, ProgramsScreen.route());
            }),
            const SizedBox(height: 10),
            PrimaryButton(finished ? '프로그램 끝내기' : '프로그램 그만하기', icon: Icons.stop_rounded, outlined: true, color: AppColors.fire, onTap: () {
              Library.I.stopProgram();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('프로그램을 끝냈어요. 루틴은 그대로 남아 있어요')));
            }),
          ]),
        ),
      ),
    );
  }
}
