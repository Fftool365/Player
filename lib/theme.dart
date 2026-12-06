import 'package:flutter/cupertino.dart';

/// Палитра: почти чёрный фон с тёплым подтоном и кислотно-лаймовый акцент.
abstract final class C {
  static const bg = Color(0xFF0A0A0C);
  static const surface = Color(0xFF141418);
  static const surface2 = Color(0xFF1E1E24);
  static const surface3 = Color(0xFF2A2A32);
  static const line = Color(0xFF2A2A30);
  static const text = Color(0xFFF4F4F6);
  static const dim = Color(0xFF9B9BA6);
  static const accent = Color(0xFFC8FF3D);
  static const accentPressed = Color(0xFFA9DB2B);
  static const onAccent = Color(0xFF0A0A0C);
  static const clear = Color(0x00000000);
}

abstract final class T {
  static const title = TextStyle(
      fontSize: 17, fontWeight: FontWeight.w600, color: C.text, letterSpacing: -0.3, height: 1.2);
  static const sub = TextStyle(fontSize: 14, color: C.dim, letterSpacing: -0.1, height: 1.2);
  static const caption = TextStyle(
      fontSize: 12, color: C.dim, fontFeatures: [FontFeature.tabularFigures()]);
}

const appTheme = CupertinoThemeData(
  brightness: Brightness.dark,
  primaryColor: C.accent,
  scaffoldBackgroundColor: C.bg,
  barBackgroundColor: Color(0xCC0A0A0C),
  textTheme: CupertinoTextThemeData(
    navLargeTitleTextStyle: TextStyle(
        fontSize: 38, fontWeight: FontWeight.w800, letterSpacing: -1.4, color: C.text),
    navTitleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.text),
    navActionTextStyle: TextStyle(fontSize: 17, color: C.accent),
  ),
);

String fmt(Duration d) {
  final s = d.inSeconds.clamp(0, 359999);
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Число и слово в правильной форме; между ними неразрывный пробел.
String plural(int n, String one, String few, String many) {
  final a = n % 100, b = n % 10;
  final w = (a >= 11 && a <= 14) ? many : b == 1 ? one : (b >= 2 && b <= 4) ? few : many;
  return '$n\u00A0$w';
}
