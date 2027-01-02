import 'dart:math';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/progress/progress_repository.dart';
import 'package:dugsisare/features/quiz/mistakes.dart';
import 'package:dugsisare/features/quiz/mixed_exam.dart';
import 'package:dugsisare/features/quiz/quiz_models.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import 'exam_quiz_test.dart' show attempts, open, question, quiz, server, tap;

final l = AppLocalizationsEn();

QuizQuestion q(
  int id, {
  int year = 2024,
  String topic = 'Algebra',
  String? prompt,
  String answer = 'yes',
  String? image,
  int? number,
}) => QuizQuestion(
  id: id,
  prompt: prompt ?? 'Question text $id',
  options: ['no', answer],
  correctIndex: 1,
  topic: topic,
  year: year,
  number: number,
  image: image == null ? null : QuizImage(path: '/p', sha256: image, size: 1),
);

/// [n] questions of each year: half Algebra, a quarter Sets, a quarter Calculus.
List<QuizQuestion> exams(List<int> years, {int n = 40}) => [
  for (final y in years)
    for (var i = 1; i <= n; i++)
      q(
        y * 100 + i,
        year: y,
        number: i,
        topic: ['Algebra', 'Sets', 'Algebra', 'Calculus'][i % 4],
      ),
];

Map<T, int> tally<T>(Iterable<T> all) => {
  for (final x in all.toSet()) x: all.where((y) => y == x).length,
};

const _on = {
  'access': {
    'topics': 'premium',
    'mistakes': 'premium',
    'mixed_exam': 'premium',
  },
};
const _free = {
  'access': {'mixed_exam': 'free'},
};

/// Two exams of 30 questions. The year is in the id: 4xx is 2024, 1xx is 2021.
FakeApi mixedServer({
  Map<String, Object?> config = _on,
  bool premium2021 = true,
  bool pictures = false,
}) {
  final subject = {
    ...subjectJson,
    'exams': [
      exam(11, 2024, quiz: examQuiz(31, questions: 30)),
      exam(14, 2021, quiz: examQuiz(34, premium: premium2021, questions: 30)),
    ],
  };
  return server(config: config)
    ..on('GET', '/subjects/1', (_) => (200, subject))
    ..on(
      'GET',
      '/quizzes/31',
      (_) => (
        200,
        quiz(31, 2024, [
          for (var i = 1; i <= 30; i++)
            question(400 + i, image: pictures && i <= 10),
        ]),
      ),
    )
    ..on(
      'GET',
      '/quizzes/34',
      (_) => (
        200,
        quiz(34, 2021, [
          for (var i = 1; i <= 30; i++) question(100 + i),
        ], premium: premium2021),
      ),
    );
}

/// Answers every question on screen with the first ([right]: the second) option.
Future<void> answerAll(WidgetTester t, int n, {int right = 0}) async {
  for (var i = 0; i < n; i++) {
    await t.tap(find.text(i < right ? 'B' : 'A'));
    await t.pump();
    await t.tap(find.text(i == n - 1 ? l.finish : l.nextQuestion));
    await t.pump(const Duration(milliseconds: 400));
  }
  await settle(t, rounds: 4);
}

Set<int> asked(Map<String, dynamic> attempt) => {
  for (final a in attempt['answers'] as List) (a as Map)['question_id'] as int,
};

void main() {
  group('which questions', () {
    test('the years take turns and every topic gets its share', () {
      final pool = exams([2021, 2022, 2023, 2024]);
      for (final seed in [1, 2, 3]) {
        final mix = pickMixed(pool, 40, random: Random(seed));
        expect(mix.map((q) => q.id).toSet(), hasLength(40));
        expect(tally(mix.map((q) => q.topic)), {
          'Algebra': 20,
          'Sets': 10,
          'Calculus': 10,
        });
        expect(tally(mix.map((q) => q.year)).values, everyElement(10));
      }
    });

    test('questions of earlier tries come back last', () {
      final pool = exams([2023, 2024]);
      final first = pickMixed(pool, 40).map((q) => q.id).toSet();
      final second = pickMixed(
        pool,
        40,
        used: {for (final id in first) id: 1},
      ).map((q) => q.id).toSet();
      expect(first.intersection(second), isEmpty);
      // All were used: those of the first try are the longest ago.
      final third = pickMixed(
        pool,
        40,
        used: {for (final id in first) id: 1, for (final id in second) id: 2},
      ).map((q) => q.id).toSet();
      expect(third, first);
    });

    test('two tries are not the same, and a small pool is used up', () {
      final pool = exams([2023, 2024]);
      List<int> ids(int seed) => [
        for (final q in pickMixed(pool, 20, random: Random(seed))) q.id,
      ];
      expect(ids(1), isNot(ids(2)));
      expect(pickMixed(pool.take(7).toList(), 20), hasLength(7));
      expect(pickMixed(const [], 20), isEmpty);
    });

    test('a question that came back in another year is there once', () {
      final pool = mixedPool([
        q(1, prompt: 'The opposite of “reject” is:', answer: 'accept'),
        q(
          2,
          year: 2023,
          prompt: 'the opposite of “reject”  is',
          answer: 'Accept',
        ),
        // Same words, another question.
        q(3, prompt: 'Which sentence is correct?', answer: 'I go.'),
        q(
          4,
          year: 2023,
          prompt: 'Which sentence is correct?',
          answer: 'He goes.',
        ),
        q(5, prompt: 'The type of the triangle below is:', image: 'a'),
        q(
          6,
          year: 2023,
          prompt: 'The type of the triangle below is:',
          image: 'b',
        ),
        q(7, prompt: 'ضدّ كلمة «الكرم»:', answer: 'البُخل'),
        q(8, year: 2022, prompt: 'ضد كلمة «الكرم»', answer: 'البخل'),
      ]);
      expect(pool.map((q) => q.id), [1, 3, 4, 5, 6, 7]);
    });

    test('a question that needs another one stays in its own exam', () {
      for (final p in [
        'Use your answer to question 12. What is the speed?',
        'In the previous question, who is right?',
        'According to the passage, where does Ali live?',
        'According to the poem, who is happy?',
        'Look at the figure above. What is it?',
        'حسب السؤال السابق، ما معنى الكلمة؟',
        'ما الفكرة الرئيسة في القطعة؟',
        "Su'aasha hore ka jawaab.",
      ]) {
        expect(standsAlone(q(1, prompt: p)), isFalse, reason: p);
      }
      for (final p in [
        'From the passage: “Good neighbors help.”\nWhat does “help” mean?',
        'اقرأ هذه الجمل من القطعة:\n«لن يتحقّق»\nما أداة النصب؟',
        'The voice speaking in the poem is called:',
        'What is the synonym of “previous”?',
        r'How many questions are in $3$ papers?',
      ]) {
        expect(standsAlone(q(1, prompt: p)), isTrue, reason: p);
      }
      expect(
        standsAlone(q(1, prompt: 'Name the part shown above.', image: 'a')),
        isTrue,
      );
    });

    test('questions about one passage follow each other', () {
      const poem =
          'The cold rain danced on the noisy tin roof all night, and nobody slept';
      final pool = [
        q(1, number: 1, prompt: '$poem\nWho slept?'),
        q(2, number: 5),
        q(3, number: 9, prompt: '$poem\nWhat danced?'),
        q(4, number: 3, year: 2023),
      ];
      expect(pickMixed(pool, 4).map((q) => q.id), [1, 3, 4, 2]);
    });

    test('the short exam has the same time for each question', () {
      const real = MixedLength(55, 120);
      expect(real.withCount(55).minutes, 120);
      expect(real.withCount(20).minutes, 45);
      expect(const MixedLength(51, 120).withCount(20).minutes, 45);
      expect(const MixedLength(55, null).withCount(20).minutes, isNull);
    });
  });

  group('the page', () {
    testWidgets('a full exam: questions, result, years, and then new ones', (
      t,
    ) async {
      final (a, c) = await open(t, '/subject/1', api: mixedServer());
      await tap(t, find.byKey(const Key('mixed-exam')));
      expect(find.text(l.mixedExamFrom(2, '2021', '2024')), findsOneWidget);
      expect(find.text(l.mixedBody(30, '2 hours')), findsOneWidget);
      expect(find.text(l.mixedBody(20, '1 h 20 min')), findsOneWidget);

      await tap(t, find.byKey(const Key('mixed-full')));
      expect(find.text('1 / 30'), findsOneWidget);
      expect(find.textContaining('1:59:'), findsOneWidget);
      await answerAll(t, 30, right: 21);

      expect(find.text('70%'), findsOneWidget);
      final sent = attempts(a).single;
      expect(
        (sent['mode'], sent['subject_id'], sent.containsKey('quiz_id')),
        ('mixed', 1, false),
      );
      final first = asked(sent);
      expect(first, hasLength(30));
      expect(first.where((id) => id > 400), hasLength(15));
      expect(c.read(mistakesProvider(1)), hasLength(9));

      await tap(t, find.text(l.seeAnswers));
      // By place in this exam, with the exam each one is from.
      expect(
        find.textContaining(RegExp(r'^20(21|24), question')),
        findsWidgets,
      );
      await tap(t, find.byIcon(Icons.chevron_left));

      await tap(t, find.text(l.done));
      expect(find.text(l.bestScoreLong(21, 30)), findsOneWidget);
      await tap(t, find.byKey(const Key('mixed-full')));
      await answerAll(t, 30);
      expect(asked(attempts(a).last).intersection(first), isEmpty);
    });

    testWidgets('no answers before the end, a way back, asks before leaving', (
      t,
    ) async {
      final (a, _) = await open(t, '/subject/1/mixed', api: mixedServer());
      await tap(t, find.byKey(const Key('mixed-short')));
      expect(find.text('1 / 20'), findsOneWidget);
      await tap(t, find.text('A'));
      expect(find.text('First step'), findsNothing);
      await tap(t, find.text(l.nextQuestion));
      await tap(t, find.text(l.back));
      expect(find.text('1 / 20'), findsOneWidget);
      await tap(t, find.byIcon(Icons.close).first);
      expect(find.text(l.quitQuizTitle), findsOneWidget);
      await tap(t, find.text(l.leave));
      expect(find.byKey(const Key('mixed-short')), findsOneWidget);
      expect(attempts(a), isEmpty);
    });

    testWidgets('without internet: from the phone, sent later', (t) async {
      final api = mixedServer(pictures: true);
      final (_, c) = await open(t, '/subject/1/mixed', api: api);
      c.read(routerProvider).pop();
      await settle(t);
      // No picture was ever loaded, so the 10 questions with one are left out.
      api.handlers.removeWhere(
        (k, _) => k.contains('image') || k == 'POST /attempts',
      );
      api.handlers.remove('GET /quizzes/31');
      api.handlers.remove('GET /quizzes/34');
      await open2(t, c, '/subject/1/mixed');
      await tap(t, find.byKey(const Key('mixed-full')));
      expect(find.text('1 / 30'), findsOneWidget);
      await answerAll(t, 30);
      expect(find.text(l.sentLater), findsOneWidget);
      final waiting = c.read(progressRepositoryProvider).pending().single;
      expect(asked(waiting).where((id) => id > 400 && id <= 410), isEmpty);
    });

    testWidgets('one year on the phone and no internet: says so', (t) async {
      final api = mixedServer()..handlers.remove('GET /quizzes/34');
      await open(t, '/subject/1/mixed', api: api);
      expect(find.byKey(const Key('mixed-full')), findsNothing);
      expect(find.text(l.noInternetBody), findsOneWidget);
    });
  });

  group('who has it', () {
    final card = find.byKey(const Key('mixed-exam'));

    testWidgets('without Premium: the offer', (t) async {
      final (a, _) = await open(
        t,
        '/subject/1',
        premium: false,
        api: mixedServer(),
      );
      await tap(t, card);
      expect(find.text(l.mixedGateTitle), findsOneWidget);
      expect(find.byKey(const Key('mixed-full')), findsNothing);
      expect(a.requests.where((r) => r.path.startsWith('/quizzes')), isEmpty);
    });

    testWidgets('free, but only one free exam: still the offer', (t) async {
      await open(
        t,
        '/subject/1/mixed',
        premium: false,
        api: mixedServer(config: _free),
      );
      expect(find.text(l.mixedGateTitle), findsOneWidget);
    });

    testWidgets('free, with two free exams: opens', (t) async {
      await open(
        t,
        '/subject/1/mixed',
        premium: false,
        api: mixedServer(config: _free, premium2021: false),
      );
      expect(find.byKey(const Key('mixed-full')), findsOneWidget);
    });

    testWidgets('hidden with one year, when off, and on an old server', (
      t,
    ) async {
      final one = {
        ...subjectJson,
        'exams': [exam(11, 2024, quiz: examQuiz(31))],
      };
      await open(
        t,
        '/subject/1',
        api: mixedServer()..on('GET', '/subjects/1', (_) => (200, one)),
      );
      expect(card, findsNothing);
      await open(
        t,
        '/subject/1',
        api: mixedServer(
          config: {
            ..._on,
            'features': {'mixed_exam': false},
          },
        ),
      );
      expect(card, findsNothing);
      await open(t, '/subject/1', api: mixedServer(config: const {}));
      expect(card, findsNothing);
    });
  });
}

Future<void> open2(WidgetTester t, ProviderContainer c, String path) async {
  c.read(routerProvider).push(path).ignore();
  await settle(t);
}
