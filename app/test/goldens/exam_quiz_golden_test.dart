import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/exam_quiz_test.dart' show quiz, server, tap;
import '../helpers/pump_app.dart';

final l = AppLocalizationsEn();
final _picture = File('test/helpers/triangle.png').readAsBytesSync();

/// Made up for the tests, not from an exam.
final _questions = <Map<String, Object?>>[
  {
    'id': 101,
    'number': 17,
    'topic': 'Geometry',
    'prompt':
        r'The short sides are $3$ and $4$. How long is $c=\sqrt{a^2+b^2}$?',
    'options': [r'$\dfrac{7}{2}$', r'$5$', r'$\sqrt{7}$', r'$12$'],
    'correct_index': 1,
    'explanation': null,
    'steps': [
      r'Use $c^2=a^2+b^2$.',
      r'Then $c^2=3^2+4^2=9+16=25$.',
      r'So $c=\sqrt{25}=5$.',
    ],
    'image': {
      'path': '/quizzes/31/questions/101/image',
      'sha256': sha256.convert(_picture).toString(),
      'size': _picture.length,
      'width': 360,
      'height': 220,
    },
  },
  for (final (i, topic) in ['Calculus', 'Calculus', 'Sets'].indexed)
    {
      'id': 102 + i,
      'number': 20 + i,
      'topic': topic,
      'prompt': [
        r'Find $\displaystyle\int_0^2 3x^2\,dx$.',
        r'If $f(x)=x^3-2x$, what is $f^\prime(x)$ at $x=1$?',
        r'How many elements are in $A\cup B$?',
      ][i],
      'options': ['8', '1', '6', '4'],
      'correct_index': 0,
      'explanation': null,
      'steps': ['Made up.'],
      'image': null,
    },
];

void main() {
  Future<void> shot(
    WidgetTester t,
    String name,
    String path, {
    ThemeMode mode = ThemeMode.light,
    bool premium = true,
    List<int> saved = const [101, 103],
    Future<void> Function()? then,
  }) async {
    final (_, c) = await pumpApp(
      t,
      prefs: signedInPrefs,
      themeMode: mode,
      api: server()
        ..on('GET', '/quizzes/31', (_) => (200, quiz(31, 2024, _questions)))
        ..on('GET', '/quizzes/31/questions/101/image', (_) => (200, _picture))
        ..on(
          'GET',
          '/quizzes/34/trial',
          (_) => (200, quiz(34, 2021, [_questions[1]], total: 55)),
        )
        ..on(
          'GET',
          '/saved-questions',
          (_) => (
            200,
            {
              'questions': [
                for (final id in saved)
                  {'id': id, 'quiz_id': id == 401 ? 34 : 31, 'subject_id': 1},
              ],
            },
          ),
        )
        ..on(
          'GET',
          '/subjects/1/mistakes',
          (_) => (
            200,
            {
              'question_ids': [102, 101, 103],
            },
          ),
        ),
      overrides: [premiumActiveProvider.overrideWithValue(premium)],
    );
    unawaited(c.read(routerProvider).push(path));
    await settle(t);
    await then?.call();
    // Decoding a picture needs real time.
    for (final e in find.byType(Image).evaluate()) {
      await t.runAsync(() => precacheImage((e.widget as Image).image, e));
    }
    await settle(t, rounds: 2);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('exam_quiz/$name.png'),
    );
  }

  Future<void> answerAll(WidgetTester t, List<int> picks) async {
    for (final (i, pick) in picks.indexed) {
      await tap(t, find.text('ABCD'[pick]));
      await tap(
        t,
        find.text(i == picks.length - 1 ? l.finish : l.nextQuestion),
      );
    }
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('question with a picture and formulas ${mode.name}', (t) async {
      await shot(
        t,
        'question_${mode.name}',
        '/quiz/31?mode=practice',
        mode: mode,
        then: () => tap(t, find.text('A')),
      );
    });
    testWidgets('result ${mode.name}', (t) async {
      await shot(
        t,
        'result_${mode.name}',
        '/quiz/31?mode=practice',
        mode: mode,
        then: () => answerAll(t, [1, 0, 2, 0]),
      );
    });
  }
  testWidgets('exam page', (t) async {
    await shot(t, 'exam_light', '/subject/1/exam/11');
  });
  testWidgets('exam page locked', (t) async {
    await shot(
      t,
      'exam_locked_dark',
      '/subject/1/exam/14',
      premium: false,
      mode: ThemeMode.dark,
    );
  });
  testWidgets('offer after the free questions', (t) async {
    await shot(
      t,
      'offer_light',
      '/quiz/34?mode=trial',
      premium: false,
      then: () => answerAll(t, [0]),
    );
  });
  testWidgets('topics', (t) async {
    await shot(t, 'topics_light', '/subject/1?tab=topics');
  });
  testWidgets('topics locked', (t) async {
    await shot(
      t,
      'topics_locked_light',
      '/subject/1?tab=topics',
      premium: false,
    );
  });
  testWidgets('my mistakes', (t) async {
    await shot(t, 'mistakes_light', '/subject/1?tab=mistakes');
  });
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('saved ${mode.name}', (t) async {
      await shot(
        t,
        'saved_${mode.name}',
        '/subject/1?tab=saved',
        mode: mode,
        premium: false,
        saved: [104, 101, 103, 401],
      );
    });
  }
  testWidgets('nothing saved', (t) async {
    await shot(t, 'saved_empty_light', '/subject/1?tab=saved', saved: []);
  });
  testWidgets('answers', (t) async {
    await shot(
      t,
      'answers_light',
      '/quiz/31?mode=practice',
      then: () async {
        await answerAll(t, [1, 0, 2, 0]);
        await tap(t, find.text(l.seeAnswers));
        await tap(t, find.byIcon(Icons.expand_more).first);
      },
    );
  });
  testWidgets('report sheet', (t) async {
    await shot(
      t,
      'report_light',
      '/quiz/31?mode=exam',
      then: () => tap(t, find.byKey(const Key('report'))),
    );
  });
  testWidgets('no internet', (t) async {
    await shot(t, 'no_internet_light', '/quiz/99?mode=practice');
  });
}
