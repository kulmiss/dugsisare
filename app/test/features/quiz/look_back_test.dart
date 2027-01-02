import 'package:dugsisare/features/quiz/quiz_engine.dart';
import 'package:dugsisare/features/quiz/quiz_models.dart';
import 'package:dugsisare/features/quiz/result_view.dart';
import 'package:dugsisare/features/quiz/your_answers.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import 'exam_quiz_test.dart'
    show answer, attempts, open, question, quiz, server, tap;

final l = AppLocalizationsEn();

QuizSession _session(QuizMode mode, {int count = 4}) => QuizSession(
  QuizData(
    id: 1,
    subjectId: 1,
    title: 'Made up',
    isPremium: false,
    questions: [
      for (var i = 0; i < count; i++)
        QuizQuestion(
          id: i + 1,
          prompt: '$i',
          options: const ['x', 'y'],
          correctIndex: 1,
        ),
    ],
  ),
  mode: mode,
);

Finder _cell(int n) => find.byKey(Key('answer-$n'));
final _button = find.byKey(const Key('your-answers'));

FakeApi _long() => server()
  ..on(
    'GET',
    '/quizzes/31',
    (_) => (
      200,
      quiz(31, 2024, [for (var i = 1; i <= 55; i++) question(100 + i)]),
    ),
  );

void main() {
  group('looking back, the rules', () {
    test('practice goes back, but an answer cannot be changed', () {
      final s = _session(QuizMode.practice);
      expect(s.canGoBack, isFalse);
      s
        ..choose(0)
        ..next()
        ..back();
      expect((s.index, s.revealed), (0, true));
      s.choose(1);
      expect(s.answers[0], 0);
    });

    test('only answered questions and the next one open', () {
      final s = _session(QuizMode.exam)
        ..choose(0)
        ..next()
        ..choose(1)
        ..next();
      expect(
        [for (var i = 0; i < 4; i++) s.canOpen(i)],
        [true, true, true, false],
      );
      s.goTo(3);
      expect(s.index, 2);
      s.goTo(0);
      expect((s.index, s.stoppedAt), (0, 2));
    });

    test('a question added in the middle must be answered before the end', () {
      final s = _session(QuizMode.practice)
        ..restore({1: 1, 3: 1, 4: 1}, Duration.zero);
      expect(s.index, 1);
      s.goTo(3);
      expect(s.isLast, isFalse);
      s.next();
      expect((s.index, s.finished), (1, false));
      s
        ..choose(1)
        ..goTo(3);
      expect(s.isLast, isTrue);
      s.next();
      expect(s.finished, isTrue);
    });
  });

  testWidgets('practice: back, and the list with right and wrong', (t) async {
    final (a, _) = await open(t, '/quiz/31?mode=practice');
    expect(find.text(l.back), findsNothing);
    await answer(t, 'wrong 101');
    await answer(t, 'right 102');
    await tap(t, find.text(l.back));
    await tap(t, find.text(l.back));
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text(l.notQuiteAnswer('B')), findsOneWidget);
    await tap(t, find.text('right 101'));
    expect(find.text(l.notQuiteAnswer('B')), findsOneWidget);

    await tap(t, _button);
    expect(find.text(l.rightWrongLeft(1, 1, 1)), findsOneWidget);
    expect(
      find.bySemanticsLabel('${l.cellChose(1, 'A')} ${l.cellWrong}'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('${l.cellChose(2, 'B')} ${l.cellRight}'),
      findsOneWidget,
    );
    await tap(t, _cell(2));
    expect(find.byType(YourAnswersPage), findsNothing);
    expect(find.text('2 / 3'), findsOneWidget);

    await tap(t, _button);
    await tap(t, find.text(l.goToQuestion(3)));
    await answer(t, 'right 103', last: true);
    expect(find.byType(ResultView), findsOneWidget);
    expect(attempts(a).single['answers'], [
      {'question_id': 101, 'chosen': 0},
      {'question_id': 102, 'chosen': 1},
      {'question_id': 103, 'chosen': 1},
    ]);
  });

  testWidgets('practice left while looking back goes on where it stopped', (
    t,
  ) async {
    await open(t, '/subject/1/exam/11');
    await tap(t, find.byKey(const Key('mode-practice')));
    await answer(t, 'right 101');
    await answer(t, 'right 102');
    await tap(t, find.text(l.back));
    await tap(t, find.byIcon(Icons.close));
    expect(find.text(l.continueFrom(3)), findsOneWidget);
    await tap(t, find.byKey(const Key('mode-practice')));
    expect(find.text('3 / 3'), findsOneWidget);
    await tap(t, find.text(l.back));
    expect(find.text(l.correctDot), findsOneWidget);
  });

  testWidgets('exam mode: the list never tells right from wrong', (t) async {
    final (a, _) = await open(t, '/quiz/31?mode=exam');
    await answer(t, 'wrong 101');
    await answer(t, 'right 102');
    await tap(t, _button);
    expect(find.text(l.answeredLeft(2, 1)), findsOneWidget);
    expect(find.textContaining('1:59:'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byIcon(Icons.close), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'chose [A-Z]\. Right')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'chose [A-Z]\. Wrong')), findsNothing);
    Color? fill(int n) =>
        ((t.widget<Ink>(
                  find.descendant(of: _cell(n), matching: find.byType(Ink)),
                )).decoration!
                as BoxDecoration)
            .color;
    expect(fill(1), fill(2));

    // The phone's back button only closes the list.
    await t.binding.handlePopRoute();
    await settle(t, rounds: 4);
    expect(find.text(l.quitQuizTitle), findsNothing);
    expect(find.text('3 / 3'), findsOneWidget);

    await tap(t, _button);
    await tap(t, _cell(1));
    await tap(t, find.text('right 101'));
    await tap(t, _button);
    await tap(t, find.text(l.goToQuestion(3)));
    await answer(t, 'right 103', last: true);
    expect(
      [for (final x in attempts(a).single['answers'] as List) x['chosen']],
      [1, 1, 1],
    );
  });

  testWidgets('exam mode: time runs out while the list is open', (t) async {
    final (a, _) = await open(
      t,
      '/quiz/31?mode=exam',
      api: server()
        ..on(
          'GET',
          '/quizzes/31',
          (_) => (
            200,
            {
              ...quiz(31, 2024, [question(101), question(102)]),
              'time_limit_minutes': 1,
            },
          ),
        ),
    );
    await answer(t, 'right 101');
    await tap(t, _button);
    expect(find.byType(YourAnswersPage), findsOneWidget);
    for (var i = 0; i < 62; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    await settle(t);
    expect(find.byType(YourAnswersPage), findsNothing);
    expect(find.byType(ResultView), findsOneWidget);
    expect(attempts(a), hasLength(1));
  });

  testWidgets('a topic has Back and the list too', (t) async {
    await open(t, '/practice/1?topic=Algebra');
    await answer(t, 'wrong 101');
    await tap(t, find.text(l.back));
    expect(find.text(l.notQuiteAnswer('B')), findsOneWidget);
    await tap(t, _button);
    expect(find.text(l.rightWrongLeft(0, 1, 3)), findsOneWidget);
    await tap(t, _cell(4)); // Not reached yet.
    expect(find.byType(YourAnswersPage), findsOneWidget);
    await tap(t, find.byIcon(Icons.chevron_left));
    expect(find.text('1 / 4'), findsOneWidget);
    await tap(t, find.byIcon(Icons.close).first);
  });

  testWidgets('one question alone has no list', (t) async {
    await open(t, '/practice/1?topic=Quadratic%20equations');
    expect(find.text('1 / 1'), findsOneWidget);
    expect(_button, findsNothing);
  });

  for (final (name, size, text) in const [
    ('small phone', Size(320, 568), 1.0),
    ('large text', Size(360, 740), 2.0),
    ('sideways', Size(740, 360), 1.3),
  ]) {
    for (final mode in ['practice', 'exam']) {
      testWidgets('55 questions fit: $name, $mode', (t) async {
        final (_, ProviderContainer _) = await open(
          t,
          '/quiz/31?mode=$mode',
          api: _long(),
          screen: size,
          textScale: text,
        );
        await answer(t, 'wrong 101');
        await answer(t, 'right 102');
        await tap(t, _button);
        await t.scrollUntilVisible(
          _cell(55),
          200,
          scrollable: find.descendant(
            of: find.byType(YourAnswersPage),
            matching: find.byType(Scrollable),
          ),
        );
        await tap(t, find.text(l.goToQuestion(3)));
        expect(find.text('3 / 55'), findsOneWidget);
      });
    }
  }
}
