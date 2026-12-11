import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';

import 'coach/coach_media.dart';
import 'package:path_provider/path_provider.dart';

import 'data/app_store.dart';
import 'data/history.dart';
import 'data/notifier.dart';
import 'theme/app_theme.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  History.setDocsDir(getApplicationDocumentsDirectory);
  await Future.wait([AppStore.load(), CoachMedia.init(), Notifier.init()]);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const HealthtagramApp());
}

class HealthtagramApp extends StatelessWidget {
  const HealthtagramApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Healthtagram',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      // 시간 선택·날짜 등 기본 위젯 문구를 한국어로
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const Shell(),
    );
  }
}
