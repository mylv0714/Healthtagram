import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Healthtagram 디자인 토큰.
class AppColors {
  static const bg = Color(0xFF0B0C0F);
  static const surface = Color(0xFF15171C);
  static const surface2 = Color(0xFF1E2128);
  static const surface3 = Color(0xFF282C35);
  static const line = Color(0xFF2A2E37);

  static const lime = Color(0xFFC6FF3D);
  static const fire = Color(0xFFFF6B2C);
  static const sky = Color(0xFF4FC3FF);
  static const violet = Color(0xFF9B7BFF);
  static const pink = Color(0xFFFF4F8B);

  static const text = Color(0xFFF2F3F5);
  static const sub = Color(0xFF8C919B);
  static const dim = Color(0xFF575C66);
}

class AppGradients {
  static const lime = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD8FF5E), Color(0xFF7CFFB2)],
  );
  static const fire = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFF8A3D), Color(0xFFFF3D6E)],
  );
  static const violet = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF9B7BFF), Color(0xFF4FC3FF)],
  );
  static const ocean = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF4FC3FF), Color(0xFF3DFFB8)],
  );
  static const ring = SweepGradient(
    colors: [Color(0xFFC6FF3D), Color(0xFF4FC3FF), Color(0xFF9B7BFF), Color(0xFFFF6B2C), Color(0xFFC6FF3D)],
  );
}

class AppText {
  static const _tab = [FontFeature.tabularFigures()];

  /// 숫자 전용 스타일 (고정폭 숫자)
  static TextStyle num(double size, {FontWeight weight = FontWeight.w800, Color color = AppColors.text, double height = 1}) =>
      TextStyle(fontSize: size, fontWeight: weight, color: color, height: height, fontFeatures: _tab, letterSpacing: -size * 0.03);

  static const h1 = TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.8, height: 1.15);
  static const h2 = TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.4);
  static const h3 = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2);
  static const body = TextStyle(fontSize: 14, fontWeight: FontWeight.w500, height: 1.45);
  static const caption = TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.sub);
  static const label = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: AppColors.sub);
}

class AppTheme {
  static ThemeData dark() {
    final base = ThemeData(brightness: Brightness.dark, useMaterial3: true, fontFamily: 'Pretendard');
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bg,
      canvasColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.lime,
        onPrimary: Colors.black,
        secondary: AppColors.fire,
        onSecondary: Colors.white,
        surface: AppColors.surface,
        onSurface: AppColors.text,
      ),
      textTheme: base.textTheme.apply(bodyColor: AppColors.text, displayColor: AppColors.text, fontFamily: 'Pretendard'),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: TextStyle(fontFamily: 'Pretendard', fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.text, letterSpacing: -0.6),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        showDragHandle: false,
      ),
      dialogTheme: const DialogThemeData(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.surface3,
        contentTextStyle: TextStyle(fontFamily: 'Pretendard', color: AppColors.text, fontWeight: FontWeight.w600),
        behavior: SnackBarBehavior.floating,
      ),
      // 힌트는 입력한 글자와 확실히 구분되게 흐리게
      inputDecorationTheme: const InputDecorationTheme(
        hintStyle: TextStyle(fontFamily: 'Pretendard', color: AppColors.dim, fontWeight: FontWeight.w500),
        prefixIconColor: AppColors.sub,
      ),
      sliderTheme: const SliderThemeData(activeTrackColor: AppColors.lime, thumbColor: AppColors.lime, inactiveTrackColor: AppColors.surface3),
      splashColor: Colors.white10,
      highlightColor: Colors.transparent,
    );
  }
}
