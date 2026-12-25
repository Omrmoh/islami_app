import 'package:flutter/material.dart';

/// Elderly-friendly high-contrast themes: warm cream + emerald (Light)
/// and soft deep slate + calm emerald (Dark), zero heavy shadows or blurs.
class AppTheme {
  static const Color primaryEmerald = Color(0xFF0F6B50);
  static const Color primaryEmeraldDark = Color(0xFF34B38A);
  static const Color accentGold = Color(0xFFB8862D);

  static const Color lightBg = Color(0xFFFBF8F1);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightText = Color(0xFF1A231E);
  static const Color lightMuted = Color(0xFF526058);

  static const Color darkBg = Color(0xFF101714);
  static const Color darkSurface = Color(0xFF192420);
  static const Color darkText = Color(0xFFF1F5F2);
  static const Color darkMuted = Color(0xFFB2C0B8);

  static ThemeData light({double fontScale = 1.0}) {
    final baseText = Typography.material2021().black.apply(
          bodyColor: lightText,
          displayColor: lightText,
        );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBg,
      colorScheme: const ColorScheme.light(
        primary: primaryEmerald,
        secondary: accentGold,
        surface: lightSurface,
        onPrimary: Colors.white,
        onSurface: lightText,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: lightBg,
        foregroundColor: lightText,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: lightText,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE3DED1), width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryEmerald,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 52),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryEmerald,
          minimumSize: const Size(48, 50),
          side: const BorderSide(color: primaryEmerald, width: 1.5),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: lightSurface,
        selectedItemColor: primaryEmerald,
        unselectedItemColor: lightMuted,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        elevation: 8,
      ),
      textTheme: _scaledText(baseText, fontScale),
    );
  }

  static ThemeData dark({double fontScale = 1.0}) {
    final baseText = Typography.material2021().white.apply(
          bodyColor: darkText,
          displayColor: darkText,
        );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      colorScheme: const ColorScheme.dark(
        primary: primaryEmeraldDark,
        secondary: Color(0xFFD8AE5A),
        surface: darkSurface,
        onPrimary: Color(0xFF0A1F18),
        onSurface: darkText,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBg,
        foregroundColor: darkText,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: darkText,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF283932), width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryEmeraldDark,
          foregroundColor: const Color(0xFF091B15),
          minimumSize: const Size(48, 52),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryEmeraldDark,
          minimumSize: const Size(48, 50),
          side: const BorderSide(color: primaryEmeraldDark, width: 1.5),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: darkSurface,
        selectedItemColor: primaryEmeraldDark,
        unselectedItemColor: darkMuted,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        elevation: 8,
      ),
      textTheme: _scaledText(baseText, fontScale),
    );
  }

  static TextTheme _scaledText(TextTheme base, double scale) {
    return base.copyWith(
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 24 * scale,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 21 * scale,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 18 * scale,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 18 * scale,
        height: 1.6,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 16 * scale,
        height: 1.5,
      ),
    );
  }
}
