import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/social.dart';
import 'backend_config.dart';

/// 내 프로필 (서버 profiles 행)
class Profile {
  final String id;
  final String nickname;
  final String bio;
  final int palette;
  final String? gymName;
  final double? gymLat;
  final double? gymLng;

  const Profile({required this.id, required this.nickname, this.bio = '', this.palette = 0, this.gymName, this.gymLat, this.gymLng});

  UserLite get lite => UserLite.fromProfile(id, nickname, palette);

  factory Profile.fromRow(Map<String, dynamic> r) => Profile(
        id: r['id'] as String,
        nickname: r['nickname'] as String,
        bio: r['bio'] as String? ?? '',
        palette: r['palette'] as int? ?? 0,
        gymName: r['gym_name'] as String?,
        gymLat: (r['gym_lat'] as num?)?.toDouble(),
        gymLng: (r['gym_lng'] as num?)?.toDouble(),
      );
}

/// 서버 연결 + 로그인 상태 + 내 프로필.
/// 운동/기록은 로그인 없이도 쓰고, 피드·크루·출석 공유는 로그인이 필요하다.
class Backend extends ChangeNotifier {
  Backend._();
  static final I = Backend._();

  bool _ready = false;
  Profile? me;
  StreamSubscription<AuthState>? _authSub;

  bool get ready => _ready;
  SupabaseClient get db => Supabase.instance.client;
  User? get user => _ready ? db.auth.currentUser : null;

  /// 로그인했지만 아직 닉네임(프로필)을 만들지 않음
  bool get needsProfile => user != null && me == null;
  bool get signedIn => user != null && me != null;
  String? get uid => user?.id;

  Future<void> init() async {
    try {
      await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
      _ready = true;
      _authSub = db.auth.onAuthStateChange.listen((s) async {
        if (s.event == AuthChangeEvent.signedOut) {
          me = null;
          notifyListeners();
        }
      });
      if (user != null) await loadMe();
    } catch (e) {
      debugPrint('backend init failed: $e');
    }
    notifyListeners();
  }

  Future<void> loadMe() async {
    final id = uid;
    if (id == null) return;
    try {
      final row = await db.from('profiles').select().eq('id', id).maybeSingle();
      me = row == null ? null : Profile.fromRow(row);
    } catch (e) {
      debugPrint('load profile failed: $e');
    }
    notifyListeners();
  }

  // ───────────────────────── 인증
  /// 가입: 닉네임 확인 → 계정 생성 → 프로필 생성. 실패하면 한국어 오류 문구 반환.
  Future<String?> signUp(String email, String password, String nickname) async {
    if (!_ready) return '서버에 연결할 수 없어요';
    final nick = nickname.trim();
    final nickErr = validateNickname(nick);
    if (nickErr != null) return nickErr;
    try {
      final ok = await db.rpc('nickname_available', params: {'nick': nick}) as bool;
      if (!ok) return '이미 쓰고 있는 닉네임이에요';
      final res = await db.auth.signUp(email: email.trim(), password: password);
      if (res.user == null || res.session == null) return '가입하지 못했어요. 잠시 후 다시 시도해 주세요';
      return await createProfile(nick);
    } catch (e) {
      return errorText(e);
    }
  }

  Future<String?> signIn(String email, String password) async {
    if (!_ready) return '서버에 연결할 수 없어요';
    if (email.trim().isEmpty || password.isEmpty) return '이메일과 비밀번호를 입력해 주세요';
    try {
      await db.auth.signInWithPassword(email: email.trim(), password: password);
      await loadMe();
      return null;
    } catch (e) {
      return errorText(e);
    }
  }

  /// 로그인은 됐는데 프로필이 없을 때 (가입 도중 끊긴 경우 등)
  Future<String?> createProfile(String nickname, {int? palette}) async {
    final id = uid;
    if (id == null) return '로그인이 필요해요';
    final nick = nickname.trim();
    final nickErr = validateNickname(nick);
    if (nickErr != null) return nickErr;
    try {
      final row = await db
          .from('profiles')
          .insert({'id': id, 'nickname': nick, 'palette': palette ?? (nick.hashCode.abs() % avatarPalettes.length)})
          .select()
          .single();
      me = Profile.fromRow(row);
      notifyListeners();
      return null;
    } catch (e) {
      return errorText(e);
    }
  }

  Future<String?> updateProfile({String? nickname, String? bio, int? palette}) async {
    final id = uid;
    if (id == null) return '로그인이 필요해요';
    if (nickname != null) {
      final err = validateNickname(nickname.trim());
      if (err != null) return err;
    }
    try {
      final row = await db
          .from('profiles')
          .update({
            'nickname': ?nickname?.trim(),
            'bio': ?bio?.trim(),
            'palette': ?palette,
          })
          .eq('id', id)
          .select()
          .single();
      me = Profile.fromRow(row);
      notifyListeners();
      return null;
    } catch (e) {
      return errorText(e);
    }
  }

  /// 위치 인증 기준이 되는 내 헬스장 (서버가 거리를 계산할 때 사용)
  Future<void> saveGym(String name, double lat, double lng) async {
    final id = uid;
    if (id == null) return;
    try {
      final row = await db.from('profiles').update({'gym_name': name, 'gym_lat': lat, 'gym_lng': lng}).eq('id', id).select().single();
      me = Profile.fromRow(row);
      notifyListeners();
    } catch (e) {
      debugPrint('save gym failed: $e');
    }
  }

  Future<void> signOut() async {
    try {
      await db.auth.signOut();
    } catch (_) {}
    me = null;
    notifyListeners();
  }

  static String? validateNickname(String n) {
    if (n.length < 2 || n.length > 16) return '닉네임은 2~16자로 정해 주세요';
    if (RegExp(r'\s').hasMatch(n)) return '닉네임에는 띄어쓰기를 쓸 수 없어요';
    return null;
  }

  /// 서버 오류 → 사용자용 한국어 문구
  static String errorText(Object e) {
    final s = e.toString();
    debugPrint('backend error: $s');
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login') || m.contains('invalid_credentials')) return '이메일 또는 비밀번호가 맞지 않아요';
      if (m.contains('already registered') || m.contains('already been registered')) return '이미 가입된 이메일이에요. 로그인해 주세요';
      if (m.contains('rate limit') || m.contains('too many')) return '요청이 많아요. 잠시 후 다시 시도해 주세요';
      if (m.contains('missing') || m.contains('required')) return '이메일과 비밀번호를 입력해 주세요';
      if (m.contains('at least') || m.contains('weak') || m.contains('short')) return '비밀번호는 6자 이상으로 정해 주세요';
      if (m.contains('email')) return '이메일 형식을 확인해 주세요';
      return '로그인하지 못했어요 (${e.message})';
    }
    if (s.contains('profiles_nickname_key') || s.contains('duplicate key') && s.contains('nickname')) return '이미 쓰고 있는 닉네임이에요';
    if (s.contains('SocketException') || s.contains('Failed host lookup') || s.contains('ClientException')) return '인터넷 연결을 확인해 주세요';
    return '문제가 생겼어요. 잠시 후 다시 시도해 주세요';
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
