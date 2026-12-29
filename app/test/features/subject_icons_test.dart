import 'package:dugsisare/core/widgets/ds_rows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

void main() {
  testWidgets('the subject icon lines up with the subject name', (t) async {
    final api = FakeApi()
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/config', (_) => (200, configJson))
      ..on('GET', '/subjects/1', (_) => (200, subjectJson));
    await pumpApp(t, prefs: signedInPrefs, api: api, location: '/subject/1');
    final glyph = find.descendant(
      of: find.byIcon(Icons.functions),
      matching: find.byType(RichText),
    );
    expect(
      t.getTopLeft(glyph).dx,
      t.getTopLeft(find.text('Mathematics').first).dx,
    );
    expect(t.getSize(glyph).width, 22);
  });

  // Flutter refuses to paint a rounded border with two colours in debug builds.
  testWidgets('the textbook box paints without errors', (t) async {
    await t.pumpWidget(
      themed(
        const Center(
          child: LeadBox(icon: Icons.menu_book_outlined, accentBar: true),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
  });
}
