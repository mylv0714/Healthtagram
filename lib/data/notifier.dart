import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// 로컬 알림 (크루원 출석 알림 등) + 알림 권한 요청.
class Notifier {
  Notifier._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _crew = AndroidNotificationDetails(
    'healthtagram.crew',
    '크루 소식',
    channelDescription: '크루원 출석·챌린지 알림',
    importance: Importance.defaultImportance,
    icon: 'ic_stat_coach',
  );

  static Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_coach')));
      _ready = true;
    } catch (e) {
      debugPrint('notifications init failed: $e');
    }
  }

  /// Android 13+ 알림 권한 (운동 알림/크루 알림 표시에 필요). 이미 허용/거부했으면 바로 반환.
  static Future<bool> requestPermission() async {
    if (!_ready) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  static const _social = AndroidNotificationDetails(
    'healthtagram.social',
    '댓글·번개 소식',
    channelDescription: '댓글, 리액션, 팔로우, 번개 모임 알림',
    importance: Importance.defaultImportance,
    icon: 'ic_stat_coach',
  );

  static const _reminder = AndroidNotificationDetails(
    'healthtagram.reminder',
    '운동 알림',
    channelDescription: '정한 시간에 오늘 운동을 알려줘요',
    importance: Importance.high,
    icon: 'ic_stat_coach',
  );

  /// [at] (기기 시간)에 운동 알림 예약. 정확한 시각 권한 없이도 되도록 '대략' 모드로 예약한다.
  static Future<void> scheduleReminder(int id, DateTime at, String title, String body) async {
    if (!_ready) return;
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: const NotificationDetails(android: _reminder),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('schedule failed: $e');
    }
  }

  static Future<void> cancel(int id) async {
    if (!_ready) return;
    await _plugin.cancel(id: id);
  }

  static int _id = 100;

  static Future<void> social(String title, String body) async {
    if (!_ready) return;
    await _plugin.show(id: _id++, title: title, body: body, notificationDetails: const NotificationDetails(android: _social));
  }

  static Future<void> crew(String title, String body) async {
    if (!_ready) return;
    await _plugin.show(id: _id++, title: title, body: body, notificationDetails: const NotificationDetails(android: _crew));
  }
}
