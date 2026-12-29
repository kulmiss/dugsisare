import 'package:material_ui/material_ui.dart';

/// Design v3 colours. Deep teal is the only accent. Flat, hairline borders.
@immutable
class DsColors extends ThemeExtension<DsColors> {
  const DsColors({
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.background,
    required this.surface,
    required this.text,
    required this.muted,
    required this.hairline,
    required this.danger,
    required this.dangerSoft,
  });

  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color background;
  final Color surface;
  final Color text;
  final Color muted;
  final Color hairline;
  final Color danger;
  final Color dangerSoft;

  static const light = DsColors(
    accent: Color(0xFF0B5F59),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE6EFED),
    background: Color(0xFFF7F7F4),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF121514),
    muted: Color(0xFF6B716F),
    hairline: Color(0xFFE4E5E1),
    danger: Color(0xFFB3412F),
    dangerSoft: Color(0xFFFBEDE9),
  );

  static const dark = DsColors(
    accent: Color(0xFF63B9AE),
    onAccent: Color(0xFF06302C),
    accentSoft: Color(0xFF12302C),
    background: Color(0xFF0C0E0D),
    surface: Color(0xFF141716),
    text: Color(0xFFF1F3F2),
    muted: Color(0xFF8E9592),
    hairline: Color(0xFF252928),
    danger: Color(0xFFE07A63),
    dangerSoft: Color(0xFF2E1A15),
  );

  @override
  DsColors copyWith() => this;

  @override
  DsColors lerp(ThemeExtension<DsColors>? other, double t) =>
      t < 0.5 ? this : (other as DsColors? ?? this);
}

extension DsTheme on BuildContext {
  DsColors get ds => Theme.of(this).extension<DsColors>()!;
}

/// Android's own page change (slide and fade, and the back swipe of newer phones),
/// but quicker: Flutter's 450 ms makes every tap feel slow.
class QuickPageTransitions extends PredictiveBackPageTransitionsBuilder {
  const QuickPageTransitions({super.fallbackColor});

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);
}

class AppTheme {
  AppTheme._();

  static const fontFamily = 'PlusJakartaSans';

  static ThemeData light() => _build(DsColors.light, Brightness.light);
  static ThemeData dark() => _build(DsColors.dark, Brightness.dark);

  static ThemeData _build(DsColors c, Brightness b) {
    final scheme = ColorScheme(
      brightness: b,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.accent,
      onSecondary: c.onAccent,
      error: c.danger,
      onError: c.onAccent,
      surface: c.surface,
      onSurface: c.text,
      onSurfaceVariant: c.muted,
      outline: c.hairline,
      outlineVariant: c.hairline,
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: c.background,
      extensions: [c],
      splashFactory: NoSplash.splashFactory,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          // Same colour as the pages, so nothing flashes between them.
          TargetPlatform.android: QuickPageTransitions(
            fallbackColor: c.background,
          ),
        },
      ),
    );
    final text = _noContextualAlternates(
      base.textTheme.apply(
        fontFamily: fontFamily,
        bodyColor: c.text,
        displayColor: c.text,
      ),
    );
    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    return base.copyWith(
      textTheme: text.copyWith(
        displaySmall: text.displaySmall!.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
        ),
        headlineMedium: text.headlineMedium!.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
        ),
        headlineSmall: text.headlineSmall!.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        titleMedium: text.titleMedium!.copyWith(fontWeight: FontWeight.w600),
        labelSmall: text.labelSmall!.copyWith(
          letterSpacing: 1.1,
          color: c.muted,
          fontWeight: FontWeight.w600,
        ),
        bodySmall: text.bodySmall!.copyWith(color: c.muted),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: rounded.copyWith(side: BorderSide(color: c.hairline)),
      ),
      dividerTheme: DividerThemeData(color: c.hairline, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          minimumSize: const Size.fromHeight(52),
          shape: rounded,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: c.hairline),
          shape: rounded,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: c.accent),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontFamily: fontFamily,
            fontSize: 11,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? c.text : c.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 22,
            color: s.contains(WidgetState.selected) ? c.text : c.muted,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.accent),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.text,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: c.background,
        ),
      ),
    );
  }
}

/// Plus Jakarta Sans turns an "x" between digits into "×" ("2x" looks like "2×").
/// That changes the meaning of maths, so that font feature is off everywhere.
TextTheme _noContextualAlternates(TextTheme t) {
  const s = TextStyle(fontFeatures: [FontFeature.disable('calt')]);
  return t.merge(
    const TextTheme(
      displayLarge: s,
      displayMedium: s,
      displaySmall: s,
      headlineLarge: s,
      headlineMedium: s,
      headlineSmall: s,
      titleLarge: s,
      titleMedium: s,
      titleSmall: s,
      bodyLarge: s,
      bodyMedium: s,
      bodySmall: s,
      labelLarge: s,
      labelMedium: s,
      labelSmall: s,
    ),
  );
}
