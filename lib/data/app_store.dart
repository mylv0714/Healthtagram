import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../coach/coach_media.dart';
import '../coach/tts_speaker.dart';
import '../coach/voice_coach.dart';
import '../coach/voice_speaker.dart';
import '../models/checkin.dart';
import '../models/social.dart';
import '../models/workout.dart';
import 'checkins.dart';
import 'history.dart';
import 'library.dart';
import 'mock_data.dart';
import 'notifier.dart';

/// 앱 전역 상태. (M3에서 Supabase 연동 시 저장소 계층으로 분리)
class AppStore {
  AppStore._();

  static final settings = CoachSettings();
  static final active = ValueNotifier<CoachController?>(null);
  static final posts = ValueNotifier<List<Post>>(seedPosts());
  static final tab = ValueNotifier<int>(0);
  static final speaker = VoiceSpeaker(TtsSpeaker());

  static const _kSettings = 'coach.settings.v1';

  /// 앱 시작 시 저장된 설정/종목/루틴/출석 기록을 불러온다
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([Library.I.load(prefs), CheckIns.I.load(prefs), History.I.load(prefs)]);
    final raw = prefs.getString(_kSettings);
    if (raw != null) {
      try {
        settings.loadJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('settings load failed: $e');
      }
    }
    _applyVoice();
    settings.addListener(() {
      _applyVoice();
      prefs.setString(_kSettings, jsonEncode(settings.toJson()));
    });
    // 공유했던 출석 인증을 피드에 복원
    final mine = [
      for (final c in CheckIns.I.list.reversed)
        if (c.shared) checkInPost(c),
    ];
    if (mine.isNotEmpty) posts.value = [...mine, ...posts.value];
  }

  static void _applyVoice() {
    speaker.pack = settings.voicePack;
    speaker.setRate(settings.speechRate);
  }

  static Post checkInPost(CheckIn c) {
    final ago = DateTime.now().difference(c.time);
    return Post(
      id: c.id,
      user: me,
      type: PostType.checkin,
      timeAgo: ago.inMinutes < 1 ? '방금' : (ago.inHours < 1 ? '${ago.inMinutes}분' : (ago.inDays < 1 ? '${ago.inHours}시간' : '${ago.inDays}일')),
      caption: c.caption,
      checkIn: c,
    );
  }

  /// 출석 인증을 피드(와 크루)에 공유
  static void shareCheckIn(CheckIn c, {required String caption, required List<String> crews}) {
    final shared = c.copyWith(shared: true, caption: caption, crews: crews);
    CheckIns.I.update(shared);
    posts.value = [checkInPost(shared), ...posts.value.where((p) => p.id != c.id)];
  }

  static CoachController startWorkout(WorkoutSession session) {
    endWorkout();
    final c = CoachController(
      session: session,
      settings: settings,
      speaker: speaker,
      onHaptic: (k) => switch (k) {
        HapticKind.light => HapticFeedback.selectionClick(),
        HapticKind.medium => HapticFeedback.mediumImpact(),
        HapticKind.heavy => HapticFeedback.heavyImpact(),
      },
    );
    active.value = c;
    // 잠금화면 알림 + 이어폰 버튼 + 화면 꺼져도 카운트 유지
    CoachMedia.I?.attach(c);
    Notifier.requestPermission();
    return c;
  }

  static void endWorkout() {
    final c = active.value;
    if (c == null) return;
    active.value = null;
    CoachMedia.I?.detach();
    // 위젯 트리에서 리스너가 정리된 뒤 해제
    Future.microtask(c.dispose);
  }

  static void share(WorkoutSession s, String caption) {
    final post = Post(
      id: 'me-${DateTime.now().millisecondsSinceEpoch}',
      user: me,
      type: PostType.workout,
      timeAgo: '방금',
      caption: caption,
      workout: WorkoutSummary.fromSession(s, prs: History.I.byId('w${s.startedAt.microsecondsSinceEpoch}')?.prs.length ?? 0),
    );
    posts.value = [post, ...posts.value];
  }
}
