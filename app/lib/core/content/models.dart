import '../../features/progress/progress_models.dart';

enum ContentKind { exam, textbook, solution }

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

/// A school year, like "Grade 12", with its subjects.
class Grade {
  const Grade({
    required this.id,
    required this.name,
    required this.subjects,
    this.order = 0,
    this.exam,
  });
  final int id;
  final String name;
  final int order;
  final List<SubjectSummary> subjects;

  /// The national exam of this grade. Without a date the grade has none;
  /// null means a list saved before the server sent dates per grade.
  final ExamCountdown? exam;

  factory Grade.fromJson(Map<String, dynamic> j) {
    final date = DateTime.tryParse((j['exam_date'] as String?) ?? '');
    return Grade(
      id: j['id'] as int,
      name: j['name'] as String,
      order: (j['order'] as int?) ?? 0,
      // The phone counts the days from the date.
      exam: !j.containsKey('exam_date')
          ? null
          : ExamCountdown(date: date, daysLeft: date == null ? null : 0),
      subjects: (j['subjects'] as List)
          .cast<Map<String, dynamic>>()
          .map(SubjectSummary.fromJson)
          .toList(),
    );
  }

  Grade visible(AppFeatures f) => Grade(
    id: id,
    name: name,
    order: order,
    exam: exam,
    subjects: [
      for (final s in subjects)
        if ((f.exams && s.examCount > 0) ||
            (f.textbooks && s.bookCount > 0) ||
            (f.quizzes && s.quizCount > 0))
          SubjectSummary(
            id: s.id,
            name: s.name,
            icon: s.icon,
            examCount: f.exams ? s.examCount : 0,
            bookCount: f.textbooks ? s.bookCount : 0,
            quizCount: f.quizzes ? s.quizCount : 0,
          ),
    ],
  );
}

class Catalog {
  const Catalog({required this.grades, this.pickedId});

  /// Lowest grade first.
  final List<Grade> grades;

  /// The student's choice. It can be a grade that was hidden or emptied since.
  final int? pickedId;

  Grade? get _picked => grades.where((g) => g.id == pickedId).firstOrNull;

  /// The picked grade, or the highest one (Grade 12) until the student picks.
  Grade? get grade => _picked ?? grades.lastOrNull;

  List<SubjectSummary> get subjects => grade?.subjects ?? const [];

  /// True when the student still has to say which grade they are in.
  bool get needsGrade => grades.length > 1 && _picked == null;

  /// True for a subject of a grade that is not on screen. A subject the list does not
  /// know (removed or hidden since) is not "other": its saved files must stay reachable.
  bool isOtherGrade(int subjectId) {
    bool has(Grade g) => g.subjects.any((s) => s.id == subjectId);
    final g = grade;
    return g != null && !has(g) && grades.any(has);
  }

  Catalog forGrade(int? id) => Catalog(grades: grades, pickedId: id);

  /// Only what the admin has switched on, so a saved list never shows hidden content.
  /// A grade with nothing to open is left out.
  Catalog visible(AppFeatures f) => Catalog(
    grades: [
      for (final g in grades.map((g) => g.visible(f)))
        if (g.subjects.isNotEmpty) g,
    ],
    pickedId: pickedId,
  );

  factory Catalog.fromJson(Map<String, dynamic> j) => Catalog(
    grades:
        (j['grades'] as List)
            .cast<Map<String, dynamic>>()
            .map(Grade.fromJson)
            .toList()
          ..sort((a, b) => a.order.compareTo(b.order)),
  );
}

/// An exam paper, its solutions or a textbook: one PDF.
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
    this.solution,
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

  /// The same paper with the answers worked out. Null until the admin adds one.
  /// It has the id of its exam, and its own free or Premium.
  final ContentItem? solution;

  /// True for an exam and its solutions: these have a year and a paper number.
  bool get isPaper => kind != ContentKind.textbook;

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
    solution: switch (j['solution']) {
      final Map<String, dynamic> s => ContentItem.fromJson(
        {...s, 'id': j['id'], 'year': j['year'], 'paper': j['paper']},
        ContentKind.solution,
        subjectId,
        subjectName,
      ),
      _ => null,
    },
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

  /// A copy saved on the phone. "New" is only true for a week, so it is not taken from it.
  factory ContentItem.fromStored(Map<String, dynamic> j) =>
      ContentItem.fromJson(
        {...j, 'is_new': false},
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

/// What the admin has switched on. Everything is on unless the server says it is off.
class AppFeatures {
  const AppFeatures([this._off = const {}]);
  final Set<String> _off;

  factory AppFeatures.fromJson(Map<String, dynamic>? j) => AppFeatures({
    for (final e in (j ?? const {}).entries)
      if (e.value == false) e.key,
  });

  bool on(String key) => !_off.contains(key);
  bool get exams => on('exams');
  bool get solutions => exams && on('solutions');
  bool get textbooks => on('textbooks');
  bool get quizzes => on('quizzes');
  bool get downloads => on('downloads');
  bool get premiumPurchase => on('premium_purchase');
  bool get progress => on('progress');
  bool get studyPlan => on('study_plan');
  bool get streaks => on('streaks');
  bool get examCountdown => on('exam_countdown');
  bool get notifyNewContent => on('notify_new_content');
  bool get notifyNewQuizzes => on('notify_new_quizzes');
  bool get notifyDailyReminder => on('notify_daily_reminder');
  bool get notifyStreak => on('notify_streak');
  bool get ratingPrompt => on('rating_prompt');
  bool get shareApp => on('share_app');

  /// Exam papers and textbooks hide with their own switch.
  bool showsKind(ContentKind k) => switch (k) {
    ContentKind.exam => exams,
    ContentKind.textbook => textbooks,
    ContentKind.solution => solutions,
  };

  /// Any notification type the student can still turn on or off.
  bool get anyNotification =>
      notifyNewContent ||
      notifyNewQuizzes ||
      notifyDailyReminder ||
      (notifyStreak && streaks);

  @override
  bool operator ==(Object other) =>
      other is AppFeatures &&
      other._off.length == _off.length &&
      other._off.containsAll(_off);

  @override
  int get hashCode => Object.hashAllUnordered(_off);
}

class AppConfig {
  const AppConfig({
    this.exam = const ExamCountdown(),
    this.features = const AppFeatures(),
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

  /// Which features the admin has switched on.
  final AppFeatures features;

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
      features: AppFeatures.fromJson(
        (j['features'] as Map?)?.cast<String, dynamic>(),
      ),
    );
  }
}
