import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/community.dart';
import '../../models/social.dart';
import '../../theme/app_theme.dart';
import '../profile/user_screen.dart';
import '../widgets/common.dart';

/// 번개 카드: 언제 · 어디 · 몇 명 · 참여 버튼
class MeetupCard extends StatelessWidget {
  final Meetup m;
  final bool showCrew;
  const MeetupCard(this.m, {super.key, this.showCrew = true});

  @override
  Widget build(BuildContext context) {
    final soon = m.startsAt.difference(DateTime.now()).inMinutes;
    return Card2(
      onTap: () => meetupDetailSheet(context, m),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      radius: 20,
      child: Row(children: [
        // 날짜 블록
        Container(
          width: 58,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            gradient: m.started ? null : AppGradients.lime,
            color: m.started ? AppColors.surface2 : null,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(children: [
            Text(m.whenLabel.split(' ').first, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: m.started ? AppColors.sub : Colors.black)),
            Text(m.whenLabel.split(' ').last, style: AppText.num(15, weight: FontWeight.w900, color: m.started ? AppColors.text : Colors.black)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (m.started)
                const Padding(padding: EdgeInsets.only(right: 6), child: Tag('진행 중', color: AppColors.fire, fontSize: 10.5))
              else if (soon <= 60)
                Padding(padding: const EdgeInsets.only(right: 6), child: Tag('$soon분 뒤', color: AppColors.fire, fontSize: 10.5)),
              Expanded(child: Text(m.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.h3.copyWith(fontSize: 15.5))),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              const Icon(Icons.place_rounded, size: 13, color: AppColors.sub),
              const SizedBox(width: 2),
              Expanded(child: Text(m.place, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption)),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              Text(m.started ? '출석 ${m.attendedCount}/${m.joinedCount}명' : '${m.joinedCount}/${m.capacity}명',
                  style: AppText.num(12, weight: FontWeight.w800, color: m.full && !m.started ? AppColors.fire : AppColors.lime)),
              if (showCrew && m.crewName != null) ...[
                const SizedBox(width: 6),
                Flexible(child: Text('${m.crewEmblem ?? ''} ${m.crewName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontSize: 12))),
              ] else if (m.crewId == null) ...[
                const SizedBox(width: 6),
                Text('누구나', style: AppText.caption.copyWith(fontSize: 12)),
              ],
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        if (m.joined)
          const Icon(Icons.check_circle_rounded, color: AppColors.lime, size: 24)
        else
          Icon(Icons.chevron_right_rounded, color: m.full ? AppColors.dim : AppColors.sub),
      ]),
    );
  }
}

// ═══════════════════════════════════════════ 번개 상세
Future<void> meetupDetailSheet(BuildContext context, Meetup m) {
  return showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => _MeetupDetail(m));
}

class _MeetupDetail extends StatefulWidget {
  final Meetup m;
  const _MeetupDetail(this.m);
  @override
  State<_MeetupDetail> createState() => _MeetupDetailState();
}

class _MeetupDetailState extends State<_MeetupDetail> {
  late Meetup _m = widget.m;
  List<(UserLite, bool)>? _members;
  bool _busy = false;

  bool get _host => _m.host.id == Community.I.uid;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final r = await Future.wait([Community.I.meetupById(_m.id), Community.I.meetupMembers(_m.id)]);
      if (!mounted) return;
      setState(() {
        if (r[0] != null) _m = r[0] as Meetup;
        _members = r[1] as List<(UserLite, bool)>;
      });
    } catch (_) {}
  }

  Future<void> _run(Future<String?> Function() f, String done, {bool close = false}) async {
    setState(() => _busy = true);
    HapticFeedback.mediumImpact();
    final err = await f();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? done)));
    if (err == null && close) {
      Navigator.pop(context);
    } else {
      _reload();
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: AppColors.surface2,
        title: const Text('번개 취소', style: AppText.h2),
        content: Text('참여한 사람들에게서도 사라져요. 취소할까요?', style: AppText.body.copyWith(color: AppColors.sub)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('닫기', style: TextStyle(color: AppColors.sub))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('번개 취소', style: TextStyle(color: AppColors.fire, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    if (ok == true) await _run(() => Community.I.cancelMeetup(_m), '번개를 취소했어요', close: true);
  }

  @override
  Widget build(BuildContext context) {
    final m = _m;
    final members = _members;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          Row(children: [
            Tag(m.crewName != null ? '${m.crewEmblem ?? ''} ${m.crewName}' : '누구나 참여', color: AppColors.violet, fontSize: 11.5),
            const Spacer(),
            if (_host) RoundIcon(Icons.delete_outline_rounded, size: 38, color: AppColors.fire, bg: AppColors.surface2, onTap: _busy ? null : _cancel),
          ]),
          const SizedBox(height: 10),
          Text('⚡ ${m.title}', style: AppText.h1),
          const SizedBox(height: 14),
          _info(Icons.schedule_rounded, m.whenLabel, m.started ? '진행 중' : null),
          _info(Icons.place_rounded, m.place, null),
          _info(Icons.group_rounded, '${m.joinedCount}/${m.capacity}명', m.full ? '마감' : '${m.left}자리 남음'),
          if (m.started) _info(Icons.where_to_vote_rounded, '출석 인증 ${m.attendedCount}/${m.joinedCount}명', null),
          if (m.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: Card2(color: AppColors.surface2, padding: const EdgeInsets.all(14), radius: 16, child: Text(m.note, style: AppText.body))),
          ],
          const SizedBox(height: 16),
          const Text('참여자', style: AppText.label),
          const SizedBox(height: 2),
          Text('번개 시간 앞뒤(1시간 전~3시간 후)에 출석 인증하면 ✓ 참석으로 표시돼요', style: AppText.caption.copyWith(fontSize: 11.5)),
          const SizedBox(height: 10),
          if (members == null)
            const SizedBox(height: 56, child: Center(child: CircularProgressIndicator(color: AppColors.lime, strokeWidth: 2)))
          else
            Wrap(spacing: 12, runSpacing: 10, children: [
              for (final (u, attended) in members)
                GestureDetector(
                  onTap: () => Navigator.push(context, UserScreen.route(u)),
                  child: SizedBox(
                    width: 56,
                    child: Column(children: [
                      Stack(clipBehavior: Clip.none, children: [
                        GradientAvatar(u, size: 44),
                        if (u.id == m.host.id)
                          const Positioned(right: -4, top: -6, child: Text('👑', style: TextStyle(fontSize: 15))),
                        if (attended)
                          Positioned(
                            right: -3,
                            bottom: -3,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.lime, border: Border.all(color: AppColors.surface, width: 2)),
                              child: const Icon(Icons.check_rounded, size: 11, color: Colors.black),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 4),
                      Text(u.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(fontSize: 11.5)),
                    ]),
                  ),
                ),
            ]),
          const SizedBox(height: 22),
          if (_host)
            const SizedBox.shrink()
          else if (m.joined)
            PrimaryButton(_busy ? '처리 중…' : '참여 취소', outlined: true, color: AppColors.sub, onTap: _busy ? null : () => _run(() => Community.I.leaveMeetup(m), '참여를 취소했어요'))
          else
            PrimaryButton(
              m.started ? '이미 시작했어요' : m.full ? '정원이 다 찼어요' : (_busy ? '처리 중…' : '나도 갈래요'),
              icon: m.started || m.full ? null : Icons.bolt_rounded,
              gradient: m.started || m.full ? null : AppGradients.lime,
              color: AppColors.surface2,
              textColor: m.started || m.full ? AppColors.dim : Colors.black,
              onTap: m.started || m.full || _busy ? null : () => _run(() => Community.I.joinMeetup(m), '번개에 참여했어요 ⚡'),
            ),
        ]),
      ),
    );
  }

  Widget _info(IconData icon, String text, String? trailing) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.sub),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.body.copyWith(fontWeight: FontWeight.w700))),
          if (trailing != null) Text(trailing, style: AppText.caption.copyWith(color: AppColors.lime, fontWeight: FontWeight.w800)),
        ]),
      );
}

// ═══════════════════════════════════════════ 번개 만들기
Future<void> createMeetupSheet(BuildContext context, {Crew? crew}) {
  return showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => _CreateMeetup(crew: crew));
}

class _CreateMeetup extends StatefulWidget {
  final Crew? crew;
  const _CreateMeetup({this.crew});
  @override
  State<_CreateMeetup> createState() => _CreateMeetupState();
}

class _CreateMeetupState extends State<_CreateMeetup> {
  final _title = TextEditingController();
  final _place = TextEditingController();
  final _note = TextEditingController();
  late String? _crewId = widget.crew?.id ?? Community.I.myCrews.firstOrNull?.id;
  int _day = 0; // 0 오늘, 1 내일, 2 모레
  late TimeOfDay _time = _defaultTime();
  int _capacity = 4;
  bool _saving = false;

  /// 지금부터 1시간 뒤를 30분 단위로 올림
  static TimeOfDay _defaultTime() {
    final t = DateTime.now().add(const Duration(hours: 1));
    final r = t.minute == 0 ? t : t.minute <= 30 ? DateTime(t.year, t.month, t.day, t.hour, 30) : DateTime(t.year, t.month, t.day, t.hour + 1);
    return TimeOfDay(hour: r.hour, minute: r.minute);
  }

  DateTime get _when {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day + _day, _time.hour, _time.minute);
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _time,
      builder: (c, child) => Theme(
        data: Theme.of(c).copyWith(colorScheme: Theme.of(c).colorScheme.copyWith(primary: AppColors.lime, onPrimary: Colors.black)),
        child: child!,
      ),
    );
    if (t != null) setState(() => _time = t);
  }

  Future<void> _save() async {
    final title = _title.text.trim(), place = _place.text.trim();
    String? err;
    if (title.isEmpty) err = '무슨 번개인지 적어 주세요';
    if (err == null && place.isEmpty) err = '모일 장소를 적어 주세요';
    if (err == null && _when.isBefore(DateTime.now())) err = '이미 지난 시각이에요';
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    setState(() => _saving = true);
    final e = await Community.I.createMeetup(crewId: _crewId, title: title, place: place, startsAt: _when, capacity: _capacity, note: _note.text);
    if (!mounted) return;
    if (e != null) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e)));
      return;
    }
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_crewId != null ? '번개를 열었어요 · 크루원에게 알림이 가요 ⚡' : '번개를 열었어요 ⚡')));
  }

  Widget _chip(String t, bool on, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: on ? AppColors.lime.withValues(alpha: 0.14) : AppColors.surface2,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: on ? AppColors.lime : Colors.transparent),
          ),
          child: Text(t, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: on ? AppColors.lime : AppColors.sub)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final crews = Community.I.myCrews;
    final hm = '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + MediaQuery.viewPaddingOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          const Text('⚡ 번개 열기', style: AppText.h1),
          const SizedBox(height: 4),
          Text('같이 운동할 사람을 바로 모아요', style: AppText.caption.copyWith(fontSize: 13)),
          const SizedBox(height: 18),
          TextField(controller: _title, maxLength: 40, textInputAction: TextInputAction.next, decoration: const InputDecoration(hintText: '예) 하체 같이 조져요, 3대 측정 번개', counterText: '')),
          const SizedBox(height: 10),
          TextField(
            controller: _place,
            maxLength: 60,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(hintText: '장소  예) 강남 OO짐 2층', counterText: '', prefixIcon: Icon(Icons.place_rounded, size: 20)),
          ),
          const SizedBox(height: 16),
          const Text('언제', style: AppText.label),
          const SizedBox(height: 8),
          Row(children: [
            for (final (i, t) in const ['오늘', '내일', '모레'].indexed) ...[
              _chip(t, _day == i, () => setState(() => _day = i)),
              const SizedBox(width: 6),
            ],
            const Spacer(),
            Pressable(
              onTap: _pickTime,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(100)),
                child: Row(children: [
                  const Icon(Icons.schedule_rounded, size: 16, color: AppColors.lime),
                  const SizedBox(width: 6),
                  Text(hm, style: AppText.num(17, weight: FontWeight.w900)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            const Text('정원', style: AppText.label),
            const Spacer(),
            IconButton(onPressed: _capacity > 2 ? () => setState(() => _capacity--) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
            SizedBox(width: 54, child: Text('$_capacity명', textAlign: TextAlign.center, style: AppText.num(18, weight: FontWeight.w900))),
            IconButton(onPressed: _capacity < 50 ? () => setState(() => _capacity++) : null, icon: const Icon(Icons.add_circle_outline_rounded)),
          ]),
          const SizedBox(height: 8),
          const Text('누구에게', style: AppText.label),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in crews) _chip('${c.emblem} ${c.name}', _crewId == c.id, () => setState(() => _crewId = c.id)),
            _chip('🌏 누구나', _crewId == null, () => setState(() => _crewId = null)),
          ]),
          const SizedBox(height: 12),
          TextField(controller: _note, maxLength: 200, maxLines: 3, minLines: 1, decoration: const InputDecoration(hintText: '한마디 (선택)  예) 초보 환영, 끝나고 닭가슴살', counterText: '')),
          const SizedBox(height: 18),
          PrimaryButton(_saving ? '여는 중…' : '번개 열기', icon: Icons.bolt_rounded, gradient: AppGradients.lime, onTap: _saving ? null : _save),
        ]),
      ),
    );
  }
}
