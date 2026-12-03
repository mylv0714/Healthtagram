import 'package:flutter/material.dart';

import '../../data/library.dart';
import '../../models/workout.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';

/// 종목 추가 / 수정 시트. 저장된 종목을 반환 (삭제·취소 시 null)
Future<Exercise?> editExerciseSheet(BuildContext context, {Exercise? ex, String? initialName, BodyPart? initialPart}) {
  return showModalBottomSheet<Exercise>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ExerciseEditor(ex: ex, initialName: initialName, initialPart: initialPart),
  );
}

class _ExerciseEditor extends StatefulWidget {
  final Exercise? ex;
  final String? initialName;
  final BodyPart? initialPart;
  const _ExerciseEditor({this.ex, this.initialName, this.initialPart});

  @override
  State<_ExerciseEditor> createState() => _ExerciseEditorState();
}

class _ExerciseEditorState extends State<_ExerciseEditor> {
  late final _name = TextEditingController(text: widget.ex?.name ?? widget.initialName ?? '');
  late BodyPart _part = widget.ex?.part ?? widget.initialPart ?? BodyPart.chest;
  late String _equip = widget.ex?.equipment ?? '덤벨';
  late int _rest = widget.ex?.restSeconds ?? 90;
  late bool _weighted = widget.ex?.weighted ?? true;
  String? _error;

  bool get _isNew => widget.ex == null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final lib = Library.I;
    if (name.isEmpty) return setState(() => _error = '이름을 입력해 주세요');
    if (lib.nameTaken(name, exceptId: widget.ex?.id)) return setState(() => _error = '같은 이름의 종목이 이미 있어요');
    final Exercise saved;
    if (_isNew) {
      saved = lib.createExercise(name: name, part: _part, equipment: _equip, restSeconds: _rest, weighted: _weighted);
    } else {
      saved = widget.ex!.copyWith(name: name, part: _part, equipment: _equip, restSeconds: _rest, weighted: _weighted);
      lib.updateExercise(saved);
    }
    Navigator.pop(context, saved);
  }

  Future<void> _delete() async {
    final ex = widget.ex!;
    final used = Library.I.usedIn(ex.id);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('${ex.name} 삭제', style: AppText.h2),
        content: Text(
          used.isEmpty ? '이 종목을 목록에서 지울까요?' : '${used.join(', ')} 루틴에서도 빠져요.\n그래도 지울까요?',
          style: AppText.body.copyWith(color: AppColors.sub),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('삭제', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok != true) return;
    Library.I.deleteExercise(ex.id);
    if (mounted) Navigator.pop(context);
  }

  String _restText(int s) => s >= 60 ? (s % 60 == 0 ? '${s ~/ 60}분' : '${s ~/ 60}분 ${s % 60}초') : '$s초';

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset > 0 ? inset : MediaQuery.viewPaddingOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: Text(_isNew ? '새 종목' : '종목 수정', style: AppText.h1)),
              if (!_isNew) RoundIcon(Icons.delete_outline_rounded, color: AppColors.fire, bg: AppColors.surface2, size: 40, onTap: _delete),
            ]),
            const SizedBox(height: 18),
            TextField(
              controller: _name,
              autofocus: _isNew && (widget.initialName ?? '').isEmpty,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _error = null),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                hintText: '예) 스미스머신 스쿼트',
                hintStyle: const TextStyle(color: AppColors.dim, fontWeight: FontWeight.w600),
                errorText: _error,
                filled: true,
                fillColor: AppColors.surface2,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 22),
            const Text('부위', style: AppText.label),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in BodyPart.values) _chip(p.label, _part == p, p.color, () => setState(() => _part = p)),
            ]),
            const SizedBox(height: 22),
            const Text('장비', style: AppText.label),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in equipments)
                _chip(e, _equip == e, AppColors.text, () => setState(() {
                      _equip = e;
                      if (e == '맨몸') _weighted = false;
                    })),
            ]),
            const SizedBox(height: 22),
            Card2(
              color: AppColors.surface2,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Expanded(child: Text('세트 사이 휴식', style: AppText.h3)),
                  _step(Icons.remove_rounded, () => setState(() => _rest = (_rest - 15).clamp(15, 600))),
                  SizedBox(
                    width: 92,
                    child: Text(_restText(_rest), textAlign: TextAlign.center, style: AppText.num(18, weight: FontWeight.w900, color: AppColors.sky)),
                  ),
                  _step(Icons.add_rounded, () => setState(() => _rest = (_rest + 15).clamp(15, 600))),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  for (final v in const [45, 60, 90, 120, 180]) ...[
                    Expanded(
                      child: Pressable(
                        onTap: () => setState(() => _rest = v),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _rest == v ? AppColors.sky.withValues(alpha: 0.18) : AppColors.surface3,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(v < 60 ? '$v초' : _restText(v).replaceAll(' ', ''),
                              style: AppText.num(12.5, weight: FontWeight.w700, color: _rest == v ? AppColors.sky : AppColors.sub)),
                        ),
                      ),
                    ),
                    if (v != 180) const SizedBox(width: 6),
                  ],
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            Card2(
              color: AppColors.surface2,
              padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('무게(kg) 기록', style: AppText.h3),
                    const SizedBox(height: 2),
                    Text(_weighted ? '세트마다 kg × 횟수로 기록' : '횟수만 기록 (맨몸·시간 운동)', style: AppText.caption),
                  ]),
                ),
                Switch(value: _weighted, onChanged: (v) => setState(() => _weighted = v)),
              ]),
            ),
            const SizedBox(height: 22),
            PrimaryButton(_isNew ? '종목 추가' : '저장', icon: Icons.check_rounded, onTap: _save),
          ]),
        ),
      ),
    );
  }

  Widget _step(IconData icon, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, size: 20),
        ),
      );

  Widget _chip(String t, bool on, Color color, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
          decoration: BoxDecoration(
            color: on ? color : AppColors.surface2,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(t, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: on ? Colors.black : AppColors.sub)),
        ),
      );
}
