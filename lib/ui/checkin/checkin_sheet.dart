import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/app_store.dart';
import '../../data/checkins.dart';
import '../../data/backend.dart';
import '../../data/community.dart';
import '../../models/checkin.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_screen.dart';
import '../widgets/common.dart';
import '../widgets/post_art.dart';

/// 오늘 출석 상태 칩. 안 했으면 "출석 인증", 했으면 "✓ 06:42 출석"
class CheckInChip extends StatelessWidget {
  const CheckInChip({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CheckIns.I,
      builder: (context, _) {
        final t = CheckIns.I.today;
        final done = t != null;
        return Pressable(
          onTap: () => checkInSheet(context),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              gradient: done ? null : AppGradients.lime,
              color: done ? AppColors.lime.withValues(alpha: 0.12) : null,
              borderRadius: BorderRadius.circular(100),
              boxShadow: done ? null : [BoxShadow(color: AppColors.lime.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 4))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(done ? Icons.verified_rounded : Icons.where_to_vote_rounded, size: 17, color: done ? AppColors.lime : Colors.black),
              const SizedBox(width: 5),
              Text(
                done ? '${t.timeText} 출석' : '출석 인증',
                style: AppText.num(13, weight: FontWeight.w800, color: done ? AppColors.lime : Colors.black),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// 출석 인증 진입점. 오늘 이미 했으면 결과(공유) 화면을 연다.
Future<void> checkInSheet(BuildContext context) async {
  final today = CheckIns.I.today;
  if (today != null && !(CheckIns.I.todayLocalOnly && Backend.I.signedIn)) return _doneSheet(context, today);
  final c = await showModalBottomSheet<CheckIn>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _MethodSheet(),
  );
  if (c != null && context.mounted) await _doneSheet(context, c, fresh: true);
}

// ═══════════════════════════════════════════ 인증 방법 선택
class _MethodSheet extends StatefulWidget {
  const _MethodSheet();
  @override
  State<_MethodSheet> createState() => _MethodSheetState();
}

class _MethodSheetState extends State<_MethodSheet> {
  bool _busy = false;
  String? _msg;
  int? _lastDistance;

  void _fail(String m, {int? distance}) => setState(() {
        _busy = false;
        _msg = m;
        _lastDistance = distance;
      });

  Future<Position?> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      _fail('휴대폰 위치(GPS)를 켜 주세요');
      return null;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      _fail('위치 권한이 있어야 헬스장 도착을 확인할 수 있어요');
      return null;
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last == null) _fail('위치를 찾지 못했어요. 창가나 입구 쪽에서 다시 시도해 주세요');
      return last;
    }
  }

  Future<void> _gps() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    final pos = await _position();
    if (pos == null || !mounted) return;
    // 부정 방지 ①: 가짜 위치(모의 위치) 앱
    if (pos.isMocked) return _fail('가짜 위치(모의 위치) 앱이 켜져 있어요.\n끄고 다시 인증해 주세요');
    var gym = CheckIns.I.gym;
    if (gym == null) {
      // 처음이면 지금 위치를 내 헬스장으로 등록
      final name = await _askGymName(context);
      if (name == null || !mounted) return _fail('헬스장을 등록하면 다음부터 도착만 해도 인증돼요');
      gym = Gym(name, pos.latitude, pos.longitude);
      await CheckIns.I.setGym(gym);
    }
    final dist = Geolocator.distanceBetween(pos.latitude, pos.longitude, gym.lat, gym.lng).round();
    if (dist > CheckIns.radiusM) {
      return _fail('${gym.name}에서 ${_km(dist)} 떨어져 있어요.\n헬스장 ${CheckIns.radiusM}m 안에서 인증할 수 있어요', distance: dist);
    }
    // 부정 방지 ②: 로그인 상태면 서버가 좌표로 거리를 다시 계산하고 시각을 정한다
    try {
      final c = await CheckIns.I.add(
        method: CheckInMethod.gps,
        gymName: gym.name,
        distanceM: dist,
        lat: pos.latitude,
        lng: pos.longitude,
        mocked: pos.isMocked,
      );
      if (mounted) Navigator.pop(context, c);
    } on CheckInError catch (e) {
      _fail(e.message, distance: e.distance);
    }
  }

  Future<void> _photo() async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      // 부정 방지 ③: 갤러리가 아닌 카메라로 지금 찍은 사진만
      final x = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1440, imageQuality: 85);
      if (x == null) return _fail('사진을 찍으면 시간 도장이 찍혀 인증돼요');
      final shot = await File(x.path).lastModified();
      if (DateTime.now().difference(shot).inMinutes.abs() > 3) return _fail('방금 찍은 사진만 인증할 수 있어요');
      final dir = await getApplicationDocumentsDirectory();
      final saved = await File(x.path).copy('${dir.path}/checkin_${DateTime.now().millisecondsSinceEpoch}.jpg');
      final c = await CheckIns.I.add(method: CheckInMethod.photo, gymName: CheckIns.I.gym?.name ?? '헬스장', photoPath: saved.path);
      if (mounted) Navigator.pop(context, c);
    } on CheckInError catch (e) {
      _fail(e.message);
    } catch (e) {
      _fail('카메라를 열 수 없어요');
    }
  }

  Future<void> _moveGymHere() async {
    setState(() => _busy = true);
    final pos = await _position();
    if (pos == null || !mounted) return;
    final name = await _askGymName(context, initial: CheckIns.I.gym?.name);
    if (name == null) return _fail('취소했어요');
    await CheckIns.I.setGym(Gym(name, pos.latitude, pos.longitude));
    if (!mounted) return;
    setState(() {
      _busy = false;
      _msg = '$name 위치를 여기로 바꿨어요. 다시 인증해 주세요';
      _lastDistance = null;
    });
  }

  static String _km(int m) => m < 1000 ? '${m}m' : '${(m / 1000).toStringAsFixed(1)}km';

  @override
  Widget build(BuildContext context) {
    final gym = CheckIns.I.gym;
    final streak = CheckIns.I.streakAt(DateTime.now());
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          Row(children: [
            const Expanded(child: Text('오늘 출석 인증', style: AppText.h1)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(color: AppColors.fire.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(100)),
              child: Text('🔥 $streak일째', style: AppText.num(13, weight: FontWeight.w800, color: AppColors.fire)),
            ),
          ]),
          const SizedBox(height: 6),
          Text('인증하면 피드와 크루 출석 랭킹에 올라가요', style: AppText.body.copyWith(color: AppColors.sub)),
          const SizedBox(height: 20),
          _MethodTile(
            method: CheckInMethod.gps,
            title: gym == null ? '위치로 인증 · 헬스장 등록' : '위치로 인증',
            desc: gym == null ? '지금 있는 곳을 내 헬스장으로 등록해요' : '${gym.name} 반경 ${CheckIns.radiusM}m 안이면 바로 인증',
            busy: _busy,
            onTap: _gps,
          ),
          const SizedBox(height: 10),
          _MethodTile(
            method: CheckInMethod.photo,
            title: '사진으로 인증',
            desc: '지금 찍은 사진에 시간·장소 도장이 찍혀요',
            busy: _busy,
            onTap: _photo,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.line)),
            child: Row(children: [
              Icon(CheckInMethod.workout.icon, color: CheckInMethod.workout.color, size: 20),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('운동을 10분 이상 하고 끝내면 자동 출석돼요', style: TextStyle(fontSize: 13, color: AppColors.sub, fontWeight: FontWeight.w600, height: 1.4)),
              ),
            ]),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _msg == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: AppColors.fire.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_msg!, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.45)),
                        if (_lastDistance != null) ...[
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: _busy ? null : _moveGymHere,
                            child: const Text('헬스장을 옮겼나요? 여기를 내 헬스장으로 →',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.lime)),
                          ),
                        ],
                      ]),
                    ),
                  ),
          ),
          if (gym != null) ...[
            const SizedBox(height: 14),
            Row(children: [
              const Icon(Icons.place_rounded, size: 15, color: AppColors.dim),
              const SizedBox(width: 4),
              Text('내 헬스장 · ${gym.name}', style: AppText.caption),
              const Spacer(),
              GestureDetector(
                onTap: _busy ? null : _moveGymHere,
                child: const Text('현재 위치로 변경', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.sub)),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  final CheckInMethod method;
  final String title;
  final String desc;
  final bool busy;
  final VoidCallback onTap;
  const _MethodTile({required this.method, required this.title, required this.desc, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = method.color;
    return Pressable(
      onTap: busy ? null : onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.withValues(alpha: 0.25)),
        ),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
            child: Icon(method.icon, color: c, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.h3),
              const SizedBox(height: 3),
              Text(desc, style: AppText.caption.copyWith(height: 1.35)),
            ]),
          ),
          busy
              ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: c))
              : Icon(Icons.chevron_right_rounded, color: c),
        ]),
      ),
    );
  }
}

Future<String?> _askGymName(BuildContext context, {String? initial}) {
  final ctrl = TextEditingController(text: initial ?? '');
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('내 헬스장 등록', style: AppText.h2),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('지금 위치를 헬스장으로 저장해요', style: AppText.body.copyWith(color: AppColors.sub)),
        const SizedBox(height: 14),
        TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          decoration: InputDecoration(
            hintText: '예) 핏라운지 강남점',
            hintStyle: const TextStyle(color: AppColors.dim),
            filled: true,
            fillColor: AppColors.surface3,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim()),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('취소', style: TextStyle(color: AppColors.sub))),
        TextButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim().isEmpty ? null : ctrl.text.trim()),
          child: const Text('등록', style: TextStyle(color: AppColors.lime, fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
}

// ═══════════════════════════════════════════ 인증 완료 → 공유
Future<void> _doneSheet(BuildContext context, CheckIn c, {bool fresh = false}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => _DoneSheet(c, fresh: fresh),
  );
}

class _DoneSheet extends StatefulWidget {
  final CheckIn c;
  final bool fresh;
  const _DoneSheet(this.c, {required this.fresh});
  @override
  State<_DoneSheet> createState() => _DoneSheetState();
}

class _DoneSheetState extends State<_DoneSheet> {
  late final _caption = TextEditingController(text: widget.c.caption.isNotEmpty ? widget.c.caption : _defaultCaption());
  late final Set<String> _crews = {...widget.c.crews.isNotEmpty ? widget.c.crews : [if (Community.I.myCrews.isNotEmpty) Community.I.myCrews.first.id]};
  bool _busy = false;
  String? _error;

  String _defaultCaption() {
    final h = widget.c.time.hour;
    final when = h < 9 ? '새벽' : (h < 12 ? '오전' : (h < 18 ? '오후' : '퇴근 후'));
    return '$when 출석 완료 💪 ${widget.c.streak}일째 개근 중';
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    if (!await AuthScreen.ensure(context)) return;
    if (CheckIns.I.todayLocalOnly) {
      // 로그인 전에 기기에만 한 인증 → 서버에 다시 인증해야 공유할 수 있다
      if (mounted) Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final c = CheckIns.I.today ?? widget.c;
    final caption = _caption.text.trim();
    final err = await Community.I.shareCheckIn(c, caption, _crews.toList());
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    CheckIns.I.update(c.copyWith(shared: true, caption: caption, crews: _crews.toList()));
    final names = [for (final id in _crews) Community.I.crew(id)?.name].whereType<String>();
    Navigator.pop(context);
    AppStore.tab.value = 2;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(names.isEmpty ? '피드에 출석 인증을 올렸어요' : '피드와 ${names.join(', ')}에 출석 인증을 올렸어요')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shared = widget.c.shared;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + MediaQuery.viewPaddingOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SheetHandle(),
            const SizedBox(height: 14),
            Text(widget.fresh ? '출석 완료! 🎉' : '오늘 출석 완료', style: AppText.h1),
            const SizedBox(height: 4),
            Text(
              shared ? '피드에 공유된 인증이에요' : '${widget.c.method.label} · ${widget.c.timeText}',
              style: AppText.body.copyWith(color: AppColors.sub),
            ),
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: MediaQuery.sizeOf(context).width * 0.62,
                child: AspectRatio(aspectRatio: 4 / 5, child: CheckInArt(widget.c)),
              ),
            ),
            if (!shared) ...[
              const SizedBox(height: 18),
              TextField(
                controller: _caption,
                maxLines: 2,
                minLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: '한마디 남기기',
                  hintStyle: const TextStyle(color: AppColors.dim),
                  filled: true,
                  fillColor: AppColors.surface2,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              if (Community.I.myCrews.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text('크루에도 인증', style: AppText.label),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final cr in Community.I.myCrews)
                  Pressable(
                    onTap: () => setState(() => _crews.contains(cr.id) ? _crews.remove(cr.id) : _crews.add(cr.id)),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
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
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppColors.fire, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 20),
              if (CheckIns.I.todayLocalOnly && Backend.I.signedIn)
                PrimaryButton('계정으로 다시 인증하기', icon: Icons.where_to_vote_rounded, gradient: AppGradients.lime, onTap: () {
                  Navigator.pop(context);
                  checkInSheet(context);
                })
              else
                PrimaryButton(
                  _busy ? '올리는 중…' : (Backend.I.signedIn ? '피드에 인증 올리기' : '로그인하고 피드에 올리기'),
                  icon: Icons.send_rounded,
                  gradient: AppGradients.lime,
                  onTap: _busy ? null : _share,
                ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('나만 보기', style: TextStyle(color: AppColors.sub, fontWeight: FontWeight.w700)),
                ),
              ),
            ] else ...[
              const SizedBox(height: 20),
              PrimaryButton('확인', onTap: () => Navigator.pop(context), outlined: true, color: AppColors.text),
            ],
          ]),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════ 피드·크루 상단 출석 배너
/// 오늘 출석 상태 + 오늘 출석한 친구들. 탭하면 인증 시트.
class CheckInBanner extends StatelessWidget {
  const CheckInBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([CheckIns.I, Community.I]),
      builder: (context, _) {
        final t = CheckIns.I.today;
        final done = t != null;
        final streak = CheckIns.I.streakAt(DateTime.now());
        final buddies = Community.I.stories;
        return Pressable(
          scale: 0.98,
          onTap: () => checkInSheet(context),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: done ? AppColors.lime.withValues(alpha: 0.35) : AppColors.line),
            ),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: done ? null : AppGradients.lime,
                  color: done ? AppColors.lime.withValues(alpha: 0.14) : null,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(done ? Icons.verified_rounded : Icons.where_to_vote_rounded, color: done ? AppColors.lime : Colors.black, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(done ? '${t.timeText} 출석 완료' : '오늘 아직 출석 전이에요', style: AppText.h3.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(
                    done
                        ? '🔥 $streak일째 · ${t.shared ? '피드에 인증했어요' : '탭해서 피드에 올리기'}'
                        : (buddies.isEmpty
                            ? (streak > 0 ? '🔥 $streak일 연속 중 · 오늘도 이어가요' : '헬스장에 도착하면 탭해서 인증해요')
                            : buddies.length == 1
                                ? '${buddies.first.name}님이 오늘 출석했어요'
                                : '${buddies.first.name} 외 ${buddies.length - 1}명이 오늘 출석했어요'),
                    style: AppText.caption,
                  ),
                ]),
              ),
              if (buddies.isNotEmpty)
              SizedBox(
                width: 26.0 + (buddies.take(3).length - 1) * 16,
                height: 26,
                child: Stack(children: [
                  for (var i = 0; i < buddies.take(3).length; i++)
                    Positioned(
                      left: i * 16.0,
                      child: Container(
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.surface, width: 2)),
                        child: GradientAvatar(buddies[i], size: 22),
                      ),
                    ),
                ]),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.dim),
            ]),
          ),
        );
      },
    );
  }
}
