import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../coach/voice_coach.dart';
import '../models/body.dart';
import '../models/history.dart';
import 'backend.dart';
import 'body_store.dart';
import 'history.dart';
import 'library.dart';

/// 동기화 결과 (화면 안내용)
class SyncResult {
  final int downloaded;
  final int uploaded;
  final bool libraryRestored;
  const SyncResult(this.downloaded, this.uploaded, this.libraryRestored);
}

/// 기기 데이터 서버 백업.
/// - 운동 기록: 기록마다 1행. 저장/삭제 즉시 반영, 로그인·앱 시작 때 서로 빠진 것을 채운다.
/// - 내 종목·루틴·코치 설정: 사람당 1행, 마지막으로 바꾼 쪽이 이긴다.
/// - 다른 계정으로 로그인한 기기의 데이터는 그 계정에 올리지 않는다 (내려받기만).
class CloudSync extends ChangeNotifier {
  CloudSync._();
  static final I = CloudSync._();

  static const _kLast = 'sync.lastAt';
  static const _kChanged = 'sync.localChangedAt';
  static const _kOwner = 'sync.owner';

  SharedPreferences? _prefs;
  late CoachSettings _settings;
  DateTime? lastSync;
  DateTime _localChangedAt = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  bool syncing = false;
  String? error;
  bool _applying = false;
  Timer? _debounce;

  SupabaseClient get _db => Backend.I.db;
  String? get _uid => Backend.I.signedIn ? Backend.I.uid : null;

  /// 이 기기 데이터의 주인과 지금 로그인한 계정이 같은가 (아직 주인이 없으면 같음으로 본다)
  bool get _sameOwner {
    final owner = _prefs?.getString(_kOwner);
    return owner == null || owner == _uid;
  }

  void attach(SharedPreferences prefs, CoachSettings settings) {
    _prefs = prefs;
    _settings = settings;
    final last = prefs.getString(_kLast);
    lastSync = last == null ? null : DateTime.tryParse(last);
    final changed = prefs.getString(_kChanged);
    if (changed != null) _localChangedAt = DateTime.tryParse(changed) ?? _localChangedAt;

    final h = History.I;
    h.onSaved = (r) => _pushRecords([r]);
    h.onDeleted = _deleteRemote;
    h.onPrefsChanged = markChanged;
    Library.I.onChanged = markChanged;
    settings.addListener(markChanged);
    BodyStore.I.onSaved = (l) => _pushBody([l]);
    BodyStore.I.onDeleted = _deleteBody;
  }

  // ───────────────────────── 눈바디 (사진은 비공개 저장소 body/{uid}/...)
  Future<void> _pushBody(List<BodyLog> logs) async {
    final uid = _uid;
    if (uid == null || !_sameOwner) return;
    for (final l in logs) {
      try {
        var log = l;
        for (final ph in l.photos) {
          if (ph.remote != null || ph.local == null || !File(ph.local!).existsSync()) continue;
          final path = '$uid/${l.id}_${ph.pose.name}_${DateTime.now().millisecondsSinceEpoch}.jpg';
          await _db.storage.from('body').upload(path, File(ph.local!), fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true));
          BodyStore.I.setRemote(l.id, ph.pose, path);
        }
        log = BodyStore.I.byId(l.id) ?? log;
        await _db.from('body_logs').upsert({
          'id': log.id,
          'day': '${log.date.year}-${log.date.month.toString().padLeft(2, '0')}-${log.date.day.toString().padLeft(2, '0')}',
          'data': log.toRemoteJson(),
        });
      } catch (e) {
        debugPrint('body backup failed: $e');
      }
    }
  }

  Future<void> _deleteBody(BodyLog l) async {
    if (_uid == null || !_sameOwner) return;
    try {
      await _db.from('body_logs').delete().eq('id', l.id);
      final paths = [for (final p in l.photos) ?p.remote];
      if (paths.isNotEmpty) await _db.storage.from('body').remove(paths);
      BodyStore.I.deleteSynced(l.id);
    } catch (e) {
      debugPrint('body delete sync failed: $e');
    }
  }

  final Map<String, Future<File?>> _downloads = {};

  /// 다른 기기에서 백업한 사진: 처음 볼 때 내려받아 기기에 저장
  Future<File?> ensureLocal(BodyLog log, BodyPhoto ph) {
    if (ph.local != null && File(ph.local!).existsSync()) return Future.value(File(ph.local!));
    final remote = ph.remote;
    if (remote == null || _uid == null) return Future.value(null);
    return _downloads.putIfAbsent(remote, () async {
      try {
        final bytes = await _db.storage.from('body').download(remote);
        final f = File('${BodyStore.I.dir.path}/${log.id}_${ph.pose.name}_dl.jpg');
        await f.writeAsBytes(bytes, flush: true);
        BodyStore.I.setLocal(log.id, ph.pose, f.path);
        return f;
      } catch (e) {
        debugPrint('body photo download failed: $e');
        return null;
      } finally {
        _downloads.remove(remote);
      }
    });
  }

  // ───────────────────────── 종목·루틴·설정
  void markChanged() {
    if (_applying) return;
    _localChangedAt = DateTime.now().toUtc();
    _prefs?.setString(_kChanged, _localChangedAt.toIso8601String());
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), _pushLibrary);
  }

  Map<String, dynamic> _settingsJson() => {
        'coach': _settings.toJson(),
        'weeklyGoal': History.I.weeklyGoal,
        'autoProgress': History.I.autoProgress,
        'program': Library.I.program?.toJson(),
      };

  Future<void> _pushLibrary() async {
    final uid = _uid;
    if (uid == null || !_sameOwner) return;
    try {
      await _db.from('user_library').upsert({
        'user_id': uid,
        'exercises': [for (final e in Library.I.exercises) e.toJson()],
        'routines': [for (final r in Library.I.routines) r.toJson()],
        'settings': _settingsJson(),
        'changed_at': _localChangedAt.toIso8601String(),
      });
    } catch (e) {
      debugPrint('library backup failed: $e');
    }
  }

  void _applyLibrary(Map<String, dynamic> row) {
    _applying = true;
    try {
      Library.I.applyRemote(exercisesJson: row['exercises'] as List?, routinesJson: row['routines'] as List?);
      final s = (row['settings'] as Map?)?.cast<String, dynamic>();
      if (s != null) {
        final coach = (s['coach'] as Map?)?.cast<String, dynamic>();
        if (coach != null) _settings.loadJson(coach);
        History.I.applyPrefs(goal: s['weeklyGoal'] as int?, auto: s['autoProgress'] as bool?);
        Library.I.applyRemoteProgram((s['program'] as Map?)?.cast<String, dynamic>());
      }
      _localChangedAt = DateTime.parse(row['changed_at'] as String).toUtc();
      _prefs?.setString(_kChanged, _localChangedAt.toIso8601String());
    } finally {
      _applying = false;
    }
  }

  // ───────────────────────── 운동 기록
  Future<void> _pushRecords(List<WorkoutRecord> recs) async {
    if (_uid == null || !_sameOwner || recs.isEmpty) return;
    try {
      for (var i = 0; i < recs.length; i += 100) {
        await _db.from('workouts').upsert([
          for (final r in recs.skip(i).take(100)) {'id': r.id, 'started_at': r.start.toUtc().toIso8601String(), 'data': r.toJson()},
        ]);
      }
    } catch (e) {
      debugPrint('workout backup failed: $e');
    }
  }

  Future<void> _deleteRemote(String id) async {
    if (_uid == null || !_sameOwner) return;
    try {
      await _db.from('workouts').delete().eq('id', id);
      History.I.deleteSynced(id);
    } catch (e) {
      debugPrint('workout delete sync failed: $e');
    }
  }

  // ───────────────────────── 전체 동기화
  /// 로그인 직후·앱 시작·'지금 백업'에서 호출. 서로 빠진 기록을 채우고 종목·설정을 맞춘다.
  Future<SyncResult?> syncAll() async {
    final uid = _uid;
    if (uid == null || syncing) return null;
    syncing = true;
    error = null;
    notifyListeners();
    var down = 0, up = 0, restored = false;
    final same = _sameOwner;
    try {
      // 1) 지웠던 기록을 서버에서도 지운다
      for (final id in History.I.pendingDeletes.toList()) {
        if (same) {
          await _db.from('workouts').delete().eq('id', id);
        }
        History.I.deleteSynced(id);
      }
      // 2) 서버 기록 내려받아 합치기
      final remote = <WorkoutRecord>[];
      for (var from = 0;; from += 1000) {
        final rows = await _db.from('workouts').select('data').eq('user_id', uid).order('started_at', ascending: true).range(from, from + 999);
        for (final r in rows) {
          try {
            remote.add(WorkoutRecord.fromJson((r['data'] as Map).cast<String, dynamic>()));
          } catch (_) {}
        }
        if (rows.length < 1000) break;
      }
      down = History.I.mergeRemote(remote);
      // 3) 서버에 없는 이 기기 기록 올리기 (같은 계정일 때만)
      if (same) {
        final have = {for (final r in remote) r.id};
        final missing = [for (final r in History.I.records) if (!have.contains(r.id)) r];
        await _pushRecords(missing);
        up = missing.length;
      }
      // 4) 눈바디: 지운 것 정리 → 서버 기록 합치기 → 빠진 것·사진 올리기
      for (final id in BodyStore.I.pendingDeletes.toList()) {
        if (same) await _db.from('body_logs').delete().eq('id', id);
        BodyStore.I.deleteSynced(id);
      }
      final bodyRows = await _db.from('body_logs').select('id, data').eq('user_id', uid);
      final remoteBody = <BodyLog>[];
      for (final r in bodyRows) {
        try {
          remoteBody.add(BodyLog.fromJson((r['data'] as Map).cast<String, dynamic>()));
        } catch (_) {}
      }
      down += BodyStore.I.mergeRemote(remoteBody);
      if (same) {
        final remoteIds = {for (final r in remoteBody) r.id};
        await _pushBody([
          for (final l in BodyStore.I.logs)
            if (!remoteIds.contains(l.id) || l.photos.any((p) => p.remote == null && p.local != null)) l,
        ]);
      }
      // 5) 종목·루틴·설정: 더 최근에 바꾼 쪽으로
      final row = await _db.from('user_library').select().eq('user_id', uid).maybeSingle();
      if (row != null && (!same || DateTime.parse(row['changed_at'] as String).isAfter(_localChangedAt))) {
        _applyLibrary(row);
        restored = true;
      } else if (same) {
        await _pushLibrary();
      }
      _prefs?.setString(_kOwner, uid);
      lastSync = DateTime.now();
      _prefs?.setString(_kLast, lastSync!.toIso8601String());
    } catch (e) {
      error = Backend.errorText(e);
      debugPrint('sync failed: $e');
    }
    syncing = false;
    notifyListeners();
    return SyncResult(down, up, restored);
  }
}
