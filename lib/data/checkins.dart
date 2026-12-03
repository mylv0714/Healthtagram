import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/checkin.dart';
import 'backend.dart';
import 'community.dart';
import 'history.dart';

/// 출석 인증 기록 + 내 헬스장.
/// 로그인하면 서버가 시각·거리·하루 1회를 판정하고(부정 방지), 기기에도 저장해 연속 출석을 계산한다.
class CheckIns extends ChangeNotifier {
  CheckIns._();
  static final I = CheckIns._();

  static const _kList = 'checkins.v1';
  static const _kGym = 'gym.v1';

  /// 위치 인증 허용 반경 (서버와 같은 값)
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

  /// 오늘 출석이 기기에만 있고 서버에는 없음 (로그인 전에 인증한 경우)
  bool get todayLocalOnly => today != null && today!.id.startsWith('ci');

  /// 연속 출석 일수 (오늘 아직 안 했으면 어제까지 기준). 운동 기록이 있는 날도 출석으로 본다.
  int streakAt(DateTime now, {bool countToday = false}) {
    final days = {for (final c in list) _day(c.time), ...History.I.days, if (countToday) _day(now)};
    var d = _day(now);
    if (!days.contains(d)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(d)) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// 오늘 출석. 로그인했으면 서버에 기록하고(실패 시 [CheckInError]), 아니면 기기에만.
  /// 이미 오늘 출석했으면 기존 기록을 돌려준다 (로그인 전 기기 기록은 서버에 다시 올린다).
  Future<CheckIn> add({
    required CheckInMethod method,
    required String gymName,
    String? photoPath,
    int? distanceM,
    double? lat,
    double? lng,
    bool mocked = false,
  }) async {
    final existing = today;
    if (existing != null && !(todayLocalOnly && Backend.I.signedIn)) return existing;
    final now = DateTime.now();
    final streak = streakAt(now, countToday: true);
    CheckIn c;
    if (Backend.I.signedIn) {
      c = await Community.I.insertCheckIn(
        method: method,
        gymName: gymName,
        lat: lat,
        lng: lng,
        mocked: mocked,
        photo: photoPath == null ? null : File(photoPath),
        streak: streak,
      );
    } else {
      if (mocked) throw const CheckInError('가짜 위치(모의 위치) 앱이 켜져 있어요.\n끄고 다시 인증해 주세요');
      c = CheckIn(
        id: 'ci${now.microsecondsSinceEpoch}',
        time: now,
        method: method,
        gym: gymName,
        photoPath: photoPath,
        distanceM: distanceM,
        streak: streak,
      );
    }
    list = [...list.where((x) => _day(x.time) != _day(c.time)), c];
    _save();
    return c;
  }

  void update(CheckIn c) {
    list = [for (final x in list) x.id == c.id ? c : x];
    _save();
  }

  /// 내 헬스장 저장 (로그인 상태면 서버 프로필에도 — 서버가 위치 인증 거리를 계산할 기준)
  Future<void> setGym(Gym g) async {
    gym = g;
    _prefs?.setString(_kGym, jsonEncode(g.toJson()));
    notifyListeners();
    await Backend.I.saveGym(g.name, g.lat, g.lng);
  }

  /// 로그인 직후: 서버 출석 기록을 기기 기록과 합치고, 헬스장 정보를 맞춘다
  Future<void> syncWithServer() async {
    if (!Backend.I.signedIn) return;
    try {
      final me = Backend.I.me!;
      if (gym == null && me.gymLat != null && me.gymLng != null) {
        gym = Gym(me.gymName ?? '헬스장', me.gymLat!, me.gymLng!);
        _prefs?.setString(_kGym, jsonEncode(gym!.toJson()));
      } else if (gym != null && me.gymLat == null) {
        await Backend.I.saveGym(gym!.name, gym!.lat, gym!.lng);
      }
      final server = await Community.I.myCheckIns();
      final byDay = {for (final c in list) _day(c.time): c};
      for (final s in server) {
        final local = byDay[_day(s.time)];
        // 서버 기록 우선, 기기에만 있던 사진 경로는 유지
        byDay[_day(s.time)] = local == null
            ? s
            : CheckIn(
                id: s.id,
                time: s.time,
                method: s.method,
                gym: s.gym,
                photoPath: local.photoPath,
                photoUrl: s.photoUrl,
                distanceM: s.distanceM,
                streak: local.streak,
                shared: s.shared,
                crews: local.crews,
                caption: s.caption,
              );
      }
      list = byDay.values.toList()..sort((a, b) => a.time.compareTo(b.time));
      _save();
    } catch (e) {
      debugPrint('checkin sync failed: $e');
    }
  }

  void _save() {
    _prefs?.setString(_kList, jsonEncode([for (final c in list) c.toJson()]));
    notifyListeners();
  }
}
