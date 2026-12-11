import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/body_store.dart';
import '../../data/checkins.dart';
import '../../data/community.dart';
import '../../data/history.dart';
import '../../data/report.dart';
import '../../models/report.dart';
import '../../theme/app_theme.dart';
import '../auth/auth_screen.dart';
import '../widgets/common.dart';
import 'report_art.dart';

/// 지금 기기 데이터로 [weekStart] 주 리포트 만들기
WeekReport reportFor(DateTime weekStart) => buildWeekReport(
      weekStart,
      records: History.I.records,
      goal: History.I.weeklyGoal,
      checkinDays: {for (final c in CheckIns.I.list) History.day(c.time)},
      weights: BodyStore.I.weightSeries(),
      now: DateTime.now(),
    );

/// 지난주 리포트를 아직 안 봤는지 (운동 홈 배너용)
class ReportNotice {
  static const _kSeen = 'report.seenWeek';

  static DateTime get lastWeek => History.weekStart(DateTime.now()).subtract(const Duration(days: 7));

  static Future<bool> unseen() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kSeen) != lastWeek.toIso8601String() && !reportFor(lastWeek).empty;
  }

  static Future<void> markSeen(DateTime week) async {
    final p = await SharedPreferences.getInstance();
    if (!week.isBefore(History.weekStart(DateTime.now()))) return; // 진행 중인 이번 주는 '본 것'으로 치지 않음
    await p.setString(_kSeen, week.toIso8601String());
  }
}

class ReportScreen extends StatefulWidget {
  final DateTime weekStart;
  const ReportScreen({super.key, required this.weekStart});
  static Route<void> route(DateTime weekStart) => MaterialPageRoute(builder: (_) => ReportScreen(weekStart: weekStart));

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late DateTime _week = widget.weekStart;

  bool get _isThisWeek => !_week.isBefore(History.weekStart(DateTime.now()));

  void _go(int weeks) {
    setState(() => _week = _week.add(Duration(days: 7 * weeks)));
    ReportNotice.markSeen(_week);
  }

  @override
  void initState() {
    super.initState();
    ReportNotice.markSeen(_week);
  }

  @override
  Widget build(BuildContext context) {
    final r = reportFor(_week);
    return Scaffold(
      appBar: AppBar(title: const Text('주간 리포트'), titleSpacing: 0),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        physics: const BouncingScrollPhysics(),
        children: [
          Row(children: [
            IconButton(onPressed: () => _go(-1), icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(
              child: Column(children: [
                Text(_isThisWeek ? '이번 주 (진행 중)' : r.title, style: AppText.h3),
                Text(r.range, style: AppText.caption),
              ]),
            ),
            IconButton(onPressed: _isThisWeek ? null : () => _go(1), icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          const SizedBox(height: 8),
          AspectRatio(aspectRatio: 4 / 5, child: WeekReportArt(r)),
          if (r.prLines.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text('이번 주 신기록', style: AppText.h2),
            const SizedBox(height: 8),
            for (final l in r.prLines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  const Icon(Icons.emoji_events_rounded, size: 18, color: AppColors.fire),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l, style: AppText.body.copyWith(fontWeight: FontWeight.w700))),
                ]),
              ),
          ],
          if (r.topPart != null) ...[
            const SizedBox(height: 10),
            Text('가장 많이 한 부위 · ${r.topPart}', style: AppText.caption.copyWith(fontSize: 13)),
          ],
          const SizedBox(height: 22),
          PrimaryButton(
            '피드에 공유하기',
            icon: Icons.ios_share_rounded,
            gradient: r.empty ? null : AppGradients.lime,
            color: AppColors.surface2,
            textColor: r.empty ? AppColors.dim : Colors.black,
            onTap: r.empty ? null : () => _share(r),
          ),
        ],
      ),
    );
  }

  Future<void> _share(WeekReport r) async {
    if (!await AuthScreen.ensure(context)) return;
    if (!mounted) return;
    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => _ShareReport(r));
  }
}

class _ShareReport extends StatefulWidget {
  final WeekReport r;
  const _ShareReport(this.r);
  @override
  State<_ShareReport> createState() => _ShareReportState();
}

class _ShareReportState extends State<_ShareReport> {
  late final _caption = TextEditingController(text: '${widget.r.title} 리포트 📊');
  late final Set<String> _crews = {if (Community.I.myCrews.isNotEmpty) Community.I.myCrews.first.id};
  bool _posting = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    setState(() => _posting = true);
    final err = await Community.I.postReport(widget.r, _caption.text.trim(), crewIds: _crews.toList());
    if (!mounted) return;
    if (err != null) {
      setState(() => _posting = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('주간 리포트를 피드에 공유했어요 📊')));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom + MediaQuery.viewPaddingOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          const Text('리포트 공유', style: AppText.h1),
          const SizedBox(height: 12),
          TextField(controller: _caption, maxLength: 500, maxLines: 3, minLines: 1, decoration: const InputDecoration(hintText: '한마디 남기기', counterText: '')),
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
