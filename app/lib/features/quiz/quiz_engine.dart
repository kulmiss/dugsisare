import 'quiz_models.dart';

enum QuizMode { practice, exam }

class ResultItem {
  const ResultItem(this.question, this.chosen);
  final QuizQuestion question;
  final int? chosen;
  bool get isCorrect => chosen == question.correctIndex;
}

class QuizResult {
  const QuizResult({required this.items, required this.elapsed});
  final List<ResultItem> items;
  final Duration elapsed;
  int get total => items.length;
  int get correct => items.where((i) => i.isCorrect).length;
  int get accuracyPercent => total == 0 ? 0 : (correct * 100 / total).round();
}

/// Pure quiz logic, no UI. Practice: answer shows at once. Exam: answers show at the end.
class QuizSession {
  QuizSession(this.quiz, {required this.mode, this.timerOn = false})
    : answers = List<int?>.filled(quiz.questions.length, null);

  final QuizData quiz;
  final QuizMode mode;
  final bool timerOn;
  final List<int?> answers;
  int index = 0;
  bool finished = false;
  bool _revealed = false;

  QuizQuestion get current => quiz.questions[index];
  bool get revealed => _revealed;
  bool get isLast => index == quiz.questions.length - 1;
  bool get canGoNext => answers[index] != null;

  bool isCorrect(int option) => option == current.correctIndex;

  void choose(int option) {
    if (finished || _revealed) return;
    answers[index] = option;
    if (mode == QuizMode.practice) _revealed = true;
  }

  void next() {
    if (!canGoNext) return;
    if (isLast) {
      finished = true;
    } else {
      index++;
      _revealed = false;
    }
  }

  void finishNow() => finished = true;

  Duration? timeLeft(Duration elapsed) {
    final limit = quiz.timeLimitMinutes;
    if (!timerOn || limit == null) return null;
    final left = Duration(minutes: limit) - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  QuizResult result({required Duration elapsed}) => QuizResult(
    items: [
      for (var i = 0; i < quiz.questions.length; i++)
        ResultItem(quiz.questions[i], answers[i]),
    ],
    elapsed: elapsed,
  );
}
