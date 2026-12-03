import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../coach/korean_count.dart';
import '../../data/library.dart';
import '../../models/routine.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import '../workout/workout_sheets.dart';
import 'exercise_edit_sheet.dart';

/// 루틴 만들기 / 편집. 저장하면 루틴 id 를 반환한다.
class RoutineEditScreen extends StatefulWidget {
  final Routine? routine;
  const RoutineEditScreen({super.key, this.routine});

  static Route<String> route([Routine? r]) => MaterialPageRoute(builder: (_) => RoutineEditScreen(routine: r));

  @override
  State<RoutineEditScreen> createState() => _RoutineEditScreenState();
}

class _RoutineEditScreenState extends State<RoutineEditScreen> {
  late final Routine _d = widget.routine?.copy() ??
      Routine(
        id: 'r${DateTime.now().microsecondsSinceEpoch}',
        name: '',
        palette: Library.I.routines.length % routinePalettes.length,
        icon: 4,
        items: [],
      );
  late final _name = TextEditingController(text: _d.name);
  late final _sub = TextEditingController(text: _d.subtitle);
  bool _nameError = false;

  bool get _isNew => widget.routine == null;

  @override
  void dispose() {
    _name.dispose();
    _sub.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = true);
      return;
    }
    _d
      ..name = name
      ..subtitle = _sub.text.trim();
    for (final it in _d.items) {
      it.sets.removeWhere((s) => s.reps <= 0);
    }
    _d.items.removeWhere((i) => i.sets.isEmpty);
    Library.I.saveRoutine(_d);
    Navigator.pop(context, _d.id);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('${_d.name} 삭제', style: AppText.h2),
        content: Text('루틴을 지울까요? 종목은 그대로 남아요.', style: AppText.body.copyWith(color: AppColors.sub)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok != true) return;
    Library.I.deleteRoutine(_d.id);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _addExercise() async {
    final ex = await pickExercise(context);
    if (ex == null) return;
    setState(() => _d.items.add(RoutineItem(ex.id, [
          for (var i = 0; i < 3; i++) PlannedSet(ex.weighted ? 20 : 0, ex.weighted ? 10 : 15),
        ])));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? '새 루틴' : '루틴 편집'),
        titleSpacing: 0,
        actions: [
          if (!_isNew) IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded, color: AppColors.fire)),
          const SizedBox(width: 4),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PrimaryButton(_isNew ? '루틴 저장' : '변경사항 저장', icon: Icons.check_rounded, onTap: _save),
        ),
      ),
      body: ListenableBuilder(
        listenable: Library.I,
        builder: (context, _) => ReorderableListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          buildDefaultDragHandles: false,
          proxyDecorator: (child, _, _) => Material(color: Colors.transparent, child: child),
          header: _header(),
          footer: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: PrimaryButton('종목 추가', icon: Icons.add_rounded, outlined: true, color: AppColors.lime, onTap: _addExercise),
          ),
          itemCount: _d.items.length,
          onReorderItem: (a, b) => setState(() => _d.items.insert(b, _d.items.removeAt(a))),
          itemBuilder: (_, i) => _ItemCard(
            key: ObjectKey(_d.items[i]),
            index: i,
            item: _d.items[i],
            onRemove: () => setState(() => _d.items.removeAt(i)),
            onChanged: () => setState(() {}),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56,
              height: 56,
              decoration: BoxDecoration(gradient: _d.gradient, borderRadius: BorderRadius.circular(18)),
              child: Icon(_d.iconData, color: Colors.black.withValues(alpha: 0.8), size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(children: [
                TextField(
                  controller: _name,
                  autofocus: _isNew,
                  onChanged: (_) => setState(() => _nameError = false),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.4),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '루틴 이름',
                    hintStyle: const TextStyle(color: AppColors.dim),
                    errorText: _nameError ? '이름을 입력해 주세요' : null,
                    border: InputBorder.none,
                  ),
                ),
                TextField(
                  controller: _sub,
                  style: AppText.body.copyWith(color: AppColors.sub),
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: '한 줄 설명 (선택)',
                    hintStyle: TextStyle(color: AppColors.dim),
                    border: InputBorder.none,
                  ),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            for (var i = 0; i < routinePalettes.length; i++) ...[
              Pressable(
                onTap: () => setState(() => _d.palette = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: routinePalettes[i],
                    shape: BoxShape.circle,
                    border: Border.all(color: _d.palette == i ? AppColors.text : Colors.transparent, width: 2.5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < routineIcons.length; i++)
              Pressable(
                onTap: () => setState(() => _d.icon = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _d.icon == i ? AppColors.surface3 : AppColors.surface2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _d.icon == i ? AppColors.text.withValues(alpha: 0.6) : Colors.transparent),
                  ),
                  child: Icon(routineIcons[i], size: 19, color: _d.icon == i ? AppColors.text : AppColors.sub),
                ),
              ),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            const Expanded(child: Text('홈트 루틴 (헬스장 추천에서 제외)', style: AppText.caption)),
            Switch(value: _d.home, onChanged: (v) => setState(() => _d.home = v)),
          ]),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
        child: Row(children: [
          const Text('종목', style: AppText.h2),
          const SizedBox(width: 8),
          Text('${_d.items.length}개 · ${_d.setCount}세트 · 약 ${_d.estMinutes}분', style: AppText.num(13, weight: FontWeight.w600, color: AppColors.sub)),
          const Spacer(),
          if (_d.items.length > 1) const Text('≡ 끌어서 순서 변경', style: AppText.caption),
        ]),
      ),
    ]);
  }
}

class _ItemCard extends StatelessWidget {
  final int index;
  final RoutineItem item;
  final VoidCallback onRemove;
  final VoidCallback onChanged;
  const _ItemCard({super.key, required this.index, required this.item, required this.onRemove, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final ex = Library.I.exercise(item.exerciseId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(22)),
        padding: const EdgeInsets.fromLTRB(6, 10, 10, 12),
        child: Column(children: [
          Row(children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_indicator_rounded, color: AppColors.dim)),
            ),
            Expanded(
              child: GestureDetector(
                onTap: () async {
                  await editExerciseSheet(context, ex: ex);
                  onChanged();
                },
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ex.name, style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Row(children: [PartTag(ex.part, fontSize: 10), const SizedBox(width: 6), Text(ex.equipment, style: AppText.caption)]),
                ]),
              ),
            ),
            IconButton(onPressed: onRemove, icon: const Icon(Icons.close_rounded, color: AppColors.sub, size: 20)),
          ]),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(children: [
              const SizedBox(width: 34, child: Text('세트', style: AppText.label)),
              if (ex.weighted) const Expanded(child: Center(child: Text('KG', style: AppText.label))),
              const SizedBox(width: 8),
              const Expanded(child: Center(child: Text('횟수', style: AppText.label))),
              const SizedBox(width: 36),
            ]),
          ),
          for (var s = 0; s < item.sets.length; s++)
            Padding(
              key: ObjectKey(item.sets[s]),
              padding: const EdgeInsets.only(left: 12, top: 6),
              child: Row(children: [
                SizedBox(width: 34, child: Text('${s + 1}', style: AppText.num(15, color: AppColors.sub))),
                if (ex.weighted)
                  Expanded(
                    child: _NumField(
                      value: kgText(item.sets[s].kg),
                      decimal: true,
                      onChanged: (v) => item.sets[s].kg = double.tryParse(v) ?? 0,
                    ),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: _NumField(
                    value: '${item.sets[s].reps}',
                    onChanged: (v) {
                      item.sets[s].reps = int.tryParse(v) ?? 0;
                      onChanged();
                    },
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: item.sets.length > 1
                      ? IconButton(
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            item.sets.removeAt(s);
                            onChanged();
                          },
                          icon: const Icon(Icons.remove_circle_outline_rounded, size: 19, color: AppColors.dim),
                        )
                      : null,
                ),
              ]),
            ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Pressable(
              onTap: () {
                final last = item.sets.isEmpty ? PlannedSet(ex.weighted ? 20 : 0, 10) : item.sets.last.copy();
                item.sets.add(last);
                onChanged();
              },
              child: Container(
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(12)),
                child: const Text('+ 세트 추가', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.sub, fontSize: 13)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _NumField extends StatelessWidget {
  final String value;
  final bool decimal;
  final ValueChanged<String> onChanged;
  const _NumField({required this.value, this.decimal = false, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: TextFormField(
        initialValue: value,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.]' : r'[0-9]'))],
        onChanged: onChanged,
        style: AppText.num(16, weight: FontWeight.w800),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: AppColors.surface2,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        ),
      ),
    );
  }
}
