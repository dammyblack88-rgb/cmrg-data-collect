import 'package:material_ui/material_ui.dart';

const cmrgJetBlack = Color(0xFF0D0F12);
const cmrgCoral = Color(0xFFF04E45);
const cmrgWhite = Color(0xFFFFFFFF);
const cmrgCoolGray = Color(0xFFF4F6F8);
const cmrgEmerald = Color(0xFF10B981);
const cmrgDarkSurface = Color(0xFF161A20);

ThemeData cmrgTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final surface = isDark ? cmrgDarkSurface : cmrgWhite;
  final onSurface = isDark ? cmrgWhite : cmrgJetBlack;
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: cmrgCoral,
        brightness: brightness,
        surface: surface,
      ).copyWith(
        primary: cmrgCoral,
        onPrimary: cmrgWhite,
        secondary: cmrgEmerald,
        onSecondary: cmrgJetBlack,
        surface: surface,
        onSurface: onSurface,
      );

  return ThemeData(
    colorScheme: colorScheme,
    brightness: brightness,
    useMaterial3: true,
    scaffoldBackgroundColor: isDark ? cmrgJetBlack : cmrgCoolGray,
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: onSurface,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: const OutlineInputBorder(),
      filled: true,
      fillColor: surface,
    ),
  );
}
