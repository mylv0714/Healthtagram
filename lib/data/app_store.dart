import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../coach/coach_media.dart';
import '../coach/tts_speaker.dart';
import '../coach/voice_coach.dart';
import '../coach/voice_speaker.dart';
import '../models/social.dart';
import '../models/workout.dart';
import 'backend.dart';
import 'body_store.dart';
import 'checkins.dart';
import 'cloud_sync.dart';
import 'community.dart';
import 'history.dart';
import 'home_widget.dart';
import 'reminder.dart';
import 'library.dart';
import 'notifier.dart';

/// 앱 전역 상태: 코치 설정·진행 중인 운동·탭. 데이터는 각 저장소(Library/History/CheckIns/Community).
class AppStore {
  AppStore._();

  static final settings = CoachSettings();
  static final active = ValueNotifier<CoachController?>(null);
  static final tab = ValueNotifier<int>(0);
  static final speaker = VoiceSpeaker(TtsSpeaker());

  static const _kSettings = 'coach.settings.v1';

  /// 앱 시작 시 저장된 설정/종목/루틴/출석 기록을 불러온다
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final docs = await getApplicationDocumentsDirectory();
    await Future.wait([Library.I.load(prefs), CheckIns.I.load(prefs), History.I.load(prefs), BodyStore.I.load(prefs, docs)]);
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
    // 운동 기록·종목·설정 서버 백업 연결
    CloudSync.I.attach(prefs, settings);
    HomeWidget.attach(prefs);
    Reminder.I.attach(prefs);
    // 서버 연결 (로그인돼 있으면 피드·크루·출석 동기화는 화면이 뜬 뒤 진행)
    await Backend.I.init();
    if (Backend.I.signedIn) {
      Community.I.refresh();
      CheckIns.I.syncWithServer();
      CloudSync.I.syncAll();
    }
  }

  static void _applyVoice() {
    speaker.pack = settings.voicePack;
    speaker.setRate(settings.speechRate);
  }

  static CoachController startWorkout(WorkoutSession session) {
    endWorkout();
    final c = CoachController(
      session: session,
      settings: settings,
      speaker: speaker,
      bests: (id) => (kg: History.I.bestKg(id), e1rm: History.I.bestE1rm(id), reps: History.I.logsFor(id).fold(0, (a, l) => l.maxReps > a ? l.maxReps : a)),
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

  /// 오운완을 피드(와 크루)에 공유. 실패하면 오류 문구.
  static Future<String?> share(WorkoutSession s, String caption, {List<String> crewIds = const []}) {
    final prs = History.I.byId('w${s.startedAt.microsecondsSinceEpoch}')?.prs.length ?? 0;
    return Community.I.postWorkout(WorkoutSummary.fromSession(s, prs: prs), caption, crewIds: crewIds);
  }
}
