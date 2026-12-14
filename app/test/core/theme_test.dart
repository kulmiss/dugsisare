import 'package:dugsisare/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('light theme uses deep teal as the single accent', () {
    final t = AppTheme.light();
    expect(t.colorScheme.primary, const Color(0xFF0B5F59));
    expect(t.extension<DsColors>()!.accent, const Color(0xFF0B5F59));
    expect(t.brightness, Brightness.light);
  });

  test('dark theme uses the light teal accent on near-black', () {
    final t = AppTheme.dark();
    expect(t.colorScheme.primary, const Color(0xFF63B9AE));
    expect(t.scaffoldBackgroundColor, const Color(0xFF0C0E0D));
    expect(t.brightness, Brightness.dark);
  });

  test('both themes use the bundled Plus Jakarta Sans font', () {
    for (final t in [AppTheme.light(), AppTheme.dark()]) {
      expect(t.textTheme.bodyMedium!.fontFamily, 'PlusJakartaSans');
      expect(t.textTheme.headlineMedium!.fontFamily, 'PlusJakartaSans');
    }
  });

  test('"2x" stays "2x": the font must not swap x between digits for ×', () {
    for (final t in [AppTheme.light(), AppTheme.dark()]) {
      for (final s in [
        t.textTheme.bodyLarge,
        t.textTheme.bodyMedium,
        t.textTheme.headlineSmall,
        t.textTheme.titleMedium,
      ]) {
        expect(s!.fontFeatures, contains(const FontFeature.disable('calt')));
      }
    }
  });

  test('surfaces are flat: no elevation tint on cards and app bars', () {
    final t = AppTheme.light();
    expect(t.cardTheme.elevation, 0);
    expect(t.appBarTheme.elevation, 0);
    expect(t.appBarTheme.scrolledUnderElevation, 0);
  });
}
