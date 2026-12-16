import '../../features/progress/progress_models.dart';

enum ContentKind { exam, textbook }

class SubjectSummary {
  const SubjectSummary({
    required this.id,
    required this.name,
    required this.icon,
    required this.examCount,
    required this.bookCount,
    required this.quizCount,
  });

  final int id;
  final String name;
  final String icon;
  final int examCount;
  final int bookCount;
  final int quizCount;

  factory SubjectSummary.fromJson(Map<String, dynamic> j) => SubjectSummary(
    id: j['id'] as int,
    name: j['name'] as String,
    icon: (j['icon'] as String?) ?? 'book',
    examCount: (j['exam_count'] as int?) ?? 0,
    bookCount: (j['book_count'] as int?) ?? 0,
    quizCount: (j['quiz_count'] as int?) ?? 0,
  );
}

class Catalog {
  const Catalog({required this.gradeName, required this.subjects});
  final String gradeName;
  final List<SubjectSummary> subjects;

  factory Catalog.fromJson(Map<String, dynamic> j) {
    final grades = (j['grades'] as List).cast<Map<String, dynamic>>();
    if (grades.isEmpty) return const Catalog(gradeName: '', subjects: []);
    final g =
        grades.first; // v1 has Form 4 only; the model supports more grades.
    return Catalog(
      gradeName: g['name'] as String,
      subjects: (g['subjects'] as List)
          .cast<Map<String, dynamic>>()
          .map(SubjectSummary.fromJson)
          .toList(),
    );
  }
}

/// An exam paper or a textbook: one PDF.
class ContentItem {
  const ContentItem({
    required this.kind,
    required this.id,
    required this.subjectId,
    required this.subjectName,
    required this.title,
    required this.isPremium,
    required this.isNew,
    required this.size,
    this.sha256,
    this.year,
    this.paper,
  });

  final ContentKind kind;
  final int id;
  final int subjectId;
  final String subjectName;
  final String title;
  final bool isPremium;
  final bool isNew;
  final int size;
  final String? sha256;
  final int? year;
  final int? paper;

  String get key => '${kind.name}:$id';

  factory ContentItem.fromJson(
    Map<String, dynamic> j,
    ContentKind kind,
    int subjectId,
    String subjectName,
  ) => ContentItem(
    kind: kind,
    id: j['id'] as int,
    subjectId: subjectId,
    subjectName: subjectName,
    title: j['title'] as String,
    isPremium: (j['is_premium'] as bool?) ?? false,
    isNew: (j['is_new'] as bool?) ?? false,
    size: (j['size'] as int?) ?? 0,
    sha256: j['sha256'] as String?,
    year: j['year'] as int?,
    paper: j['paper'] as int?,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'id': id,
    'subject_id': subjectId,
    'subject_name': subjectName,
    'title': title,
    'is_premium': isPremium,
    'is_new': isNew,
    'size': size,
    'sha256': sha256,
    'year': year,
    'paper': paper,
  };

  factory ContentItem.fromStored(Map<String, dynamic> j) =>
      ContentItem.fromJson(
        j,
        ContentKind.values.byName(j['kind'] as String),
        j['subject_id'] as int,
        j['subject_name'] as String,
      );
}

class QuizSummary {
  const QuizSummary({
    required this.id,
    required this.title,
    required this.isPremium,
    required this.questionCount,
    this.timeLimitMinutes,
  });
  final int id;
  final String title;
  final bool isPremium;
  final int questionCount;
  final int? timeLimitMinutes;

  factory QuizSummary.fromJson(Map<String, dynamic> j) => QuizSummary(
    id: j['id'] as int,
    title: j['title'] as String,
    isPremium: (j['is_premium'] as bool?) ?? false,
    questionCount: (j['question_count'] as int?) ?? 0,
    timeLimitMinutes: j['time_limit_minutes'] as int?,
  );
}

class SubjectDetail {
  const SubjectDetail({
    required this.id,
    required this.name,
    required this.icon,
    required this.exams,
    required this.textbooks,
    required this.quizzes,
  });
  final int id;
  final String name;
  final String icon;
  final List<ContentItem> exams;
  final List<ContentItem> textbooks;
  final List<QuizSummary> quizzes;

  factory SubjectDetail.fromJson(Map<String, dynamic> j) {
    final id = j['id'] as int;
    final name = j['name'] as String;
    List<Map<String, dynamic>> list(String k) =>
        ((j[k] as List?) ?? const []).cast<Map<String, dynamic>>();
    return SubjectDetail(
      id: id,
      name: name,
      icon: (j['icon'] as String?) ?? 'book',
      exams: list('exams')
          .map((e) => ContentItem.fromJson(e, ContentKind.exam, id, name))
          .toList(),
      textbooks: list('textbooks')
          .map((e) => ContentItem.fromJson(e, ContentKind.textbook, id, name))
          .toList(),
      quizzes: list('quizzes').map(QuizSummary.fromJson).toList(),
    );
  }
}

class AppConfig {
  const AppConfig({
    this.exam = const ExamCountdown(),
    required this.maintenance,
    required this.minAppVersion,
    required this.priceMonthly,
    required this.priceYearly,
    this.announcement,
    this.supportWhatsapp,
    this.supportEmail,
  });

  final bool maintenance;
  final String? announcement;
  final String minAppVersion;
  final String priceMonthly;
  final String priceYearly;
  final String? supportWhatsapp;
  final String? supportEmail;

  /// National exam date and days left, set by the admin.
  final ExamCountdown exam;

  static const fallback = AppConfig(
    maintenance: false,
    minAppVersion: '1.0.0',
    priceMonthly: '1.00',
    priceYearly: '8.00',
  );

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final p = (j['prices'] as Map?)?.cast<String, dynamic>() ?? const {};
    final s = (j['support'] as Map?)?.cast<String, dynamic>() ?? const {};
    return AppConfig(
      maintenance: (j['maintenance'] as bool?) ?? false,
      announcement: j['announcement'] as String?,
      minAppVersion: (j['min_app_version'] as String?) ?? '1.0.0',
      priceMonthly: (p['monthly'] as String?) ?? '1.00',
      priceYearly: (p['yearly'] as String?) ?? '8.00',
      supportWhatsapp: s['whatsapp'] as String?,
      supportEmail: s['email'] as String?,
      exam: ExamCountdown.fromJson(
        (j['exam'] as Map?)?.cast<String, dynamic>(),
      ),
    );
  }
}
