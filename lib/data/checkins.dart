import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/checkin.dart';
import 'mock_data.dart';

/// 출석 인증 기록 + 내 헬스장. 기기에 저장된다.
class CheckIns extends ChangeNotifier {
  CheckIns._();
  static final I = CheckIns._();

  static const _kList = 'checkins.v1';
  static const _kGym = 'gym.v1';

  /// 위치 인증 허용 반경
  static const radiusM = 200;

  List<CheckIn> list = [];
  Gym? gym;
  SharedPreferences? _prefs;

  Future<void> load(SharedPreferences prefs) async {
    _prefs = prefs;
    try {
      final l = prefs.getString(_kList);
      if (l != null) list = [for (final j in jsonDecode(l) as List) CheckIn.fromJson(j as Map<String, dynamic>)];
      final g = prefs.getString(_kGym);
      if (g != null) gym = Gym.fromJson(jsonDecode(g) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('checkins load failed: $e');
    }
    notifyListeners();
  }

  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

  CheckIn? get today {
    final d = _day(DateTime.now());
    return list.where((c) => _day(c.time) == d).firstOrNull;
  }

  /// 연속 출석 일수 (오늘 아직 안 했으면 어제까지 기준). 샘플 운동 기록도 출석으로 본다.
  int streakAt(DateTime now, {bool countToday = false}) {
    final days = {for (final c in list) _day(c.time), ...activityHistory.keys.map(_day), if (countToday) _day(now)};
    var d = _day(now);
    if (!days.contains(d)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(d)) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// 오늘 출석 기록. 이미 있으면 기존 기록 반환.
  CheckIn add({required CheckInMethod method, required String gymName, String? photoPath, int? distanceM}) {
    final existing = today;
    if (existing != null) return existing;
    final now = DateTime.now();
    final c = CheckIn(
      id: 'ci${now.microsecondsSinceEpoch}',
      time: now,
      method: method,
      gym: gymName,
      photoPath: photoPath,
      distanceM: distanceM,
      streak: streakAt(now, countToday: true),
    );
    list = [...list, c];
    _save();
    return c;
  }

  void update(CheckIn c) {
    list = [for (final x in list) x.id == c.id ? c : x];
    _save();
  }

  void setGym(Gym g) {
    gym = g;
    _prefs?.setString(_kGym, jsonEncode(g.toJson()));
    notifyListeners();
  }

  void _save() {
    _prefs?.setString(_kList, jsonEncode([for (final c in list) c.toJson()]));
    notifyListeners();
  }
}
