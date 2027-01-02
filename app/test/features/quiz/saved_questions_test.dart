import 'dart:async';
import 'dart:convert';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/features/premium/premium_screen.dart';
import 'package:dugsisare/features/quiz/saved_questions.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import 'exam_quiz_test.dart'
    show answer, attempts, open, question, quiz, server, tap;

final l = AppLocalizationsEn();

/// Questions as the server lists them: 101 to 103 are of quiz 31, 401 and 402 of 34.
Map<String, Object?> listed(List<int> ids) => {
  'questions': [
    for (final id in ids)
      {'id': id, 'quiz_id': id < 400 ? 31 : 34, 'subject_id': 1},
  ],
};

/// A server that remembers, like the real one.
class SavedServer {
  SavedServer([List<int> ids = const []]) : ids = [...ids];

  /// Newest first.
  final List<int> ids;

  FakeApi on(FakeApi a) => a
    ..on('GET', '/saved-questions', (_) => (200, listed(ids)))
    ..on('PUT', '/saved-questions', (r) {
      for (final c in (r.data as Map)['changes'] as List) {
        final id = (c as Map)['question_id'] as int;
        if (c['saved'] == false) ids.remove(id);
        if (c['saved'] == true && !ids.contains(id)) ids.insert(0, id);
      }
      return (200, listed(ids));
    });
}

Finder bookmark(int id) => find.byKey(Key('save-$id'));
bool isSaved(WidgetTester t, int id) =>
    t.widget<IconButton>(bookmark(id)).isSelected!;
List<int> saved(ProviderContainer c) => [
  for (final q in c.read(savedQuestionsProvider)) q.id,
];

void main() {
  testWidgets(
    'saved while practising and on the answers page, then practised',
    (t) async {
      final s = SavedServer();
      final (a, c) = await open(
        t,
        '/quiz/31?mode=practice',
        premium: false,
        api: s.on(server()),
      );
      expect(isSaved(t, 101), isFalse);
      await tap(t, bookmark(101));
      expect(isSaved(t, 101), isTrue);
      expect(find.text(l.savedFirst), findsOneWidget);
      expect(s.ids, [101]);
      await answer(t, 'right 101');
      await answer(t, 'right 102');
      await answer(t, 'wrong 103', last: true);
      await tap(t, find.text(l.seeAnswers));
      expect(isSaved(t, 101), isTrue);
      await tap(t, bookmark(103));
      await tap(t, bookmark(102));
      await tap(t, bookmark(102));
      // A tap on the bookmark does not open the answer.
      expect(find.text('First step'), findsNothing);
      expect(s.ids, [103, 101]);

      c.read(routerProvider).go('/home');
      await settle(t);
      unawaited(c.read(routerProvider).push('/subject/1?tab=saved'));
      await settle(t);
      await tap(t, find.text(l.practiseCount(2)));
      expect(find.text('1 / 2'), findsOneWidget);
      // Taken out half way: the questions of this practice stay the same.
      await tap(t, bookmark(103));
      await tap(t, find.text('right 103'));
      await tap(t, find.text(l.nextQuestion));
      expect(find.text('2 / 2'), findsOneWidget);
      await tap(t, find.text('right 101'));
      await tap(t, find.text(l.done));
      final sent = attempts(a).last;
      expect(
        (sent['mode'], sent['subject_id'], sent['quiz_id']),
        ('saved', 1, null),
      );
      // Right answers do not take a question out. Only the student does.
      expect(find.text(l.practiseCount(1)), findsOneWidget);
    },
  );

  testWidgets('exam mode: can be saved, and no answer shows', (t) async {
    await open(t, '/quiz/31?mode=exam', api: SavedServer().on(server()));
    await tap(t, bookmark(101));
    expect(isSaved(t, 101), isTrue);
    expect(find.text('First step'), findsNothing);
  });

  testWidgets('the list: open one, take one out, and undo', (t) async {
    final s = SavedServer([402, 101]);
    final (_, c) = await open(t, '/subject/1?tab=saved', api: s.on(server()));
    expect(
      find.text('Algebra · ${l.questionSource('2021', 2)}'),
      findsOneWidget,
    );
    await tap(t, bookmark(402));
    expect(find.text(l.practiseCount(1)), findsOneWidget);
    expect(s.ids, [101]);
    await tap(t, find.text(l.undo));
    expect(s.ids, [402, 101]);
    await tap(t, find.text('Algebra · ${l.questionSource('2021', 2)}'));
    expect(find.text('1 / 1'), findsOneWidget);
    expect(find.text('right 402'), findsOneWidget);
    c.read(routerProvider).pop();
    await settle(t);
    await tap(t, bookmark(402));
    await tap(t, bookmark(101));
    expect(find.text(l.savedEmpty), findsOneWidget);
  });

  testWidgets('without internet: kept on the phone and sent later', (t) async {
    final api = server();
    final (_, c) = await open(t, '/quiz/31?mode=practice', api: api);
    await tap(t, bookmark(101));
    await answer(t, 'right 101');
    await tap(t, bookmark(102));
    expect(saved(c), [102, 101]);

    // Another phone saved 103 and took out nothing.
    final s = SavedServer([103]);
    s.on(api);
    unawaited(c.read(savedQuestionsProvider.notifier).sync());
    await settle(t);
    expect(s.ids, [102, 101, 103]);
    expect(saved(c), [102, 101, 103]);
    expect(
      c.read(sharedPreferencesProvider).getString('pending_saved:1'),
      isNull,
    );

    // The list works without internet too: the quiz is on the phone.
    api.handlers.removeWhere((k, _) => !k.endsWith('/subjects/1'));
    c.read(routerProvider).pop();
    await settle(t);
    unawaited(c.read(routerProvider).push('/subject/1?tab=saved'));
    await settle(t);
    expect(find.text(l.practiseCount(3)), findsOneWidget);
  });

  testWidgets('a change made while another is on its way is not lost', (
    t,
  ) async {
    final s = SavedServer();
    final api = s.on(server());
    final (_, c) = await open(t, '/home', api: api);
    final list = c.read(savedQuestionsProvider.notifier);
    final wait = Completer<void>();
    api.hold = (r) => r.method == 'PUT' ? wait.future : Future.value();
    unawaited(list.set((id: 101, quizId: 31, subjectId: 1), saved: true));
    await t.pump();
    unawaited(list.set((id: 102, quizId: 31, subjectId: 1), saved: true));
    unawaited(list.set((id: 101, quizId: 31, subjectId: 1), saved: false));
    await t.pump();
    expect(saved(c), [102]);
    wait.complete();
    await settle(t);
    expect(saved(c), [102]);
    expect(s.ids, [102]);
  });

  testWidgets('a new phone gets the list, and students do not share it', (
    t,
  ) async {
    final (_, c) = await open(
      t,
      '/home',
      api: SavedServer([101]).on(server()),
      prefs: {
        ...signedInPrefs,
        'saved_questions:2': jsonEncode(listed([103])['questions']),
      },
    );
    expect(saved(c), [101]);
  });

  group('without Premium', () {
    testWidgets('a question of a Premium exam is counted, not shown', (
      t,
    ) async {
      await open(
        t,
        '/subject/1?tab=saved',
        premium: false,
        api: SavedServer([402, 101]).on(server()),
      );
      expect(find.text(l.practiseCount(1)), findsOneWidget);
      await tap(t, find.text(l.savedLocked(1)));
      expect(find.byType(PremiumScreen), findsOneWidget);
    });

    testWidgets('a free question of a Premium exam can be studied', (t) async {
      await open(
        t,
        '/subject/1?tab=saved',
        premium: false,
        api: SavedServer([402, 401]).on(server())
          ..on(
            'GET',
            '/quizzes/34/trial',
            (_) => (
              200,
              quiz(34, 2021, [question(401)], premium: true, total: 55),
            ),
          ),
      );
      expect(find.text(l.practiseCount(1)), findsOneWidget);
      expect(find.text(l.savedLocked(1)), findsOneWidget);
    });

    testWidgets('made Premium by the admin: what it does, and no bookmark', (
      t,
    ) async {
      final api = server(
        config: const {
          'access': {'saved_questions': 'premium'},
        },
      );
      final (_, c) = await open(
        t,
        '/subject/1?tab=saved',
        premium: false,
        api: api,
      );
      expect(find.text(l.savedGateTitle), findsOneWidget);
      unawaited(c.read(routerProvider).push('/quiz/31?mode=practice'));
      await settle(t);
      expect(bookmark(101), findsNothing);
    });
  });

  testWidgets('an exam that was removed: its questions are left out', (
    t,
  ) async {
    await open(
      t,
      '/subject/1?tab=saved',
      api: SavedServer([402, 101]).on(server())
        ..on(
          'GET',
          '/subjects/1',
          (_) => (
            200,
            {
              ...subjectJson,
              'exams': [exam(11, 2024, quiz: examQuiz(31))],
            },
          ),
        ),
    );
    expect(find.text(l.practiseCount(1)), findsOneWidget);
    expect(find.text(l.savedLocked(1)), findsNothing);
    expect(find.text(l.savedOffline(1)), findsNothing);
  });

  testWidgets('exams not on the phone, without internet: says so', (t) async {
    await open(
      t,
      '/subject/1?tab=saved',
      api: SavedServer([402, 101]).on(server())
        ..handlers.remove('GET /quizzes/34'),
    );
    expect(find.text(l.practiseCount(1)), findsOneWidget);
    expect(find.text(l.savedOffline(1)), findsOneWidget);
  });

  testWidgets('switched off by the admin: no tab and no bookmark', (t) async {
    final (_, c) = await open(
      t,
      '/subject/1',
      api: server(
        config: const {
          'features': {'saved_questions': false},
        },
      ),
    );
    expect(find.text(l.tabMistakes), findsOneWidget);
    expect(find.text(l.tabSaved), findsNothing);
    unawaited(c.read(routerProvider).push('/quiz/31?mode=practice'));
    await settle(t);
    expect(bookmark(101), findsNothing);
  });
}
