import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/body.dart';
import '../models/checkin.dart';
import '../models/social.dart';
import 'backend.dart';
import 'notifier.dart';

/// 출석 인증이 서버에서 거절됐을 때 (사용자에게 그대로 보여줄 문구)
class CheckInError implements Exception {
  final String message;

  /// 헬스장과의 거리(m) — 너무 멀어서 거절된 경우
  final int? distance;
  const CheckInError(this.message, {this.distance});
  @override
  String toString() => message;
}

/// 피드 / 팔로우 / 크루 / 출석 — 서버 데이터
class Community extends ChangeNotifier {
  Community._();
  static final I = Community._();

  SupabaseClient get db => Backend.I.db;
  String? get uid => Backend.I.uid;

  // ───────────────────────── 상태
  int filter = 0; // 0 팔로잉, 1 전체, 2 내 크루
  List<Post> feed = [];
  bool loading = false;
  String? error;
  Set<String> following = {};
  List<Crew> crews = [];
  List<UserLite> stories = []; // 오늘 출석한 팔로잉
  final Map<String, Set<String>> _crewMembers = {};

  /// 내 크루별 이번 주 출석 랭킹
  final Map<String, List<CrewRank>> ranks = {};
  RealtimeChannel? _channel;

  List<Crew> get myCrews => crews.where((c) => c.joined).toList();
  List<Crew> get otherCrews => crews.where((c) => !c.joined).toList();

  Future<void> refresh() async {
    if (!Backend.I.signedIn) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      await Future.wait([_loadFollowing(), loadCrews()]);
      await Future.wait([loadFeed(notify: false), _loadStories(), loadRanks()]);
      _startRealtime();
    } catch (e) {
      error = Backend.errorText(e);
    }
    loading = false;
    notifyListeners();
  }

  void clear() {
    ranks.clear();
    feed = [];
    following = {};
    crews = [];
    stories = [];
    _crewMembers.clear();
    _channel?.unsubscribe();
    _channel = null;
    notifyListeners();
  }

  // ───────────────────────── 피드
  String publicUrl(String path) => db.storage.from('photos').getPublicUrl(path);

  Post _post(Map<String, dynamic> r) {
    final type = PostType.values.asNameMap()[r['type']] ?? PostType.free;
    final payload = (r['payload'] as Map?)?.cast<String, dynamic>() ?? const {};
    final photo = r['photo_path'] as String?;
    CheckIn? ci;
    if (type == PostType.checkin && payload.isNotEmpty) {
      final c = CheckIn.fromJson(payload);
      ci = CheckIn(
        id: c.id,
        time: c.time,
        method: c.method,
        gym: c.gym,
        photoUrl: photo == null ? null : publicUrl(photo),
        distanceM: c.distanceM,
        streak: c.streak,
        shared: true,
        caption: c.caption,
      );
    }
    return Post(
      id: r['id'] as String,
      user: UserLite.fromProfile(r['user_id'] as String, r['nickname'] as String, r['palette'] as int? ?? 0),
      type: type,
      createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      caption: r['caption'] as String? ?? '',
      workout: type == PostType.workout && payload.isNotEmpty ? WorkoutSummary.fromJson(payload) : null,
      checkIn: ci,
      body: type == PostType.body && payload.isNotEmpty ? BodyShow.fromJson(payload) : null,
      reactions: {'fire': r['fire'] as int? ?? 0, 'muscle': r['muscle'] as int? ?? 0, 'clap': r['clap'] as int? ?? 0},
      mine: {...((r['mine'] as List?) ?? const []).cast<String>()},
      crewIds: ((r['crew_ids'] as List?) ?? const []).cast<String>(),
    );
  }

  Future<void> loadFeed({bool notify = true}) async {
    if (!Backend.I.signedIn) return;
    try {
      var q = db.from('feed').select();
      if (filter == 0) {
        q = q.inFilter('user_id', [uid!, ...following]);
      } else if (filter == 2) {
        final ids = myCrews.map((c) => c.id).toList();
        if (ids.isEmpty) {
          feed = [];
          if (notify) notifyListeners();
          return;
        }
        q = q.overlaps('crew_ids', ids);
      }
      final rows = await q.order('created_at', ascending: false).limit(60);
      feed = [for (final r in rows) _post(r)];
      error = null;
    } catch (e) {
      error = Backend.errorText(e);
    }
    if (notify) notifyListeners();
  }

  void setFilter(int f) {
    filter = f;
    loadFeed();
  }

  Future<List<Post>> postsOf(String userId) async {
    final rows = await db.from('feed').select().eq('user_id', userId).order('created_at', ascending: false).limit(60);
    return [for (final r in rows) _post(r)];
  }

  Future<List<Post>> crewPosts(String crewId) async {
    final rows = await db.from('feed').select().contains('crew_ids', [crewId]).order('created_at', ascending: false).limit(30);
    return [for (final r in rows) _post(r)];
  }

  /// 리액션 토글 (화면은 먼저 바꾸고 서버에 반영, 실패하면 되돌림)
  Future<void> react(Post p, String kind) async {
    final on = p.mine.contains(kind);
    void flip(bool add) {
      if (add) {
        p.mine.add(kind);
        p.reactions[kind] = (p.reactions[kind] ?? 0) + 1;
      } else {
        p.mine.remove(kind);
        p.reactions[kind] = ((p.reactions[kind] ?? 1) - 1).clamp(0, 1 << 30);
      }
    }

    flip(!on);
    notifyListeners();
    try {
      if (on) {
        await db.from('reactions').delete().match({'post_id': p.id, 'user_id': uid!, 'kind': kind});
      } else {
        await db.from('reactions').insert({'post_id': p.id, 'kind': kind});
      }
    } catch (e) {
      flip(on);
      notifyListeners();
    }
  }

  Future<void> deletePost(Post p) async {
    await db.from('posts').delete().eq('id', p.id);
    final b = p.body;
    if (b != null) {
      final paths = [
        for (final u in [b.beforeUrl, b.afterUrl])
          if (u != null && u.contains('/photos/')) Uri.decodeComponent(u.substring(u.indexOf('/photos/') + 8)),
      ];
      if (paths.isNotEmpty) unawaited(db.storage.from('photos').remove(paths).then((_) {}, onError: (_) {}));
    }
    feed = feed.where((x) => x.id != p.id).toList();
    notifyListeners();
  }

  Future<void> _tagCrews(String postId, List<String> crewIds) async {
    if (crewIds.isEmpty) return;
    await db.from('post_crews').insert([for (final c in crewIds) {'post_id': postId, 'crew_id': c}]);
  }

  /// 오운완 공유
  Future<String?> postWorkout(WorkoutSummary s, String caption, {List<String> crewIds = const []}) async {
    if (!Backend.I.signedIn) return '로그인이 필요해요';
    try {
      final row = await db.from('posts').insert({'type': 'workout', 'caption': caption, 'payload': s.toJson()}).select('id').single();
      await _tagCrews(row['id'] as String, crewIds);
      await loadFeed();
      return null;
    } catch (e) {
      return Backend.errorText(e);
    }
  }

  /// 몸 변화 공유. 사진은 사용자가 고른 비포·애프터 2장만 공개 저장소에 올린다.
  Future<String?> postBody(BodyShow show, {File? before, File? after, required String caption, List<String> crewIds = const []}) async {
    if (!Backend.I.signedIn) return '로그인이 필요해요';
    final uploaded = <String>[];
    try {
      Future<String> up(File f, String tag) async {
        final path = '$uid/body_${DateTime.now().millisecondsSinceEpoch}_$tag.jpg';
        await db.storage.from('photos').upload(path, f, fileOptions: const FileOptions(contentType: 'image/jpeg'));
        uploaded.add(path);
        return publicUrl(path);
      }

      final payload = BodyShow(
        from: show.from,
        to: show.to,
        weightFrom: show.weightFrom,
        weightTo: show.weightTo,
        fatFrom: show.fatFrom,
        fatTo: show.fatTo,
        pose: show.pose,
        beforeUrl: before == null ? null : await up(before, 'before'),
        afterUrl: after == null ? null : await up(after, 'after'),
      );
      final row = await db.from('posts').insert({'type': 'body', 'caption': caption, 'payload': payload.toJson()}).select('id').single();
      await _tagCrews(row['id'] as String, crewIds);
      await loadFeed();
      return null;
    } catch (e) {
      if (uploaded.isNotEmpty) unawaited(db.storage.from('photos').remove(uploaded).then((_) {}, onError: (_) {}));
      return Backend.errorText(e);
    }
  }

  // ───────────────────────── 출석
  /// 서버에 출석 기록. 시각·거리·하루 1회는 서버가 판단한다.
  Future<CheckIn> insertCheckIn({
    required CheckInMethod method,
    required String gymName,
    double? lat,
    double? lng,
    bool mocked = false,
    File? photo,
    int streak = 1,
  }) async {
    String? path;
    try {
      if (photo != null) {
        path = '$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
        await db.storage.from('photos').upload(path, photo, fileOptions: const FileOptions(contentType: 'image/jpeg'));
      }
      final row = await db
          .from('checkins')
          .insert({
            'method': method.name,
            'gym_name': gymName,
            'lat': ?lat,
            'lng': ?lng,
            'mocked': mocked,
            'photo_path': ?path,
          })
          .select()
          .single();
      return CheckIn.fromRow(row, photoUrl: path == null ? null : publicUrl(path), localPhoto: photo?.path, streak: streak);
    } on PostgrestException catch (e) {
      if (path != null) unawaited(db.storage.from('photos').remove([path]).then((_) {}, onError: (_) {}));
      final m = e.message;
      if (m.startsWith('too_far:')) {
        final d = int.tryParse(m.substring(8)) ?? 0;
        throw CheckInError('헬스장에서 ${d < 1000 ? '${d}m' : '${(d / 1000).toStringAsFixed(1)}km'} 떨어져 있어요.\n헬스장 200m 안에서 인증할 수 있어요', distance: d);
      }
      if (m.contains('mock_location')) throw const CheckInError('가짜 위치(모의 위치) 앱이 켜져 있어요.\n끄고 다시 인증해 주세요');
      if (m.contains('gym_not_set')) throw const CheckInError('헬스장을 먼저 등록해 주세요');
      if (e.code == '23505') throw const CheckInError('오늘은 이미 출석 인증을 했어요');
      throw CheckInError(Backend.errorText(e));
    } catch (e) {
      if (e is CheckInError) rethrow;
      throw CheckInError(Backend.errorText(e));
    }
  }

  /// 오늘 출석을 피드(와 크루)에 공유
  Future<String?> shareCheckIn(CheckIn c, String caption, List<String> crewIds) async {
    if (!Backend.I.signedIn) return '로그인이 필요해요';
    try {
      final row = await db.from('checkins').update({'shared': true, 'caption': caption}).eq('id', c.id).select().single();
      final post = await db
          .from('posts')
          .insert({
            'type': 'checkin',
            'caption': caption,
            'payload': c.copyWith(shared: true, caption: caption).toJson()..remove('photo'),
            'checkin_id': c.id,
            'photo_path': row['photo_path'],
          })
          .select('id')
          .single();
      await _tagCrews(post['id'] as String, crewIds);
      await loadFeed();
      return null;
    } catch (e) {
      return Backend.errorText(e);
    }
  }

  /// 서버의 내 출석 기록 (기기를 바꿔도 연속 출석이 이어지게)
  Future<List<CheckIn>> myCheckIns() async {
    final rows = await db.from('checkins').select().eq('user_id', uid!).order('created_at', ascending: false).limit(400);
    return [
      for (final r in rows)
        CheckIn.fromRow(r, photoUrl: r['photo_path'] == null ? null : publicUrl(r['photo_path'] as String)),
    ];
  }

  // ───────────────────────── 팔로우
  Future<void> _loadFollowing() async {
    final rows = await db.from('follows').select('followee').eq('follower', uid!);
    following = {for (final r in rows) r['followee'] as String};
  }

  Future<void> toggleFollow(String userId) async {
    final on = following.contains(userId);
    on ? following.remove(userId) : following.add(userId);
    notifyListeners();
    try {
      if (on) {
        await db.from('follows').delete().match({'follower': uid!, 'followee': userId});
      } else {
        await db.from('follows').insert({'follower': uid!, 'followee': userId});
      }
      unawaited(_loadStories().then((_) => notifyListeners()));
    } catch (_) {
      on ? following.add(userId) : following.remove(userId);
      notifyListeners();
    }
  }

  /// (게시물 수, 팔로워, 팔로잉)
  Future<(int, int, int)> countsOf(String userId) async {
    final r = await Future.wait([
      db.from('posts').count(CountOption.exact).eq('user_id', userId),
      db.from('follows').count(CountOption.exact).eq('followee', userId),
      db.from('follows').count(CountOption.exact).eq('follower', userId),
    ]);
    return (r[0], r[1], r[2]);
  }

  Future<Map<String, dynamic>?> profileOf(String userId) => db.from('profiles').select().eq('id', userId).maybeSingle();

  Future<int> streakOf(String userId) async => (await db.rpc('checkin_streak', params: {'uid': userId})) as int? ?? 0;

  /// 오늘 출석을 공유한 팔로잉 (스토리 줄)
  Future<void> _loadStories() async {
    if (following.isEmpty) {
      stories = [];
      return;
    }
    final today = DateTime.now();
    final d = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final rows = await db.from('checkins').select('user_id, profiles(nickname, palette)').eq('local_date', d).inFilter('user_id', following.toList());
    stories = [
      for (final r in rows)
        UserLite.fromProfile(r['user_id'] as String, (r['profiles'] as Map)['nickname'] as String, (r['profiles'] as Map)['palette'] as int? ?? 0, today: true),
    ];
  }

  /// 사람 찾기 (닉네임)
  Future<List<UserLite>> searchUsers(String q) async {
    if (q.trim().isEmpty) return [];
    final rows = await db.from('profiles').select('id, nickname, palette').ilike('nickname', '%${q.trim()}%').neq('id', uid!).limit(20);
    return [for (final r in rows) UserLite.fromProfile(r['id'] as String, r['nickname'] as String, r['palette'] as int? ?? 0)];
  }

  // ───────────────────────── 크루
  Future<void> loadCrews() async {
    final rows = await db.from('crew_list').select().order('members', ascending: false).limit(100);
    crews = [for (final r in rows) Crew.fromRow(r)];
    final mine = myCrews.map((c) => c.id).toList();
    _crewMembers.clear();
    if (mine.isNotEmpty) {
      final ms = await db.from('crew_members').select('crew_id, user_id').inFilter('crew_id', mine);
      for (final m in ms) {
        _crewMembers.putIfAbsent(m['crew_id'] as String, () => {}).add(m['user_id'] as String);
      }
    }
  }

  Future<String?> createCrew({
    required String name,
    required CrewType type,
    required String desc,
    required String emblem,
    required int palette,
    required int weeklyTarget,
  }) async {
    try {
      await db.from('crews').insert({
        'name': name.trim(),
        'type': type.name,
        'description': desc.trim(),
        'emblem': emblem,
        'palette': palette,
        'weekly_target': weeklyTarget,
        'owner': uid!,
      });
      await loadCrews();
      await loadRanks();
      _startRealtime();
      notifyListeners();
      return null;
    } catch (e) {
      if (e.toString().contains('crews_name_key')) return '같은 이름의 크루가 이미 있어요';
      return Backend.errorText(e);
    }
  }

  Future<String?> joinCrew(Crew c) async {
    try {
      await db.from('crew_members').insert({'crew_id': c.id, 'user_id': uid!});
      await loadCrews();
      await loadRanks();
      notifyListeners();
      return null;
    } catch (e) {
      return Backend.errorText(e);
    }
  }

  Future<String?> leaveCrew(Crew c) async {
    try {
      await db.from('crew_members').delete().match({'crew_id': c.id, 'user_id': uid!});
      await loadCrews();
      notifyListeners();
      return null;
    } catch (e) {
      return Backend.errorText(e);
    }
  }

  Future<String?> updateCrew(Crew c, {int? weeklyTarget, String? desc}) async {
    try {
      await db.from('crews').update({'weekly_target': ?weeklyTarget, 'description': ?desc}).eq('id', c.id);
      await loadCrews();
      await loadRanks();
      notifyListeners();
      return null;
    } catch (e) {
      return Backend.errorText(e);
    }
  }

  Future<String?> deleteCrew(Crew c) async {
    try {
      await db.from('crews').delete().eq('id', c.id);
      await loadCrews();
      notifyListeners();
      return null;
    } catch (e) {
      return Backend.errorText(e);
    }
  }

  Crew? crew(String id) => crews.where((c) => c.id == id).firstOrNull;

  Future<List<CrewRank>> ranking(String crewId) async {
    final rows = await db.rpc('crew_week_ranking', params: {'cid': crewId}) as List;
    final list = [for (final r in rows) CrewRank.fromRow((r as Map).cast<String, dynamic>())];
    ranks[crewId] = list;
    return list;
  }

  Future<void> loadRanks() async {
    await Future.wait([for (final c in myCrews) ranking(c.id).catchError((_) => <CrewRank>[])]);
  }

  /// 이번 주 크루 출석 합계
  int weekTotal(String crewId) => (ranks[crewId] ?? const []).fold(0, (a, r) => a + r.days);

  /// 이번 주 내 순위 (없으면 0)
  int myRank(String crewId) {
    final l = ranks[crewId] ?? const [];
    final i = l.indexWhere((r) => r.user.id == uid);
    return i < 0 ? 0 : i + 1;
  }

  // ───────────────────────── 실시간: 크루원 출석 알림
  final Set<String> _notified = {};

  void _startRealtime() {
    if (_channel != null || !Backend.I.signedIn) return;
    void onRow(PostgresChangePayload p) => _onCheckIn(p.newRecord);
    _channel = db
        .channel('crew-checkins')
        .onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public', table: 'checkins', callback: onRow)
        .onPostgresChanges(event: PostgresChangeEvent.update, schema: 'public', table: 'checkins', callback: onRow)
        .subscribe();
  }

  Future<void> _onCheckIn(Map<String, dynamic> row) async {
    final user = row['user_id'] as String?;
    final id = row['id'] as String?;
    if (user == null || id == null || user == uid || row['shared'] != true || _notified.contains(id)) return;
    List<Crew> crewsOf() => [for (final e in _crewMembers.entries) if (e.value.contains(user)) crew(e.key)].whereType<Crew>().toList();
    var crewsOfUser = crewsOf();
    if (crewsOfUser.isEmpty && myCrews.isNotEmpty) {
      // 마지막으로 불러온 뒤 새로 가입한 크루원일 수 있다
      await loadCrews();
      crewsOfUser = crewsOf();
    }
    if (crewsOfUser.isEmpty) return;
    _notified.add(id);
    try {
      final p = await profileOf(user);
      final name = p?['nickname'] as String? ?? '크루원';
      final t = DateTime.parse(row['created_at'] as String).toLocal();
      final method = CheckInMethod.values.asNameMap()[row['method']]?.label ?? '출석';
      await Notifier.crew(
        '$name님이 출석했어요 🔥',
        '${crewsOfUser.first.emblem} ${crewsOfUser.first.name} · ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} · $method',
      );
      unawaited(loadFeed());
      unawaited(loadRanks().then((_) => notifyListeners()));
    } catch (e) {
      debugPrint('crew notify failed: $e');
    }
  }
}
