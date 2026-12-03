import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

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

  static int _id = 100;

  static Future<void> crew(String title, String body) async {
    if (!_ready) return;
    await _plugin.show(id: _id++, title: title, body: body, notificationDetails: const NotificationDetails(android: _crew));
  }
}
