import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:healthtagram/data/body_store.dart';
import 'package:healthtagram/models/body.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = await Directory.systemTemp.createTemp('body_test');
    BodyStore.I.logs = [];
    BodyStore.I.pendingDeletes = {};
    await BodyStore.I.load(await SharedPreferences.getInstance(), tmp);
  });

  tearDown(() => tmp.delete(recursive: true));

  test('하루 한 번: 같은 날 다시 기록하면 덮어쓰고 사진은 자세별로 교체', () async {
    final shot = File('${tmp.path}/shot.jpg')..writeAsBytesSync([1, 2, 3]);
    await BodyStore.I.saveToday(weight: 72.4, newPhotos: {BodyPose.front: shot.path});
    final first = BodyStore.I.today!.photo(BodyPose.front)!.local!;
    await BodyStore.I.saveToday(weight: 72.1, bodyFat: 18, newPhotos: {BodyPose.side: shot.path});
    final t = BodyStore.I.today!;
    expect(BodyStore.I.logs.length, 1);
    expect(t.weight, 72.1);
    expect(t.bodyFat, 18);
    expect(t.photos.map((p) => p.pose), [BodyPose.front, BodyPose.side]);
    expect(t.photo(BodyPose.front)!.local, first); // 안 찍은 자세는 그대로

    await BodyStore.I.saveToday(newPhotos: {BodyPose.front: shot.path});
    expect(File(first).existsSync(), isFalse); // 새로 찍으면 옛 파일 정리
  });

  test('백업 병합: 새 날은 추가, 있는 날은 빠진 서버 사진만 채움, 지운 날은 무시', () async {
    await BodyStore.I.saveToday(weight: 70);
    final todayId = BodyStore.I.today!.id;
    final remote = [
      BodyLog(id: todayId, date: DateTime.now(), weight: 99, photos: const [BodyPhoto(BodyPose.back, remote: 'u/x.jpg')]),
      BodyLog(id: 'b20261101', date: DateTime(2026, 11, 1), weight: 74, photos: const [BodyPhoto(BodyPose.front, remote: 'u/y.jpg')]),
      BodyLog(id: 'b20261001', date: DateTime(2026, 10, 1), weight: 75),
    ];
    BodyStore.I.pendingDeletes = {'b20261001'};
    expect(BodyStore.I.mergeRemote(remote), 1);
    expect(BodyStore.I.logs.map((l) => l.id), [todayId, 'b20261101']);
    expect(BodyStore.I.today!.weight, 70); // 이 기기 값 우선
    expect(BodyStore.I.today!.photo(BodyPose.back)!.remote, 'u/x.jpg');
    expect(BodyStore.I.weightSeries().map((e) => e.$2), [74, 70]);
  });

  test('서버 백업 json 에는 기기 파일 경로를 넣지 않는다', () {
    final l = BodyLog(id: 'b1', date: DateTime(2026, 12, 1), weight: 70, photos: const [
      BodyPhoto(BodyPose.front, local: '/data/x.jpg', remote: 'u/a.jpg'),
      BodyPhoto(BodyPose.side, local: '/data/y.jpg'),
    ]);
    final j = l.toRemoteJson();
    expect(j['ph'], [
      {'p': 'front', 'r': 'u/a.jpg'},
    ]);
    expect(BodyLog.fromJson(l.toJson()).photos.length, 2);
  });

  test('BodyShow 변화량과 기간', () {
    final s = BodyShow(from: DateTime(2026, 10, 1), to: DateTime(2026, 12, 3), weightFrom: 78, weightTo: 74.5, fatFrom: 22, fatTo: 19.5);
    expect(s.weeks, 9);
    expect(s.weightDelta, -3.5);
    expect(s.fatDelta, -2.5);
    expect(BodyShow.fromJson(s.toJson()).weightTo, 74.5);
  });
}
