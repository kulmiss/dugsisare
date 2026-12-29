import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dugsisare/core/content/models.dart';
import 'package:dio/dio.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/reader/reader_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

final l = AppLocalizationsEn();

FakeApi apiWithContent() => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, configJson))
  ..on('GET', '/subjects/1', (_) => (200, subjectJson));

/// The real manager (reads the saved list), with one file being updated right now.
class _Updating extends DownloadManager {
  @override
  Map<String, DownloadState> build() {
    final s = super.build();
    final saved = s['exam:11']!.item!;
    return {
      ...s,
      'exam:11': DownloadState(
        DownloadStatus.downloading,
        received: 10,
        total: 100,
        item: saved,
      ),
    };
  }
}

/// Holds back a file until [open] completes.
class _GatedFile extends FakeApi {
  _GatedFile(this.open);
  final Future<void> open;
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    if (o.path.startsWith('/files/')) await open;
    return super.fetch(o, body, cancel);
  }
}

void main() {
  testWidgets('a saved file that is being updated is listed once', (t) async {
    final saved = {
      ...exam(11, 2024, 1),
      'kind': ContentKind.exam.name,
      'subject_id': 1,
      'subject_name': 'Mathematics',
    };
    final prefs = {
      ...signedInPrefs,
      'downloads_index': jsonEncode({
        'exam:11': {'item': saved, 'bytes': 10, 'saved_at': '2026-12-01'},
      }),
    };
    await pumpApp(
      t,
      prefs: prefs,
      api: apiWithContent(),
      location: '/downloads',
      overrides: [downloadManagerProvider.overrideWith(_Updating.new)],
    );
    expect(find.text('Mathematics 2024 Paper 1'), findsOneWidget);
  });

  testWidgets(
    'a downloaded paper the admin replaced opens and fetches the new version',
    (t) async {
      final fresh = {
        ...subjectJson,
        'exams': [
          {...exam(11, 2024, 1), 'sha256': 'new-sha'},
        ],
      };
      final api = apiWithContent()
        ..on('GET', '/subjects/1', (_) => (200, fresh));
      final saved = {
        ...exam(11, 2024, 1),
        'sha256': 'old-sha',
        'kind': 'exam',
        'subject_id': 1,
        'subject_name': 'Mathematics',
      };
      final prefs = {
        ...signedInPrefs,
        'downloads_index': jsonEncode({
          'exam:11': {'item': saved, 'bytes': 10, 'saved_at': '2026-12-01'},
        }),
      };
      await pumpApp(t, prefs: prefs, api: api, location: '/subject/1');
      await t.tap(find.text('Mathematics 2024 Paper 1'));
      await settle(t);
      expect(
        api.requests.where((r) => r.path == '/files/exam/11'),
        isNotEmpty,
        reason: 'the new version is fetched',
      );
      expect(find.byType(ReaderScreen), findsOneWidget);
    },
  );

  testWidgets('leaving the page during a download raises no error', (t) async {
    final gate = Completer<void>();
    final api = _GatedFile(gate.future)
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on('GET', '/config', (_) => (200, configJson))
      ..on('GET', '/subjects/1', (_) => (200, subjectJson))
      ..on('GET', '/files/exam/11', (_) => (404, {'code': 'x'}));
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: api);
    c.read(routerProvider).push('/subject/1');
    await settle(t);
    await t.tap(find.text('Mathematics 2024 Paper 1'));
    await settle(t);
    c.read(routerProvider).pop();
    await settle(t);
    gate.complete();
    await settle(t);
    expect(
      c.read(downloadManagerProvider)['exam:11']?.status,
      DownloadStatus.failed,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('a file saved while new does not say "New" for ever', (t) async {
    final saved = {
      ...exam(11, 2024, 1),
      'is_new': true,
      'kind': 'exam',
      'subject_id': 1,
      'subject_name': 'Mathematics',
    };
    await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        'downloads_index': jsonEncode({
          'exam:11': {'item': saved, 'bytes': 10, 'saved_at': '2025-12-01'},
        }),
      },
      api: apiWithContent(),
      location: '/downloads',
    );
    expect(find.text('Mathematics 2024 Paper 1'), findsOneWidget);
    expect(find.text(l.newTag), findsNothing);
  });

  testWidgets('home lists subjects from the server', (t) async {
    await pumpApp(t, prefs: signedInPrefs, api: apiWithContent());
    expect(find.text('Good morning, Amina'), findsOneWidget);
    expect(find.text('Mathematics'), findsOneWidget);
    expect(find.text('Physics'), findsOneWidget);
  });

  testWidgets('home still works offline from the saved lists', (t) async {
    final (api, _) = await pumpApp(
      t,
      prefs: signedInPrefs,
      api: apiWithContent(),
    );
    api.handlers.clear();
    await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        'cache:/catalog': '{"grades":[{"id":1,"name":"Grade 12","subjects":[{"id":2,"name":"Physics","icon":"physics","exam_count":1,"book_count":0,"quiz_count":0}]}]}',
      },
      api: FakeApi(),
    );
    expect(find.text('Physics'), findsOneWidget);
  });

  testWidgets('subject shows exams newest first, with Free, Premium and New', (
    t,
  ) async {
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: apiWithContent(),
      location: '/subject/1',
    );
    expect(find.text('Mathematics 2024 Paper 1'), findsOneWidget);
    expect(find.text(l.newTag), findsWidgets);
    expect(find.text(l.premium), findsWidgets);
  });

  testWidgets('tapping a file when signed out opens sign-in', (t) async {
    await pumpApp(
      t,
      prefs: {'onboarding_done': true},
      api: apiWithContent(),
      location: '/subject/1',
    );
    await t.tap(find.text('Mathematics 2024 Paper 1'));
    await settle(t);
    expect(find.text(l.continueWithGoogle), findsOneWidget);
  });

  testWidgets(
    'tapping a Premium file without Premium opens the Premium screen',
    (t) async {
      await pumpApp(
        t,
        prefs: signedInPrefs,
        api: apiWithContent(),
        location: '/subject/1',
      );
      await t.tap(find.text('Mathematics 2023 Paper 2'));
      await settle(t);
      expect(find.byKey(const Key('premium-screen')), findsOneWidget);
    },
  );

  testWidgets('with Premium the lock is gone and the file downloads', (
    t,
  ) async {
    final api = apiWithContent()
      ..on('GET', '/files/exam/14', (_) => (200, List<int>.filled(2000, 7)));
    await pumpApp(
      t,
      prefs: signedInPrefs,
      api: api,
      location: '/subject/1',
      overrides: [premiumActiveProvider.overrideWithValue(true)],
    );
    await t.tap(find.text('Mathematics 2023 Paper 2'));
    await settle(t, rounds: 40);
    expect(api.requests.any((r) => r.path == '/files/exam/14'), isTrue);
    expect(find.byKey(const Key('status-done-exam:14')), findsOneWidget);
  });

  testWidgets(
    'quiz: practice mode, wrong answer explained, score at the end, retry',
    (t) async {
      final api = apiWithContent()
        ..on(
          'GET',
          '/quizzes/31',
          (_) => (
            200,
            {
              'id': 31,
              'subject_id': 1,
              'title': 'Algebra quick check',
              'is_premium': false,
              'time_limit_minutes': 5,
              'questions': [
                {
                  'id': 1,
                  'prompt': 'Solve for x: 2x + 3 = 11',
                  'options': ['x = 3', 'x = 4'],
                  'correct_index': 1,
                  'explanation': 'Take 3 from both sides.',
                },
                {
                  'id': 2,
                  'prompt': 'What is 25% of 80?',
                  'options': ['16', '20'],
                  'correct_index': 1,
                  'explanation': 'One quarter.',
                },
              ],
            },
          ),
        );
      await pumpApp(t, prefs: signedInPrefs, api: api, location: '/subject/1');
      await t.tap(find.text(l.tabQuizzes));
      await settle(t);
      await t.tap(find.text('Algebra quick check'));
      await settle(t);
      await t.tap(find.text(l.startQuiz));
      await settle(t);

      await t.tap(find.text('x = 3'));
      await settle(t);
      expect(find.text(l.notQuite), findsOneWidget);
      expect(find.text('Take 3 from both sides.'), findsOneWidget);
      await t.tap(find.text(l.nextQuestion));
      await settle(t);
      await t.tap(find.text('20'));
      await settle(t);
      expect(find.text(l.correct), findsOneWidget);
      await t.tap(find.text(l.finish));
      await settle(t);

      expect(find.text('1'), findsWidgets);
      expect(find.text('50%'), findsOneWidget);
      await t.tap(find.text(l.tryAgain));
      await settle(t);
      expect(find.text('Solve for x: 2x + 3 = 11'), findsOneWidget);
    },
  );
}
