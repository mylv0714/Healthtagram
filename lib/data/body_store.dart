import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/body.dart';

/// 눈바디·체중 기록. 하루 1건 (같은 날 다시 기록하면 덮어쓰고 사진은 자세별로 교체).
/// 사진은 앱 문서 폴더 body/ 에 저장한다.
class BodyStore extends ChangeNotifier {
  BodyStore._();
  static final I = BodyStore._();

  static const _kLogs = 'body.logs.v1';
  static const _kDeleted = 'body.pendingDeletes';

  List<BodyLog> logs = []; // 최신이 먼저
  Set<String> pendingDeletes = {};
  SharedPreferences? _prefs;
  Directory? _dir;

  /// 서버 백업 연결 (CloudSync 가 등록)
  void Function(BodyLog log)? onSaved;
  void Function(BodyLog log)? onDeleted;

  Future<void> load(SharedPreferences prefs, Directory docs) async {
    _prefs = prefs;
    _dir = Directory('${docs.path}/body');
    try {
      if (!await _dir!.exists()) await _dir!.create(recursive: true);
      final raw = prefs.getString(_kLogs);
      if (raw != null) {
        logs = [for (final j in jsonDecode(raw) as List) BodyLog.fromJson((j as Map).cast<String, dynamic>())]..sort((a, b) => b.date.compareTo(a.date));
      }
      pendingDeletes = {...?prefs.getStringList(_kDeleted)};
    } catch (e) {
      debugPrint('body load failed: $e');
    }
    notifyListeners();
  }

  Directory get dir => _dir ?? Directory.systemTemp;

  static String idFor(DateTime d) => 'b${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

  BodyLog? byId(String id) => logs.where((l) => l.id == id).firstOrNull;
  BodyLog? get today => byId(idFor(DateTime.now()));
  BodyLog? get latest => logs.firstOrNull;

  /// 자세별로 가장 최근 사진 (같은 구도 가이드용). [before] 이전 날짜에서만 찾을 수 있다.
  BodyPhoto? lastPhoto(BodyPose p, {DateTime? before}) {
    for (final l in logs) {
      if (before != null && !_day(l.date).isBefore(_day(before))) continue;
      final ph = l.photo(p);
      if (ph != null && (ph.local != null || ph.remote != null)) return ph;
    }
    return null;
  }

  List<BodyLog> get withPhotos => logs.where((l) => l.photos.isNotEmpty).toList();

  /// (날짜, 값) 오래된 순
  List<(DateTime, double)> weightSeries() => [for (final l in logs.reversed) if (l.weight != null) (l.date, l.weight!)];
  List<(DateTime, double)> fatSeries() => [for (final l in logs.reversed) if (l.bodyFat != null) (l.date, l.bodyFat!)];

  /// 오늘 기록 저장. [newPhotos] 는 방금 찍은 임시 파일 (자세별).
  Future<BodyLog> saveToday({double? weight, double? bodyFat, Map<BodyPose, String> newPhotos = const {}, bool clearWeight = false, bool clearFat = false}) async {
    final now = DateTime.now();
    final id = idFor(now);
    final old = byId(id);
    final photos = {for (final p in old?.photos ?? const <BodyPhoto>[]) p.pose: p};
    for (final e in newPhotos.entries) {
      final dest = File('${dir.path}/${id}_${e.key.name}_${now.millisecondsSinceEpoch}.jpg');
      await File(e.value).copy(dest.path);
      final prev = photos[e.key]?.local;
      if (prev != null) _deleteFile(prev);
      photos[e.key] = BodyPhoto(e.key, local: dest.path); // 새 사진 → 서버 경로는 다시 올릴 때 채움
    }
    final log = (old ?? BodyLog(id: id, date: now)).copyWith(
      weight: weight,
      bodyFat: bodyFat,
      photos: [for (final p in BodyPose.values) ?photos[p]],
      clearWeight: clearWeight,
      clearFat: clearFat,
    );
    _put(log);
    onSaved?.call(log);
    return log;
  }

  void _put(BodyLog log) {
    logs = [log, ...logs.where((l) => l.id != log.id)]..sort((a, b) => b.date.compareTo(a.date));
    _save();
  }

  void delete(BodyLog log) {
    for (final p in log.photos) {
      if (p.local != null) _deleteFile(p.local!);
    }
    logs = logs.where((l) => l.id != log.id).toList();
    pendingDeletes = {...pendingDeletes, log.id};
    _prefs?.setStringList(_kDeleted, pendingDeletes.toList());
    _save();
    onDeleted?.call(log);
  }

  void deleteSynced(String id) {
    pendingDeletes = {...pendingDeletes}..remove(id);
    _prefs?.setStringList(_kDeleted, pendingDeletes.toList());
  }

  /// 사진을 서버에 올린 뒤 서버 경로 기록
  void setRemote(String id, BodyPose pose, String remote) {
    final l = byId(id);
    if (l == null) return;
    _put(l.copyWith(photos: [for (final p in l.photos) p.pose == pose ? p.copyWith(remote: remote) : p]));
  }

  /// 서버에서 내려받은 사진 파일 경로 기록
  void setLocal(String id, BodyPose pose, String local) {
    final l = byId(id);
    if (l == null) return;
    _put(l.copyWith(photos: [for (final p in l.photos) p.pose == pose ? p.copyWith(local: local) : p]));
  }

  /// 다른 기기에서 백업한 기록 합치기 (이미 있으면 빠진 서버 사진 경로만 채움). 새로 추가된 개수 반환.
  int mergeRemote(Iterable<BodyLog> remote) {
    var added = 0;
    for (final r in remote) {
      if (pendingDeletes.contains(r.id)) continue;
      final have = byId(r.id);
      if (have == null) {
        logs.add(r);
        added++;
      } else {
        final photos = {for (final p in have.photos) p.pose: p};
        for (final rp in r.photos) {
          final hp = photos[rp.pose];
          if (hp == null) {
            photos[rp.pose] = rp;
          } else if (hp.remote == null && hp.local == null) {
            photos[rp.pose] = rp;
          }
        }
        logs = [for (final l in logs) l.id == r.id ? have.copyWith(photos: [for (final p in BodyPose.values) ?photos[p]], weight: have.weight ?? r.weight, bodyFat: have.bodyFat ?? r.bodyFat) : l];
      }
    }
    logs.sort((a, b) => b.date.compareTo(a.date));
    _save();
    return added;
  }

  void _deleteFile(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  void _save() {
    _prefs?.setString(_kLogs, jsonEncode([for (final l in logs) l.toJson()]));
    notifyListeners();
  }
}
