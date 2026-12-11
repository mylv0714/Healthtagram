import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'checkins.dart';
import 'history.dart';
import 'library.dart';
import 'notifier.dart';

/// 예약할 알림 한 건
class ReminderItem {
  final DateTime at;
  final String title;
  final String body;
  const ReminderItem(this.at, this.title, this.body);
}

/// 앞으로 7일 매일 [hour]:[minute] 운동 알림. 지난 시각과 이미 운동한 오늘은 뺀다.
/// 연속 출석 일수는 오늘 알림에만 쓴다 (내일부터는 오늘 운동 여부에 따라 달라지므로 다시 예약할 때 채운다).
List<ReminderItem> reminderPlan({
  required DateTime now,
  required int hour,
  required int minute,
  required bool doneToday,
  required int streak,
  required String? next,
}) {
  final out = <ReminderItem>[];
  for (var d = 0; d < 7; d++) {
    final at = DateTime(now.year, now.month, now.day + d, hour, minute);
    if (!at.isAfter(now)) continue;
    if (d == 0 && doneToday) continue;
    final body = next != null ? '오늘은 $next · 코치가 같이 세어 줄게요' : '코치가 같이 세어 줄게요. 가볍게라도 시작해 봐요';
    final title = d == 0 && streak > 0 ? '🔥 $streak일 연속 출석 중! 오늘도 이어가요' : '💪 운동할 시간이에요';
    out.add(ReminderItem(at, title, body));
  }
  return out;
}

/// 운동 알림 설정 + 예약 (기록·출석·루틴이 바뀌면 다시 예약)
class Reminder extends ChangeNotifier {
  Reminder._();
  static final I = Reminder._();

  static const _key = 'reminder.v1';
  static const _baseId = 500;

  bool on = false;
  int hour = 19;
  int minute = 0;
  SharedPreferences? _prefs;
  Timer? _debounce;

  void attach(SharedPreferences prefs) {
    _prefs = prefs;
    try {
      final raw = prefs.getString(_key);
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        on = j['on'] as bool? ?? false;
        hour = j['h'] as int? ?? 19;
        minute = j['m'] as int? ?? 0;
      }
    } catch (e) {
      debugPrint('reminder load failed: $e');
    }
    for (final l in <Listenable>[History.I, CheckIns.I, Library.I]) {
      l.addListener(_schedule);
    }
    _schedule();
  }

  Future<void> set({bool? on, int? hour, int? minute}) async {
    this.on = on ?? this.on;
    this.hour = hour ?? this.hour;
    this.minute = minute ?? this.minute;
    await _prefs?.setString(_key, jsonEncode({'on': this.on, 'h': this.hour, 'm': this.minute}));
    notifyListeners();
    if (this.on) await Notifier.requestPermission();
    await _reschedule();
  }

  String get timeLabel => '${hour < 12 ? '오전' : '오후'} ${hour % 12 == 0 ? 12 : hour % 12}:${minute.toString().padLeft(2, '0')}';

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), _reschedule);
  }

  Future<void> _reschedule() async {
    for (var i = 0; i < 7; i++) {
      await Notifier.cancel(_baseId + i);
    }
    if (!on) return;
    final now = DateTime.now();
    final today = History.day(now);
    final plan = reminderPlan(
      now: now,
      hour: hour,
      minute: minute,
      doneToday: History.I.days.contains(today) || CheckIns.I.today != null,
      streak: CheckIns.I.streakAt(now),
      next: Library.I.routine(Library.I.recommendedId() ?? '')?.name,
    );
    for (var i = 0; i < plan.length; i++) {
      await Notifier.scheduleReminder(_baseId + i, plan[i].at, plan[i].title, plan[i].body);
    }
  }
}
