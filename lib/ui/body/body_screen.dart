import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/body_store.dart';
import '../../models/body.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import 'body_camera_screen.dart';
import 'body_compare_screen.dart';
import 'body_photo.dart';
import 'trend_chart.dart';

/// 몸 변화: 체중·체지방 추이 / 눈바디 사진 타임라인 / 비포·애프터 비교
class BodyScreen extends StatefulWidget {
  const BodyScreen({super.key});
  static Route<void> route() => MaterialPageRoute(builder: (_) => const BodyScreen());

  @override
  State<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends State<BodyScreen> {
  bool _fat = false;
  BodyPose _pose = BodyPose.front;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('몸 변화'), titleSpacing: 0),
      floatingActionButton: ListenableBuilder(
        listenable: BodyStore.I,
        builder: (context, _) => FloatingActionButton.extended(
          onPressed: () => bodyEntrySheet(context),
          backgroundColor: AppColors.lime,
          foregroundColor: Colors.black,
          icon: Icon(BodyStore.I.today == null ? Icons.add_a_photo_rounded : Icons.edit_rounded),
          label: Text(BodyStore.I.today == null ? '오늘 기록하기' : '오늘 기록 수정', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
      body: ListenableBuilder(
        listenable: BodyStore.I,
        builder: (context, _) {
          final b = BodyStore.I;
          final shots = [for (final l in b.withPhotos) if (l.photo(_pose) != null) l];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            physics: const BouncingScrollPhysics(),
            children: [
              Card2(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    _seg('체중', !_fat, () => setState(() => _fat = false)),
                    const SizedBox(width: 6),
                    _seg('체지방', _fat, () => setState(() => _fat = true)),
                  ]),
                  const SizedBox(height: 14),
                  TrendChart(
                    key: ValueKey(_fat),
                    data: _fat ? b.fatSeries() : b.weightSeries(),
                    color: _fat ? AppColors.sky : AppColors.lime,
                    unit: _fat ? '%' : 'kg',
                  ),
                ]),
              ),
              const SizedBox(height: 22),
              Row(children: [
                const Text('눈바디', style: AppText.h2),
                const SizedBox(width: 8),
                Text('${b.withPhotos.length}일', style: AppText.num(14, color: AppColors.sub)),
                const Spacer(),
                if (shots.length >= 2)
                  Pressable(
                    onTap: () => Navigator.push(context, BodyCompareScreen.route(pose: _pose)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(gradient: AppGradients.lime, borderRadius: BorderRadius.circular(100)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.compare_rounded, size: 16, color: Colors.black),
                        SizedBox(width: 4),
                        Text('비포·애프터', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.black)),
                      ]),
                    ),
                  ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                for (final p in BodyPose.values) ...[
                  _seg(p.label, _pose == p, () => setState(() => _pose = p)),
                  const SizedBox(width: 6),
                ],
              ]),
              const SizedBox(height: 12),
              if (shots.isEmpty)
                Card2(
                  child: Column(children: [
                    const Text('📸', style: TextStyle(fontSize: 34)),
                    const SizedBox(height: 8),
                    Text('${_pose.label} 사진이 아직 없어요', style: AppText.h3),
                    const SizedBox(height: 4),
                    const Text('같은 자리·같은 자세로 꾸준히 찍으면\n작은 변화도 눈에 보여요', textAlign: TextAlign.center, style: AppText.caption),
                  ]),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 3 / 4.6),
                  itemCount: shots.length,
                  itemBuilder: (_, i) {
                    final l = shots[i];
                    return GestureDetector(
                      onTap: () => _detail(context, l),
                      child: Column(children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox.expand(child: BodyPhotoView(l, l.photo(_pose), cacheWidth: 360)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('${l.date.month}/${l.date.day}${l.weight != null ? ' · ${l.weight!.toStringAsFixed(1)}' : ''}',
                            style: AppText.num(11, weight: FontWeight.w700, color: AppColors.sub)),
                      ]),
                    );
                  },
                ),
              const SizedBox(height: 22),
              const Text('기록', style: AppText.h2),
              const SizedBox(height: 10),
              if (b.logs.isEmpty) const Text('아직 기록이 없어요', style: AppText.caption),
              for (final l in b.logs.take(30))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card2(
                    onTap: () => _detail(context, l),
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    radius: 18,
                    child: Row(children: [
                      Text('${l.date.month}월 ${l.date.day}일', style: AppText.h3.copyWith(fontSize: 15)),
                      const Spacer(),
                      if (l.weight != null) Text('${l.weight!.toStringAsFixed(1)}kg', style: AppText.num(14, weight: FontWeight.w800)),
                      if (l.bodyFat != null) ...[
                        const SizedBox(width: 10),
                        Text('${l.bodyFat!.toStringAsFixed(1)}%', style: AppText.num(14, weight: FontWeight.w800, color: AppColors.sky)),
                      ],
                      const SizedBox(width: 10),
                      Icon(Icons.photo_camera_rounded, size: 16, color: l.photos.isEmpty ? AppColors.line : AppColors.sub),
                      Text(' ${l.photos.length}', style: AppText.num(12, weight: FontWeight.w700, color: AppColors.sub)),
                    ]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _seg(String t, bool on, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: on ? AppColors.text : AppColors.surface2, borderRadius: BorderRadius.circular(100)),
          child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Colors.black : AppColors.sub)),
        ),
      );

  void _detail(BuildContext context, BodyLog l) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SheetHandle(),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('${l.date.year}.${l.date.month}.${l.date.day}', style: AppText.h1)),
              RoundIcon(Icons.delete_outline_rounded, size: 40, color: AppColors.fire, bg: AppColors.surface2, onTap: () async {
                final ok = await showDialog<bool>(
                  context: ctx,
                  builder: (d) => AlertDialog(
                    backgroundColor: AppColors.surface2,
                    title: const Text('기록 삭제', style: AppText.h2),
                    content: Text('이 날의 체중과 사진을 지울까요? 백업에서도 지워져요.', style: AppText.body.copyWith(color: AppColors.sub)),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
                      TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('삭제', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800))),
                    ],
                  ),
                );
                if (ok == true) {
                  BodyStore.I.delete(l);
                  if (ctx.mounted) Navigator.pop(ctx);
                }
              }),
            ]),
            const SizedBox(height: 4),
            Text(
              [if (l.weight != null) '체중 ${l.weight!.toStringAsFixed(1)}kg', if (l.bodyFat != null) '체지방 ${l.bodyFat!.toStringAsFixed(1)}%'].join(' · '),
              style: AppText.body.copyWith(color: AppColors.sub),
            ),
            const SizedBox(height: 12),
            if (l.photos.isNotEmpty)
              SizedBox(
                height: 300,
                child: Row(children: [
                  for (final p in l.photos) ...[
                    Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox.expand(child: BodyPhotoView(l, p, cacheWidth: 600)))),
                    if (p != l.photos.last) const SizedBox(width: 6),
                  ],
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════ 오늘 기록 (체중·체지방·사진)
Future<void> bodyEntrySheet(BuildContext context) {
  return showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const _BodyEntry());
}

class _BodyEntry extends StatefulWidget {
  const _BodyEntry();
  @override
  State<_BodyEntry> createState() => _BodyEntryState();
}

class _BodyEntryState extends State<_BodyEntry> {
  late final BodyLog? _today = BodyStore.I.today;
  late double? _weight = _today?.weight ?? BodyStore.I.latest?.weight ?? 70;
  late double? _fat = _today?.bodyFat ?? BodyStore.I.latest?.bodyFat;
  final Map<BodyPose, String> _new = {};
  bool _saving = false;

  Future<void> _shoot(BodyPose p) async {
    final path = await BodyCameraScreen.open(context, p);
    if (path != null) setState(() => _new[p] = path);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await BodyStore.I.saveToday(weight: _weight, bodyFat: _fat, newPhotos: _new, clearFat: _fat == null);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('오늘 몸 기록을 저장했어요 💪')));
  }

  Future<void> _typeValue({required bool fat}) async {
    final c = TextEditingController(text: ((fat ? _fat : _weight) ?? 0).toStringAsFixed(1));
    final v = await showDialog<double?>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: AppColors.surface2,
        title: Text(fat ? '체지방률 (%)' : '체중 (kg)', style: AppText.h2),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          style: AppText.num(24, weight: FontWeight.w900),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
          TextButton(onPressed: () => Navigator.pop(d, double.tryParse(c.text)), child: const Text('확인', style: TextStyle(color: AppColors.lime, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (v != null && v > 0 && v < 400) setState(() => fat ? _fat = v : _weight = v);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          const Text('오늘 몸 기록', style: AppText.h1),
          const SizedBox(height: 4),
          Text('아침 공복, 같은 시간에 재면 변화가 정확해요', style: AppText.caption.copyWith(fontSize: 13)),
          const SizedBox(height: 18),
          _stepper('체중', _weight, 'kg', AppColors.lime, (d) => setState(() => _weight = ((_weight ?? 70) + d).clamp(20, 300)), () => _typeValue(fat: false)),
          const SizedBox(height: 10),
          _stepper('체지방', _fat, '%', AppColors.sky, (d) => setState(() => _fat = ((_fat ?? 20) + d).clamp(2, 70)), () => _typeValue(fat: true),
              onClear: _fat == null ? null : () => setState(() => _fat = null)),
          const SizedBox(height: 18),
          const Text('눈바디 사진 (선택)', style: AppText.label),
          const SizedBox(height: 8),
          Row(children: [
            for (final p in BodyPose.values) ...[
              Expanded(child: _slot(p)),
              if (p != BodyPose.back) const SizedBox(width: 8),
            ],
          ]),
          const SizedBox(height: 8),
          const Row(children: [
            Icon(Icons.lock_rounded, size: 13, color: AppColors.dim),
            SizedBox(width: 4),
            Expanded(child: Text('사진은 나만 볼 수 있어요 (공유할 때 고른 것만 공개)', style: TextStyle(fontSize: 11.5, color: AppColors.dim, fontWeight: FontWeight.w600))),
          ]),
          const SizedBox(height: 18),
          PrimaryButton(_saving ? '저장 중…' : '저장', icon: Icons.check_rounded, gradient: AppGradients.lime, onTap: _saving ? null : _save),
        ]),
      ),
    );
  }

  Widget _stepper(String label, double? v, String unit, Color color, ValueChanged<double> step, VoidCallback type, {VoidCallback? onClear}) {
    return Card2(
      color: AppColors.surface2,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(children: [
        SizedBox(width: 56, child: Text(label, style: AppText.h3)),
        IconButton(onPressed: () => step(-0.1), icon: const Icon(Icons.remove_rounded)),
        Expanded(
          child: GestureDetector(
            onTap: type,
            child: Text(v == null ? '-' : '${v.toStringAsFixed(1)} $unit', textAlign: TextAlign.center, style: AppText.num(22, weight: FontWeight.w900, color: v == null ? AppColors.dim : color)),
          ),
        ),
        IconButton(onPressed: () => step(0.1), icon: const Icon(Icons.add_rounded)),
        // 지우기 칸은 항상 자리를 잡아 두 줄의 숫자 위치를 맞춘다
        SizedBox(width: 40, child: onClear == null ? null : IconButton(onPressed: onClear, icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.dim))),
      ]),
    );
  }

  Widget _slot(BodyPose p) {
    final existing = _today?.photo(p);
    final fresh = _new[p];
    return Pressable(
      onTap: () => _shoot(p),
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(fit: StackFit.expand, children: [
            if (fresh != null)
              Image.file(File(fresh), fit: BoxFit.cover, cacheWidth: 300)
            else if (existing != null)
              BodyPhotoView(_today!, existing, cacheWidth: 300)
            else
              Container(
                decoration: BoxDecoration(color: AppColors.surface2, border: Border.all(color: AppColors.line)),
                child: const Icon(Icons.add_a_photo_rounded, color: AppColors.sub),
              ),
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(100)),
                child: Text(p.label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
