import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/widgets/ds_rows.dart';
import 'package:dugsisare/core/widgets/subject_icon.dart';
import 'package:dugsisare/features/gate/feature_gate.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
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

  test('every Grade 12 subject has its own icon', () {
    const subjects = {
      'Mathematics': 'math',
      'Physics': 'physics',
      'Chemistry': 'chemistry',
      'Biology': 'biology',
      'English': 'language',
      'Somali': 'language',
      'Arabic': 'language',
      'Islamic Studies': 'islamic',
      'History': 'history',
      'Geography': 'geography',
      'Business': 'business',
      'Technology': 'tech',
      'Other': 'book',
    };
    final icons = {
      for (final MapEntry(key: name, value: key) in subjects.entries)
        subjectIcon(key, name),
    };
    expect(icons, hasLength(subjects.length));
  });

  test('an icon the admin picked for English or Arabic stays', () {
    expect(subjectIcon('book', 'English'), Icons.book_outlined);
    expect(subjectIcon('islamic', 'Arabic'), Icons.auto_stories_outlined);
    expect(subjectIcon('language', 'French'), Icons.translate);
  });

  test('a count of zero is left out', () {
    final l = AppLocalizationsEn();
    String meta(int exams, int books) =>
        subjectCardMetaText(l, const AppFeatures(), exams: exams, books: books);
    expect(meta(1, 0), '1 exam');
    expect(meta(0, 2), '2 books');
    expect(meta(1, 2), '1 exam · 2 books');
    expect(meta(0, 0), '');
  });

  group('subject page', () {
    final l = AppLocalizationsEn();
    Future<void> open(WidgetTester t, Map<String, Object?> change) async {
      final api = FakeApi()
        ..on('GET', '/catalog', (_) => (200, catalogJson))
        ..on('GET', '/config', (_) => (200, configJson))
        ..on('GET', '/subjects/1', (_) => (200, {...subjectJson, ...change}));
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api,
        location: '/subject/1?tab=textbooks',
      );
    }

    testWidgets('with a textbook: the tab and the count are there', (t) async {
      await open(t, const {});
      expect(find.text(l.tabTextbooks), findsOneWidget);
      expect(find.textContaining('1 book'), findsOneWidget);
      expect(find.text('Mathematics Student Book 4'), findsOneWidget);
    });

    testWidgets('no textbooks: no tab, no "0 books", the exams show', (
      t,
    ) async {
      await open(t, const {'textbooks': <Object?>[]});
      expect(find.text(l.tabTextbooks), findsNothing);
      expect(find.textContaining('book'), findsNothing);
      expect(find.text('Mathematics 2024'), findsOneWidget);
    });

    testWidgets('only textbooks: no "0 exams", the books show', (t) async {
      await open(t, const {'exams': <Object?>[], 'topics': <Object?>[]});
      expect(find.textContaining('0 exams'), findsNothing);
      expect(find.text('1 book'), findsOneWidget);
      expect(find.text('Mathematics Student Book 4'), findsOneWidget);
    });

    testWidgets('nothing at all: one clear message and no zeros', (t) async {
      await open(t, const {
        'exams': <Object?>[],
        'topics': <Object?>[],
        'textbooks': <Object?>[],
      });
      expect(find.text(l.itemsEmpty), findsOneWidget);
      expect(find.textContaining('0 '), findsNothing);
    });
  });
}
