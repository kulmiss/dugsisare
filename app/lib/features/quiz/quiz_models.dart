class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.explanation,
  });
  final int id;
  final String prompt;
  final List<String> options;
  final int correctIndex;
  final String? explanation;

  factory QuizQuestion.fromJson(Map<String, dynamic> j) => QuizQuestion(
    id: j['id'] as int,
    prompt: j['prompt'] as String,
    options: (j['options'] as List).map((e) => e.toString()).toList(),
    correctIndex: j['correct_index'] as int,
    explanation: j['explanation'] as String?,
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
  });
  final int id;
  final int subjectId;
  final String title;
  final bool isPremium;
  final int? timeLimitMinutes;
  final List<QuizQuestion> questions;

  factory QuizData.fromJson(Map<String, dynamic> j) => QuizData(
    id: j['id'] as int,
    subjectId: (j['subject_id'] as int?) ?? 0,
    title: j['title'] as String,
    isPremium: (j['is_premium'] as bool?) ?? false,
    timeLimitMinutes: j['time_limit_minutes'] as int?,
    questions: (j['questions'] as List)
        .cast<Map<String, dynamic>>()
        .map(QuizQuestion.fromJson)
        .toList(),
  );
}
