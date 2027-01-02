import 'quiz_models.dart';

/// Practice and exam: one exam. Topic, mistakes, saved and mixed (a timed exam): questions
/// of several exams together.
enum QuizMode {
  practice,
  exam,
  topic,
  mistakes,
  saved,
  mixed;

  /// Exam mode keeps the answers hidden until the end.
  bool get showsAnswers => this != exam && this != mixed;

  /// Questions of several exams: they have a subject and no quiz.
  bool get isMixed => this != practice && this != exam;
}

class ResultItem {
  const ResultItem(this.question, this.chosen);
  final QuizQuestion question;
  final int? chosen;
  bool get isCorrect => chosen == question.correctIndex;
}

/// How many questions of one topic were right.
class TopicResult {
  const TopicResult(this.topic, this.correct, this.total);
  final String topic;
  final int correct;
  final int total;
  double get fraction => total == 0 ? 0 : correct / total;
  bool get isWeak => fraction < weakBelow;
}

/// A topic under this share of right answers needs practice. Same as on the server.
const weakBelow = 0.65;

class QuizResult {
  const QuizResult({required this.items, required this.elapsed});
  final List<ResultItem> items;
  final Duration elapsed;
  int get total => items.length;
  int get correct => items.where((i) => i.isCorrect).length;
  int get wrong => total - correct;
  int get accuracyPercent => total == 0 ? 0 : (correct * 100 / total).round();

  /// Weakest topic first. Empty when the questions have no topics.
  List<TopicResult> get byTopic {
    final right = <String, int>{};
    final all = <String, int>{};
    for (final i in items) {
      final t = i.question.topic;
      if (t == null) continue;
      all[t] = (all[t] ?? 0) + 1;
      right[t] = (right[t] ?? 0) + (i.isCorrect ? 1 : 0);
    }
    return [for (final t in all.keys) TopicResult(t, right[t]!, all[t]!)]
      ..sort((a, b) {
        final byShare = a.fraction.compareTo(b.fraction);
        // Two topics as weak as each other: the one with more questions counts more.
        return byShare != 0 ? byShare : b.total.compareTo(a.total);
      });
  }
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

  /// Time spent before, for a practice that goes on from last time.
  Duration before = Duration.zero;

  QuizQuestion get current => quiz.questions[index];
  bool get revealed => mode.showsAnswers && answers[index] != null;
  bool get isLast => index == quiz.questions.length - 1;
  bool get canGoNext => answers[index] != null;
  int get answered => answers.where((a) => a != null).length;

  /// Going back is for changing an answer, so only in Exam mode.
  bool get canGoBack => !mode.showsAnswers && index > 0 && !finished;

  bool isCorrect(int option) => option == current.correctIndex;

  void choose(int option) {
    if (finished || revealed) return;
    answers[index] = option;
  }

  void next() {
    if (!canGoNext) return;
    if (isLast) {
      finished = true;
    } else {
      index++;
    }
  }

  void back() {
    if (canGoBack) index--;
  }

  void finishNow() => finished = true;

  /// Goes on where the student stopped: the first question without an answer.
  /// Answers are kept by question, so a corrected or added question does no harm.
  void restore(Map<int, int> saved, Duration spent) {
    for (final (i, q) in quiz.questions.indexed) {
      final a = saved[q.id];
      if (a != null && a < q.options.length) answers[i] = a;
    }
    final open = answers.indexOf(null);
    index = open < 0 ? answers.length - 1 : open;
    before = spent;
  }

  Map<int, int> get saved => {
    for (final (i, q) in quiz.questions.indexed) q.id: ?answers[i],
  };

  Duration? timeLeft(Duration elapsed) {
    final limit = quiz.timeLimitMinutes;
    if (!timerOn || limit == null) return null;
    final left = Duration(minutes: limit) - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  QuizResult result({required Duration elapsed, bool answeredOnly = false}) =>
      QuizResult(
        items: [
          for (var i = 0; i < quiz.questions.length; i++)
            if (!answeredOnly || answers[i] != null)
              ResultItem(quiz.questions[i], answers[i]),
        ],
        elapsed: before + elapsed,
      );
}
