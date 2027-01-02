/// The picture of a question, like a triangle or a graph.
class QuizImage {
  const QuizImage({
    required this.path,
    required this.sha256,
    required this.size,
    this.width,
    this.height,
  });

  /// Below the API address. Needs the sign-in, like every file.
  final String path;
  final String sha256;
  final int size;
  final int? width;
  final int? height;

  static QuizImage? fromJson(Object? j) {
    if (j is! Map || j['path'] is! String || j['sha256'] is! String) {
      return null;
    }
    return QuizImage(
      path: j['path'] as String,
      sha256: j['sha256'] as String,
      size: (j['size'] as num?)?.toInt() ?? 0,
      width: (j['width'] as num?)?.toInt(),
      height: (j['height'] as num?)?.toInt(),
    );
  }
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.explanation,
    this.steps = const [],
    this.number,
    this.topic,
    this.image,
    this.year,
    this.quizId = 0,
    this.subjectId = 0,
  });
  final int id;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String? explanation;

  /// How to solve it, one step after the other. Without steps, [explanation] shows.
  final List<String> steps;

  /// The number on the exam paper.
  final int? number;
  final String? topic;
  final QuizImage? image;

  /// The year of its exam, for questions of several exams together.
  final int? year;

  /// Where it comes from, to find it again once it is saved.
  final int quizId;
  final int subjectId;

  factory QuizQuestion.fromJson(
    Map<String, dynamic> j, {
    int? year,
    int quizId = 0,
    int subjectId = 0,
  }) => QuizQuestion(
    id: j['id'] as int,
    prompt: j['prompt'] as String,
    options: (j['options'] as List).map((e) => e.toString()).toList(),
    correctIndex: j['correct_index'] as int,
    explanation: j['explanation'] as String?,
    steps: ((j['steps'] as List?) ?? const []).map((e) => '$e').toList(),
    number: (j['number'] as num?)?.toInt(),
    topic: switch (j['topic']) {
      final String t when t.isNotEmpty => t,
      _ => null,
    },
    image: QuizImage.fromJson(j['image']),
    year: year,
    quizId: quizId,
    subjectId: subjectId,
  );
}

class QuizData {
  const QuizData({
    required this.id,
    required this.subjectId,
    required this.title,
    required this.isPremium,
    required this.questions,
    this.timeLimitMinutes,
    this.examId,
    this.year,
    int? total,
  }) : total = total ?? questions.length;
  final int id;
  final int subjectId;
  final int? examId;
  final String title;
  final int? year;
  final bool isPremium;
  final int? timeLimitMinutes;
  final List<QuizQuestion> questions;

  /// Questions of the whole exam. More than [questions] when only some are free to try.
  final int total;

  factory QuizData.fromJson(Map<String, dynamic> j) {
    final year = (j['year'] as num?)?.toInt();
    final id = j['id'] as int;
    final subjectId = (j['subject_id'] as int?) ?? 0;
    return QuizData(
      id: id,
      subjectId: subjectId,
      examId: j['exam_id'] as int?,
      title: j['title'] as String,
      year: year,
      isPremium: (j['is_premium'] as bool?) ?? false,
      timeLimitMinutes: j['time_limit_minutes'] as int?,
      total: (j['total'] as num?)?.toInt(),
      questions: (j['questions'] as List)
          .cast<Map<String, dynamic>>()
          .map(
            (q) => QuizQuestion.fromJson(
              q,
              year: year,
              quizId: id,
              subjectId: subjectId,
            ),
          )
          .toList(),
    );
  }
}
