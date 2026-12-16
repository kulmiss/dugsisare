import 'package:dugsisare/features/quiz/quiz_engine.dart';
import 'package:dugsisare/features/quiz/quiz_models.dart';
import 'package:flutter_test/flutter_test.dart';

final quiz = QuizData(
  id: 7,
  subjectId: 1,
  title: 'Algebra',
  isPremium: false,
  timeLimitMinutes: 5,
  questions: const [
    QuizQuestion(
      id: 1,
      prompt: '2+2',
      options: ['3', '4'],
      correctIndex: 1,
      explanation: 'Count',
    ),
    QuizQuestion(id: 2, prompt: '3+3', options: ['6', '7'], correctIndex: 0),
    QuizQuestion(
      id: 3,
      prompt: '1+1',
      options: ['2', '3', '4'],
      correctIndex: 0,
    ),
  ],
);

void main() {
  test('practice mode shows the answer right after each pick and locks it', () {
    final s = QuizSession(quiz, mode: QuizMode.practice);
    expect(s.current.prompt, '2+2');
    s.choose(0);
    expect(s.revealed, isTrue);
    expect(s.isCorrect(0), isFalse);
    s.choose(1); // cannot change after reveal
    expect(s.answers[0], 0);
    s.next();
    expect(s.index, 1);
  });

  test('exam mode hides answers and allows changing the pick until next', () {
    final s = QuizSession(quiz, mode: QuizMode.exam);
    s.choose(0);
    expect(s.revealed, isFalse);
    s.choose(1);
    expect(s.answers[0], 1);
  });

  test('score, accuracy and the answer list at the end', () {
    final s = QuizSession(quiz, mode: QuizMode.exam);
    s
      ..choose(1)
      ..next()
      ..choose(1)
      ..next()
      ..choose(0)
      ..next();
    expect(s.finished, isTrue);
    final r = s.result(elapsed: const Duration(seconds: 198));
    expect(r.correct, 2);
    expect(r.total, 3);
    expect(r.accuracyPercent, 67);
    expect(r.elapsed.inSeconds, 198);
    expect(r.items[1].chosen, 1);
    expect(r.items[1].isCorrect, isFalse);
  });

  test('unanswered questions count as wrong', () {
    final s = QuizSession(quiz, mode: QuizMode.exam)..finishNow();
    final r = s.result(elapsed: Duration.zero);
    expect(r.correct, 0);
    expect(r.items.every((i) => i.chosen == null), isTrue);
  });

  test('cannot go next without an answer', () {
    final s = QuizSession(quiz, mode: QuizMode.practice);
    expect(s.canGoNext, isFalse);
    s.choose(1);
    expect(s.canGoNext, isTrue);
  });

  test('timer: time left counts down and reaches zero', () {
    final s = QuizSession(quiz, mode: QuizMode.exam, timerOn: true);
    expect(s.timeLeft(const Duration(minutes: 1)), const Duration(minutes: 4));
    expect(s.timeLeft(const Duration(minutes: 9)), Duration.zero);
    final noTimer = QuizSession(quiz, mode: QuizMode.exam);
    expect(noTimer.timeLeft(const Duration(minutes: 1)), isNull);
  });
}
