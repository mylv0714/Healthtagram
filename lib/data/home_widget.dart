import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'checkins.dart';
import 'history.dart';
import 'library.dart';

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// 홈 화면 위젯에 넘길 데이터. 위젯(안드로이드)은 주가 바뀌었거나 연속이 끊겼는지를 스스로 판단한다.
Map<String, dynamic> widgetPayload({
  required DateTime now,
  required Set<DateTime> activeDays,
  required int goal,
  required int streak,
  required String? next,
}) {
  final monday = History.weekStart(now);
  final days = {
    for (final d in activeDays)
      if (!d.isBefore(monday) && d.isBefore(monday.add(const Duration(days: 7)))) History.day(d).difference(monday).inDays,
  }.toList()
    ..sort();
  final last = activeDays.isEmpty ? null : activeDays.reduce((a, b) => a.isAfter(b) ? a : b);
  return {
    'weekStart': _ymd(monday),
    'days': days,
    'goal': goal,
    'streak': streak,
    'lastActive': last == null ? null : _ymd(last),
    'next': next,
  };
}

/// 기록·출석·루틴이 바뀌면 위젯을 갱신한다
class HomeWidget {
  static const _channel = MethodChannel('healthtagram/widget');
  static const _key = 'widget.data';
  static SharedPreferences? _prefs;
  static Timer? _debounce;

  static void attach(SharedPreferences prefs) {
    _prefs = prefs;
    for (final l in <Listenable>[History.I, CheckIns.I, Library.I]) {
      l.addListener(_schedule);
    }
    _schedule();
  }

  static void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _push);
  }

  static Future<void> _push() async {
    final now = DateTime.now();
    final data = widgetPayload(
      now: now,
      activeDays: {...History.I.days, for (final c in CheckIns.I.list) History.day(c.time)},
      goal: History.I.weeklyGoal,
      streak: CheckIns.I.streakAt(now),
      next: Library.I.routine(Library.I.recommendedId() ?? '')?.name,
    );
    await _prefs?.setString(_key, jsonEncode(data));
    try {
      await _channel.invokeMethod('update');
    } catch (e) {
      debugPrint('widget update failed: $e');
    }
  }
}
