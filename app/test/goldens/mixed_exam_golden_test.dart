import 'dart:math';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/quiz/mixed_exam.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/quiz/exam_quiz_test.dart' show quiz, server, tap;
import '../features/quiz/mixed_exam_test.dart' show answerAll;
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

final l = AppLocalizationsEn();

/// Made up for the tests, not from an exam. [n] is another number for each question.
(String, String, int) _sample(int i, int n) => switch (i % 5) {
  0 => ('Algebra', 'Solve \$x+$n=${n + 4}\$.', 4),
  1 => ('Calculus', 'Find \$\\displaystyle\\int_0^{$n} 2\\,dx\$.', 2 * n),
  2 => (
    'Geometry',
    'Two angles of a triangle are $n° and 60°. How big is the third?',
    120 - n,
  ),
  3 => (
    'Sets',
    'A set has ${n + 1} elements. One is removed. How many are left?',
    n,
  ),
  _ => ('Statistics', 'What is the mean of $n, ${n + 2} and ${n + 4}?', n + 2),
};

Map<String, Object?> _question(int i, int year) {
  final (topic, prompt, right) = _sample(i, i + 2 + (year - 2022) * 14);
  return {
    'id': year * 100 + i,
    'number': i + 1,
    'topic': topic,
    'prompt': prompt,
    'options': [
      for (final off in [3, 0, 5, 1]) '${right + off}',
    ],
    'correct_index': 1,
    'explanation': null,
    'steps': ['Made up.'],
    'image': null,
  };
}

Map<String, Object?> _quiz(int id, int year) => quiz(id, year, [
  for (var i = 0; i < 55; i++) _question(i, year),
], premium: year != 2025);

void main() {
  Future<void> shot(
    WidgetTester t,
    String name,
    String path, {
    ThemeMode mode = ThemeMode.light,
    bool premium = true,
    Future<void> Function()? then,
  }) async {
    final years = {31: 2025, 32: 2024, 33: 2023, 34: 2022};
    final api = server(
      config: {
        'access': {...configJson['access']! as Map, 'mixed_exam': 'premium'},
      },
    );
    for (final e in years.entries) {
      api.on('GET', '/quizzes/${e.key}', (_) => (200, _quiz(e.key, e.value)));
    }
    api.on(
      'GET',
      '/subjects/1',
      (_) => (
        200,
        {
          ...subjectJson,
          'exams': [
            for (final e in years.entries)
              exam(
                e.key,
                e.value,
                premium: e.key != 31,
                quiz: examQuiz(e.key, premium: e.key != 31, questions: 55),
              ),
          ],
        },
      ),
    );
    final (_, c) = await pumpApp(
      t,
      prefs: {
        ...signedInPrefs,
        'quiz_best:1:-1020': 14,
        'quiz_last:1:-1020': 14,
      },
      themeMode: mode,
      api: api,
      overrides: [
        premiumActiveProvider.overrideWithValue(premium),
        mixedRandomProvider.overrideWithValue(Random(7)),
      ],
    );
    c.read(routerProvider).push(path).ignore();
    await settle(t);
    await then?.call();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('mixed_exam/$name.png'),
    );
  }

  testWidgets('card on the subject page', (t) async {
    await shot(t, 'subject_light', '/subject/1');
  });
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('choose the length ${mode.name}', (t) async {
      await shot(t, 'lengths_${mode.name}', '/subject/1/mixed', mode: mode);
    });
  }
  testWidgets('without Premium', (t) async {
    await shot(t, 'locked_light', '/subject/1/mixed', premium: false);
  });

  Future<void> finish(WidgetTester t) async {
    await tap(t, find.byKey(const Key('mixed-short')));
    await answerAll(t, 20, right: 15);
  }

  testWidgets('a question', (t) async {
    await shot(
      t,
      'question_light',
      '/subject/1/mixed',
      then: () async {
        await tap(t, find.byKey(const Key('mixed-full')));
        await tap(t, find.text('A'));
      },
    );
  });

  /// 31 of 55 answered, every fifth one wrong, and question 31 open again.
  Future<void> half(WidgetTester t) async {
    for (var i = 0; i < 31; i++) {
      await tap(t, find.text(i % 5 == 2 ? 'A' : 'B'));
      await tap(t, find.text(l.nextQuestion));
    }
    await tap(t, find.text(l.back));
  }

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('your answers in Practice ${mode.name}', (t) async {
      await shot(
        t,
        'your_answers_practice_${mode.name}',
        '/quiz/31?mode=practice',
        mode: mode,
        then: () async {
          await half(t);
          await tap(t, find.byKey(const Key('your-answers')));
        },
      );
    });
    testWidgets('your answers in Exam mode ${mode.name}', (t) async {
      await shot(
        t,
        'your_answers_exam_${mode.name}',
        '/quiz/31?mode=exam',
        mode: mode,
        then: () async {
          await half(t);
          await tap(t, find.byKey(const Key('your-answers')));
        },
      );
    });
  }
  testWidgets('looking back in Practice', (t) async {
    await shot(
      t,
      'look_back_light',
      '/quiz/31?mode=practice',
      then: () => half(t),
    );
  });
  testWidgets('result', (t) async {
    await shot(t, 'result_light', '/subject/1/mixed', then: () => finish(t));
  });
  testWidgets('answers with the year of each question', (t) async {
    await shot(
      t,
      'answers_light',
      '/subject/1/mixed',
      then: () async {
        await finish(t);
        await tap(t, find.text(l.seeAnswers));
      },
    );
  });
}
