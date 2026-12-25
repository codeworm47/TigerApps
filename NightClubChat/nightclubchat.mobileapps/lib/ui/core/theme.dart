import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/message.dart';

abstract final class Palette {
  static const night = Color(0xFF12040F);
  static const plum = Color(0xFF26091F);
  static const plumLight = Color(0xFF3B1233);
  static const hotPink = Color(0xFFFF2E88);
  static const magenta = Color(0xFFC4126F);
  static const violet = Color(0xFF8B3DFF);
  static const violetDeep = Color(0xFF5A20B8);
  static const gold = Color(0xFFFFC96B);
  static const roseGold = Color(0xFFF3B3A1);
  static const ember = Color(0xFFFF7D62);
  static const red = Color(0xFFD9122F);
  static const redLight = Color(0xFFF0324C);
  static const cream = Color(0xFFFFF5F9);
  static const muted = Color(0xFFCFAEC7);
}

class SpeakerLight {
  const SpeakerLight({required this.key, required this.fill});

  final Color key;
  final Color fill;

  static const me = SpeakerLight(key: Palette.hotPink, fill: Palette.violet);
  static const them = SpeakerLight(key: Palette.violet, fill: Palette.ember);
  static const farewell = SpeakerLight(
    key: Palette.ember,
    fill: Palette.violet,
  );

  static SpeakerLight of(Side side) => switch (side) {
    Side.me => me,
    Side.them => them,
    Side.system => farewell,
  };
}

abstract final class Motion {
  static const press = Duration(milliseconds: 120);
  static const quick = Duration(milliseconds: 220);
  static const pop = Duration(milliseconds: 520);
  static const easeOut = Cubic(0.23, 1, 0.32, 1);
  static const spring = Cubic(0.34, 1.56, 0.64, 1);
}

const minTapTarget = 56.0;
const maxContentWidth = 560.0;

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: Palette.hotPink,
    onPrimary: Palette.cream,
    secondary: Palette.gold,
    onSecondary: Palette.night,
    error: Palette.redLight,
    onError: Palette.cream,
    surface: Palette.plum,
    onSurface: Palette.cream,
    onSurfaceVariant: Palette.muted,
  );
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: 'Fredoka',
    scaffoldBackgroundColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  return base.copyWith(
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Palette.gold,
      selectionColor: Color(0x66FF2E88),
      selectionHandleColor: Palette.gold,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Palette.plumLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: const TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: Palette.cream,
      ),
      contentTextStyle: const TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 17,
        height: 1.35,
        color: Palette.muted,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.cream,
        minimumSize: const Size(64, minTapTarget),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        textStyle: const TextStyle(
          fontFamily: 'Fredoka',
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.plumLight,
      contentTextStyle: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 16,
        color: Palette.cream,
      ),
    ),
  );
}

const systemBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
);
