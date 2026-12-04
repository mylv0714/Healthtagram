import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/backend.dart';
import '../../data/body_store.dart';
import '../../data/cloud_sync.dart';
import '../../data/community.dart';
import '../../models/body.dart';
import '../../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/post_art.dart';
import 'body_photo.dart';

/// 비포·애프터 비교: 나란히 / 밀어서 비교, 날짜 고르기, 피드에 자랑하기
class BodyCompareScreen extends StatefulWidget {
  final BodyPose pose;
  const BodyCompareScreen({super.key, required this.pose});
  static Route<void> route({BodyPose pose = BodyPose.front}) => MaterialPageRoute(builder: (_) => BodyCompareScreen(pose: pose));

  @override
  State<BodyCompareScreen> createState() => _BodyCompareScreenState();
}

class _BodyCompareScreenState extends State<BodyCompareScreen> {
  late BodyPose _pose = widget.pose;
  BodyLog? _before;
  BodyLog? _after;
  bool _slider = false;
  double _split = 0.5;

  /// 이 자세 사진이 있는 날 (오래된 순)
  List<BodyLog> get _days => [for (final l in BodyStore.I.logs.reversed) if (l.photo(_pose) != null) l];

  void _defaults() {
    final d = _days;
    _before = d.isEmpty ? null : d.first;
    _after = d.isEmpty ? null : d.last;
  }

  @override
  void initState() {
    super.initState();
    _defaults();
  }

  BodyShow? get _show {
    final a = _before, b = _after;
    if (a == null || b == null) return null;
    return BodyShow(from: a.date, to: b.date, weightFrom: a.weight, weightTo: b.weight, fatFrom: a.bodyFat, fatTo: b.bodyFat, pose: _pose.name);
  }

  @override
  Widget build(BuildContext context) {
    final days = _days;
    final show = _show;
    return Scaffold(
      appBar: AppBar(title: const Text('비포·애프터'), titleSpacing: 0),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        physics: const BouncingScrollPhysics(),
        children: [
          Row(children: [
            for (final p in BodyPose.values) ...[
              _seg(p.label, _pose == p, () => setState(() {
                    _pose = p;
                    _defaults();
                  })),
              const SizedBox(width: 6),
            ],
            const Spacer(),
            _seg(_slider ? '밀어서 비교' : '나란히', true, () => setState(() => _slider = !_slider), icon: _slider ? Icons.swipe_rounded : Icons.view_column_rounded),
          ]),
          const SizedBox(height: 12),
          if (days.length < 2 || show == null)
            Card2(
              child: Column(children: [
                const Text('📸', style: TextStyle(fontSize: 34)),
                const SizedBox(height: 8),
                Text('${_pose.label} 사진이 두 장 이상 필요해요', style: AppText.h3),
                const SizedBox(height: 4),
                const Text('다른 날 같은 자세로 한 장 더 찍어 보세요', style: AppText.caption),
              ]),
            )
          else ...[
            AspectRatio(
              aspectRatio: _slider ? 3 / 4 : 6 / 5,
              child: ClipRRect(borderRadius: BorderRadius.circular(22), child: _slider ? _sliderView() : _sideBySide()),
            ),
            const SizedBox(height: 14),
            _deltaCard(show),
            const SizedBox(height: 18),
            _picker('비포', _before!, days.where((l) => l.date.isBefore(_after!.date)).toList(), (l) => setState(() => _before = l)),
            const SizedBox(height: 12),
            _picker('애프터', _after!, days.where((l) => l.date.isAfter(_before!.date)).toList(), (l) => setState(() => _after = l)),
            const SizedBox(height: 22),
            PrimaryButton('피드에 자랑하기', icon: Icons.ios_share_rounded, gradient: AppGradients.lime, onTap: () => _share(show)),
          ],
        ],
      ),
    );
  }

  Widget _label(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(100)),
        child: Text(t, style: AppText.num(12, weight: FontWeight.w800, color: Colors.white)),
      );

  String _d(DateTime t) => '${t.month}/${t.day}';

  Widget _sideBySide() => Row(children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            BodyPhotoView(_before!, _before!.photo(_pose), cacheWidth: 700),
            Positioned(top: 10, left: 10, child: _label('비포 · ${_d(_before!.date)}')),
          ]),
        ),
        Container(width: 2, color: AppColors.bg),
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            BodyPhotoView(_after!, _after!.photo(_pose), cacheWidth: 700),
            Positioned(top: 10, right: 10, child: _label('애프터 · ${_d(_after!.date)}')),
          ]),
        ),
      ]);

  /// 한 장 위에 다른 장을 겹치고 손가락으로 경계를 밀어서 비교
  Widget _sliderView() => LayoutBuilder(builder: (context, box) {
        final x = box.maxWidth * _split;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (e) => setState(() => _split = (e.localPosition.dx / box.maxWidth).clamp(0.02, 0.98)),
          onTapDown: (e) => setState(() => _split = (e.localPosition.dx / box.maxWidth).clamp(0.02, 0.98)),
          child: Stack(fit: StackFit.expand, children: [
            BodyPhotoView(_after!, _after!.photo(_pose), cacheWidth: 1000),
            ClipRect(clipper: _LeftClip(x), child: BodyPhotoView(_before!, _before!.photo(_pose), cacheWidth: 1000)),
            Positioned(left: x - 1, top: 0, bottom: 0, child: Container(width: 2, color: Colors.white)),
            Positioned(
              left: x - 20,
              top: box.maxHeight / 2 - 20,
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 10)]),
                child: const Icon(Icons.compare_arrows_rounded, color: Colors.black),
              ),
            ),
            Positioned(top: 10, left: 10, child: _label('비포 · ${_d(_before!.date)}')),
            Positioned(top: 10, right: 10, child: _label('애프터 · ${_d(_after!.date)}')),
          ]),
        );
      });

  Widget _deltaCard(BodyShow s) {
    Widget cell(String label, double? from, double? to, String unit) {
      final d = from != null && to != null ? to - from : null;
      return Expanded(
        child: Column(children: [
          Text(label, style: AppText.caption),
          const SizedBox(height: 4),
          Text(d == null ? '-' : '${d > 0 ? '+' : d < 0 ? '−' : '±'}${d.abs().toStringAsFixed(1)}$unit',
              style: AppText.num(20, weight: FontWeight.w900, color: d == null ? AppColors.dim : (d <= 0 ? AppColors.lime : AppColors.fire))),
          const SizedBox(height: 2),
          Text(from != null && to != null ? '${from.toStringAsFixed(1)} → ${to.toStringAsFixed(1)}' : '기록 없음', style: AppText.num(11, weight: FontWeight.w600, color: AppColors.sub)),
        ]),
      );
    }

    return Card2(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Row(children: [
        Expanded(
          child: Column(children: [
            const Text('기간', style: AppText.caption),
            const SizedBox(height: 4),
            Text(s.days < 14 ? '${s.days}일' : '${s.weeks}주', style: AppText.num(20, weight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text('${_d(s.from)} → ${_d(s.to)}', style: AppText.num(11, weight: FontWeight.w600, color: AppColors.sub)),
          ]),
        ),
        Container(width: 1, height: 40, color: AppColors.line),
        cell('체중', s.weightFrom, s.weightTo, 'kg'),
        Container(width: 1, height: 40, color: AppColors.line),
        cell('체지방', s.fatFrom, s.fatTo, '%p'),
      ]),
    );
  }

  Widget _picker(String title, BodyLog sel, List<BodyLog> options, ValueChanged<BodyLog> onPick) {
    final all = {...options, sel}.toList()..sort((a, b) => a.date.compareTo(b.date));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: AppText.label),
      const SizedBox(height: 8),
      SizedBox(
        height: 92,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: all.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final l = all[i];
            final on = l.id == sel.id;
            return GestureDetector(
              onTap: () => onPick(l),
              child: Column(children: [
                Container(
                  width: 54,
                  height: 70,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: on ? AppColors.lime : Colors.transparent, width: 2)),
                  child: ClipRRect(borderRadius: BorderRadius.circular(8), child: BodyPhotoView(l, l.photo(_pose), cacheWidth: 160)),
                ),
                const SizedBox(height: 3),
                Text(_d(l.date), style: AppText.num(11, weight: FontWeight.w700, color: on ? AppColors.lime : AppColors.sub)),
              ]),
            );
          },
        ),
      ),
    ]);
  }

  Widget _seg(String t, bool on, VoidCallback onTap, {IconData? icon}) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: on ? AppColors.text : AppColors.surface2, borderRadius: BorderRadius.circular(100)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 15, color: Colors.black), const SizedBox(width: 4)],
            Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Colors.black : AppColors.sub)),
          ]),
        ),
      );

  Future<void> _share(BodyShow show) async {
    if (!Backend.I.signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('공유하려면 피드 탭에서 로그인해 주세요')));
      return;
    }
    final before = await CloudSync.I.ensureLocal(_before!, _before!.photo(_pose)!);
    final after = await CloudSync.I.ensureLocal(_after!, _after!.photo(_pose)!);
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ShareSheet(show: show, before: before, after: after),
    );
  }
}

class _LeftClip extends CustomClipper<Rect> {
  final double x;
  _LeftClip(this.x);
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, x, size.height);
  @override
  bool shouldReclip(_LeftClip old) => old.x != x;
}

/// 공유 시트: 미리보기 · 사진 포함 여부 · 글 · 크루
class _ShareSheet extends StatefulWidget {
  final BodyShow show;
  final File? before;
  final File? after;
  const _ShareSheet({required this.show, this.before, this.after});
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  late bool _photos = widget.before != null && widget.after != null;
  late final _caption = TextEditingController(text: _defaultCaption());
  late final Set<String> _crews = {if (Community.I.myCrews.isNotEmpty) Community.I.myCrews.first.id};
  bool _posting = false;

  String _defaultCaption() {
    final s = widget.show;
    final span = s.days < 14 ? '${s.days}일' : '${s.weeks}주';
    final w = s.weightDelta;
    if (w != null && w < 0) return '$span 동안 ${w.abs().toStringAsFixed(1)}kg 감량 🔥';
    if (w != null && w > 0) return '$span 동안 ${w.toStringAsFixed(1)}kg 증량 💪';
    return '$span의 변화 💪';
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    setState(() => _posting = true);
    HapticFeedback.mediumImpact();
    final err = await Community.I.postBody(
      widget.show,
      before: _photos ? widget.before : null,
      after: _photos ? widget.after : null,
      caption: _caption.text.trim(),
      crewIds: _crews.toList(),
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _posting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('피드에 몸 변화를 공유했어요 🔥')));
  }

  @override
  Widget build(BuildContext context) {
    final canPhotos = widget.before != null && widget.after != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + MediaQuery.viewPaddingOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          const Text('몸 변화 자랑하기', style: AppText.h1),
          const SizedBox(height: 14),
          Center(
            child: SizedBox(
              width: 240,
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: BodyShowArt(
                  widget.show,
                  before: _photos && widget.before != null ? FileImage(widget.before!) : null,
                  after: _photos && widget.after != null ? FileImage(widget.after!) : null,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (canPhotos)
            Card2(
              color: AppColors.surface2,
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(children: [
                const Icon(Icons.photo_library_rounded, size: 18, color: AppColors.sub),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('사진 함께 올리기', style: AppText.h3),
                    Text(_photos ? '이 두 장은 피드에서 누구나 볼 수 있어요' : '숫자 변화만 올라가요', style: AppText.caption),
                  ]),
                ),
                Switch(value: _photos, activeThumbColor: AppColors.lime, onChanged: (v) => setState(() => _photos = v)),
              ]),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _caption,
            maxLength: 500,
            maxLines: 3,
            minLines: 1,
            decoration: const InputDecoration(hintText: '한마디 남기기', counterText: ''),
          ),
          if (Community.I.myCrews.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('크루에도 올리기', style: AppText.label),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final cr in Community.I.myCrews)
                GestureDetector(
                  onTap: () => setState(() => _crews.contains(cr.id) ? _crews.remove(cr.id) : _crews.add(cr.id)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _crews.contains(cr.id) ? AppColors.lime.withValues(alpha: 0.14) : AppColors.surface2,
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(color: _crews.contains(cr.id) ? AppColors.lime : Colors.transparent),
                    ),
                    child: Text('${cr.emblem} ${cr.name}',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _crews.contains(cr.id) ? AppColors.lime : AppColors.sub)),
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 18),
          PrimaryButton(_posting ? '올리는 중…' : '공유하기', icon: Icons.send_rounded, gradient: AppGradients.lime, onTap: _posting ? null : _post),
        ]),
      ),
    );
  }
}
