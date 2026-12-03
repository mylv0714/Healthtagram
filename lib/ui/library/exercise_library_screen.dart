import 'package:flutter/material.dart';

import '../../data/library.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import 'exercise_edit_sheet.dart';

/// 종목 관리: 검색 / 부위 필터 / 부위별 목록 / 추가·수정·삭제
class ExerciseLibraryScreen extends StatefulWidget {
  const ExerciseLibraryScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const ExerciseLibraryScreen());

  @override
  State<ExerciseLibraryScreen> createState() => _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends State<ExerciseLibraryScreen> {
  BodyPart? _part;
  String _q = '';
  bool _onlyMine = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('종목 관리'),
        titleSpacing: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: RoundIcon(Icons.add_rounded, size: 40, color: Colors.black, bg: AppColors.lime, onTap: () => editExerciseSheet(context, initialPart: _part)),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Library.I,
        builder: (context, _) {
          final all = Library.I.exercises;
          final q = _q.replaceAll(' ', '');
          final list = all
              .where((e) =>
                  (_part == null || e.part == _part) &&
                  (!_onlyMine || e.custom) &&
                  (q.isEmpty || e.name.replaceAll(' ', '').contains(q)))
              .toList();
          final groups = <BodyPart, List<Exercise>>{};
          for (final e in list) {
            groups.putIfAbsent(e.part, () => []).add(e);
          }
          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: TextField(
                    onChanged: (v) => setState(() => _q = v.trim()),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      hintText: '종목 검색',
                      hintStyle: const TextStyle(color: AppColors.dim),
                      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.sub),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      _chip('전체 ${all.length}', _part == null && !_onlyMine, AppColors.text, () => setState(() {
                            _part = null;
                            _onlyMine = false;
                          })),
                      _chip('★ 내 종목', _onlyMine, AppColors.lime, () => setState(() => _onlyMine = !_onlyMine)),
                      for (final p in BodyPart.values)
                        _chip('${p.label} ${all.where((e) => e.part == p).length}', _part == p, p.color,
                            () => setState(() => _part = _part == p ? null : p)),
                    ],
                  ),
                ),
              ),
              if (list.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Text('🔍', style: TextStyle(fontSize: 40)),
                    const SizedBox(height: 10),
                    Text(_q.isEmpty ? '종목이 없어요' : "'$_q' 종목이 없어요", style: AppText.h3),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: 220,
                      child: PrimaryButton('새 종목으로 추가', icon: Icons.add_rounded, height: 50,
                          onTap: () => editExerciseSheet(context, initialName: _q, initialPart: _part)),
                    ),
                    const SizedBox(height: 80),
                  ]),
                ),
              for (final MapEntry(key: part, value: items) in groups.entries) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
                    child: Row(children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(color: part.color, shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Text(part.label, style: AppText.h3),
                      const SizedBox(width: 6),
                      Text('${items.length}', style: AppText.num(14, color: AppColors.sub)),
                    ]),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverToBoxAdapter(
                    child: Container(
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20)),
                      clipBehavior: Clip.antiAlias,
                      child: Column(children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 70, color: AppColors.line),
                          _ExerciseTile(items[i]),
                        ],
                      ]),
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          );
        },
      ),
    );
  }

  Widget _chip(String t, bool on, Color color, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? color : AppColors.surface, borderRadius: BorderRadius.circular(100)),
            child: Text(t, style: AppText.num(13, weight: FontWeight.w700, color: on ? Colors.black : AppColors.sub)),
          ),
        ),
      );
}

class _ExerciseTile extends StatelessWidget {
  final Exercise ex;
  const _ExerciseTile(this.ex);

  String _rest(int s) => s >= 60 ? (s % 60 == 0 ? '${s ~/ 60}분' : '${s ~/ 60}분 ${s % 60}초') : '$s초';

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => editExerciseSheet(context, ex: ex),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: ex.part.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Text(ex.name.characters.first, style: TextStyle(color: ex.part.color, fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(ex.name, style: AppText.h3.copyWith(fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (ex.custom) ...[const SizedBox(width: 6), const Tag('내 종목', color: AppColors.lime, fontSize: 10)],
              ]),
              const SizedBox(height: 3),
              Text('${ex.equipment} · 휴식 ${_rest(ex.restSeconds)} · ${ex.weighted ? 'kg 기록' : '횟수만'}', style: AppText.caption),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.dim),
        ]),
      ),
    );
  }
}
