import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/coach/korean_count.dart';
import 'package:healthtagram/coach/voice_coach.dart';
import 'package:healthtagram/coach/voice_pack.dart';
import 'package:healthtagram/coach/voice_speaker.dart';
import 'package:healthtagram/data/exercises.dart';
import 'package:healthtagram/data/library.dart';
import 'package:healthtagram/models/checkin.dart';
import 'package:healthtagram/models/routine.dart';
import 'package:healthtagram/models/social.dart';
import 'package:healthtagram/models/workout.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('voice phrases split into clip segments', () {
    expect(VoiceSpeaker.segments('여덟. 휴식 1분 30초'), ['여덟', '휴식 1분 30초']);
    expect(VoiceSpeaker.segments('하나, 둘, 셋'), ['하나', '둘', '셋']);
  });

  test('every phrase the coach says during a normal workout has a recorded clip', () {
    final phrases = (jsonDecode(File('assets/voice/manifest.json').readAsStringSync())['phrases'] as List).cast<String>().toSet();
    // 숫자 1~60, 카운트다운, 고정 문구
    for (var n = 1; n <= 60; n++) {
      expect(phrases, contains(nativeCount(n)));
    }
    for (final p in ['삼', '이', '일', '시작', '30초', '10초', '운동 끝', '휴식 끝', '일시정지', '계속', '휴식 30초 추가', '휴식 10초 감소']) {
      expect(phrases, contains(p));
    }
    // 기본 종목들의 휴식 시간 문구
    for (final e in defaultExercises) {
      final s = e.restSeconds;
      final t = s >= 60 && s % 60 == 0 ? '${s ~/ 60}분' : (s > 60 ? '${s ~/ 60}분 ${s % 60}초' : '$s초');
      expect(phrases, contains('휴식 $t'), reason: e.name);
    }
    // 각 팩에 클립 파일이 모두 있음
    for (final pack in VoicePack.values.where((v) => v != VoicePack.device)) {
      expect(Directory('assets/voice/${pack.name}').listSync().length, phrases.length, reason: pack.name);
    }
  });

  test('default voice is 텐션 코치, old saved settings move to it once', () {
    expect(CoachSettings().voicePack, VoicePack.hype);
    final old = CoachSettings()..loadJson({'voice': 'power'}); // v 없는 예전 설정
    expect(old.voicePack, VoicePack.hype);
    final chosen = CoachSettings()..loadJson({'voice': 'power', 'v': 2}); // 새 버전에서 직접 고른 값은 유지
    expect(chosen.voicePack, VoicePack.power);
  });

  test('coach settings round-trip through json', () {
    final s = CoachSettings()
      ..voicePack = VoicePack.hype
      ..countDown = true
      ..tempo = const Tempo(3, 1, 1, 0);
    final copy = CoachSettings()..loadJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
    expect(copy.voicePack, VoicePack.hype);
    expect(copy.countDown, isTrue);
    expect(copy.tempo.label, '3-1-1-0');
  });

  test('custom exercise and routine persist across reload', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final lib = Library.I;
    await lib.load(prefs);
    final ex = lib.createExercise(name: '스미스 스쿼트', part: BodyPart.legs, equipment: '머신', restSeconds: 105, weighted: true);
    expect(lib.nameTaken('스미스스쿼트'), isTrue);
    final r = Routine(id: 'rt', name: '내 하체', items: [RoutineItem(ex.id, [PlannedSet(60, 10), PlannedSet(70, 8)])]);
    lib.saveRoutine(r);

    // 새로 불러와도 남아 있어야 함
    lib.exercises = [];
    lib.routines = [];
    await lib.load(prefs);
    expect(lib.byId(ex.id)?.name, '스미스 스쿼트');
    expect(lib.byId(ex.id)?.custom, isTrue);
    final session = lib.sessionFor(lib.routine('rt')!);
    expect(session.exercises.single.sets.map((s) => s.kg), [60, 70]);
    expect(session.exercises.single.exercise.restSeconds, 105);

    // 종목을 지우면 루틴에서도 빠짐
    lib.deleteExercise(ex.id);
    expect(lib.routine('rt')!.items, isEmpty);
  });

  test('check-in json round-trip', () {
    final c = CheckIn(id: 'x', time: DateTime(2026, 12, 3, 6, 42), method: CheckInMethod.gps, gym: '핏라운지', distanceM: 38, streak: 24);
    final back = CheckIn.fromJson(jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>);
    expect(back.timeText, '06:42');
    expect(back.method, CheckInMethod.gps);
    expect(back.distanceM, 38);
    expect(back.streak, 24);
  });

  test('check-in time sent in UTC is shown in local time', () {
    final utc = DateTime.utc(2026, 12, 3, 21, 5);
    final c = CheckIn.fromJson({'id': 'x', 't': utc.toIso8601String(), 'm': 'gps', 'gym': 'g'});
    expect(c.time.isUtc, isFalse);
    expect(c.time, utc.toLocal());
  });

  test('workout summary survives the server round-trip', () {
    final s = WorkoutSummary(
      title: '하체 · 어깨 데이',
      minutes: 52,
      volume: 9630.5,
      sets: 13,
      lines: const [('바벨 스쿼트', '100kg × 5')],
      prs: 1,
      parts: const [BodyPart.legs, BodyPart.shoulders],
      date: DateTime(2026, 12, 4, 7),
    );
    final back = WorkoutSummary.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>);
    expect(back.title, s.title);
    expect(back.volume, 9630.5);
    expect(back.lines.single.$2, '100kg × 5');
    expect(back.parts, [BodyPart.legs, BodyPart.shoulders]);
    expect(back.prs, 1);
  });
}
