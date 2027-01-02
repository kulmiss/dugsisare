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
    int? allExamCount,
  }) : allExamCount = allExamCount ?? examCount;

  final int id;
  final String name;
  final String icon;
  final int examCount;
  final int bookCount;
  final int quizCount;

  /// Every exam with something to open: its paper, its quiz or both.
  final int allExamCount;

  factory SubjectSummary.fromJson(Map<String, dynamic> j) => SubjectSummary(
    id: j['id'] as int,
    name: j['name'] as String,
    icon: (j['icon'] as String?) ?? 'book',
    examCount: (j['exam_count'] as int?) ?? 0,
    bookCount: (j['book_count'] as int?) ?? 0,
    quizCount: (j['quiz_count'] as int?) ?? 0,
    allExamCount: j['all_exam_count'] as int?,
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
            allExamCount: !f.quizzes
                ? (f.exams ? s.examCount : 0)
                : (f.exams ? s.allExamCount : s.quizCount),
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
    this.solution,
    this.quiz,
    this.hasPaper = true,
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

  /// The same exam with the answers worked out. Null until the admin adds one.
  /// It has the id of its exam, and its own free or Premium.
  final ContentItem? solution;

  /// The questions of this exam, as a quiz. Null until the admin adds them.
  final QuizSummary? quiz;

  /// False for an exam that has only its questions, no PDF to read.
  final bool hasPaper;

  /// True for an exam and its solutions.
  bool get isExam => kind != ContentKind.textbook;

  String get key => '${kind.name}:$id';

  factory ContentItem.fromJson(
    Map<String, dynamic> j,
    ContentKind kind,
    int subjectId,
    String subjectName, {
    bool hasPaper = true,
  }) => ContentItem(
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
    solution: switch (j['solution']) {
      final Map<String, dynamic> s => ContentItem.fromJson(
        {...s, 'id': j['id'], 'year': j['year']},
        ContentKind.solution,
        subjectId,
        subjectName,
      ),
      _ => null,
    },
    quiz: switch (j['quiz']) {
      final Map<String, dynamic> q => QuizSummary.fromJson({
        ...q,
        'title': j['title'],
      }),
      _ => null,
    },
    hasPaper: hasPaper,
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
    this.size = 0,
  });
  final int id;
  final String title;
  final bool isPremium;
  final int questionCount;
  final int? timeLimitMinutes;

  /// About how many bytes a download for offline is, with the pictures.
  final int size;

  factory QuizSummary.fromJson(Map<String, dynamic> j) => QuizSummary(
    id: j['id'] as int,
    title: j['title'] as String,
    isPremium: (j['is_premium'] as bool?) ?? false,
    questionCount: (j['question_count'] as int?) ?? 0,
    timeLimitMinutes: j['time_limit_minutes'] as int?,
    size: (j['size'] as int?) ?? 0,
  );
}

/// A topic of a subject, with its questions from the exams of every year.
class TopicSummary {
  const TopicSummary({required this.name, required this.questionCount});
  final String name;
  final int questionCount;

  factory TopicSummary.fromJson(Map<String, dynamic> j) => TopicSummary(
    name: j['name'] as String,
    questionCount: (j['question_count'] as int?) ?? 0,
  );
}

class SubjectDetail {
  const SubjectDetail({
    required this.id,
    required this.name,
    required this.icon,
    required this.exams,
    required this.textbooks,
    this.quizOnlyExams = const [],
    this.topics = const [],
  });
  final int id;
  final String name;
  final String icon;

  /// Exams with a paper to read. Some also have a quiz.
  final List<ContentItem> exams;

  /// Exams with questions but no paper the student can open.
  final List<ContentItem> quizOnlyExams;
  final List<ContentItem> textbooks;
  final List<TopicSummary> topics;

  /// Every exam with something to open, newest first, without what the admin switched off.
  List<ContentItem> examsFor(AppFeatures f) => [
    for (final e in [...exams, ...quizOnlyExams])
      if (f.exams && e.hasPaper || f.quizzes && e.quiz != null) e,
  ]..sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0));

  ContentItem? exam(int id) =>
      [...exams, ...quizOnlyExams].where((e) => e.id == id).firstOrNull;

  /// The quiz of every exam, newest first.
  List<QuizSummary> get quizzes => [
    for (final e in examsFor(const AppFeatures())) ?e.quiz,
  ];

  /// The quizzes a student can open now. Premium ones need Premium.
  List<QuizSummary> openQuizzes({required bool premium}) =>
      quizzes.where((q) => premium || !q.isPremium).toList();

  int get questionCount => quizzes.fold(0, (n, q) => n + q.questionCount);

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
      quizOnlyExams: list('quiz_only_exams')
          .map(
            (e) => ContentItem.fromJson(
              e,
              ContentKind.exam,
              id,
              name,
              hasPaper: false,
            ),
          )
          .toList(),
      topics: list('topics').map(TopicSummary.fromJson).toList(),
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
  bool get solutions => on('solutions');
  bool get textbooks => on('textbooks');
  bool get quizzes => on('quizzes');
  bool get topics => quizzes && on('topics');
  bool get mistakes => quizzes && on('mistakes');
  bool get savedQuestions => quizzes && on('saved_questions');
  bool get mixedExam => quizzes && on('mixed_exam');
  bool get offlineQuizzes => quizzes && on('offline_quizzes');
  bool get seasonPlan => on('season_plan');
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

/// Who can open a whole section: everyone, or Premium students only. Exams, quizzes,
/// solutions and textbooks say it one by one, in the lists themselves.
class AppAccess {
  const AppAccess([this._values = const {}]);
  final Map<String, String> _values;

  factory AppAccess.fromJson(Map<String, dynamic>? j) =>
      AppAccess({for (final e in (j ?? const {}).entries) e.key: '${e.value}'});

  /// The server's own starting values, for an answer that does not say.
  bool _premium(String key, {required bool fallback}) => switch (_values[key]) {
    'premium' => true,
    'free' => false,
    _ => fallback,
  };
  bool get topicsPremium => _premium('topics', fallback: true);
  bool get mistakesPremium => _premium('mistakes', fallback: true);
  bool get savedPremium => _premium('saved_questions', fallback: false);
  bool get mixedExamPremium => _premium('mixed_exam', fallback: true);

  /// False on a server from before the mixed exam: it would refuse the score.
  bool get knowsMixedExam => _values.containsKey('mixed_exam');
  bool get offlinePremium => _premium('offline_quizzes', fallback: true);
  bool get progressPremium => _premium('progress', fallback: false);
  bool get studyPlanPremium => _premium('study_plan', fallback: true);
}

/// What an invited friend and the student who invites get. The admin sets the numbers.
class InviteTerms {
  const InviteTerms({
    required this.days,
    required this.friendDays,
    this.questions = 0,
    this.maxDays,
  });

  /// Free Premium days for the student who invites, for each friend.
  final int days;
  final int friendDays;

  /// How many questions the friend answers first. 0: signing in is enough.
  final int questions;

  /// The most days one student can earn. Null: no limit.
  final int? maxDays;

  static InviteTerms? fromJson(Object? j) => j is Map && j['days'] is num
      ? InviteTerms(
          days: (j['days'] as num).toInt(),
          friendDays: (j['friend_days'] as num?)?.toInt() ?? 0,
          questions: (j['questions'] as num?)?.toInt() ?? 0,
          maxDays: (j['max_days'] as num?)?.toInt(),
        )
      : null;

  @override
  bool operator ==(Object other) =>
      other is InviteTerms &&
      other.days == days &&
      other.friendDays == friendDays &&
      other.questions == questions &&
      other.maxDays == maxDays;

  @override
  int get hashCode => Object.hash(days, friendDays, questions, maxDays);
}

class AppConfig {
  const AppConfig({
    this.invite,
    this.exam = const ExamCountdown(),
    this.features = const AppFeatures(),
    this.access = const AppAccess(),
    this.freeQuestions = 0,
    this.priceSeason,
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

  /// Which sections are for Premium students only.
  final AppAccess access;

  /// How many questions of a Premium exam quiz are free to try. 0: none.
  final int freeQuestions;

  /// Invite friends. Null while the admin has it switched off.
  final InviteTerms? invite;

  /// 3 months. Null when the plan is not for sale.
  final String? priceSeason;

  /// The price of 1, 3 or 12 months. Null when that plan is not for sale.
  String? priceFor(int months) => switch (months) {
    12 => priceYearly,
    3 => priceSeason,
    _ => priceMonthly,
  };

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
      access: AppAccess.fromJson(
        (j['access'] as Map?)?.cast<String, dynamic>(),
      ),
      invite: InviteTerms.fromJson(j['invite']),
      freeQuestions: (j['free_questions'] as num?)?.toInt() ?? 0,
      priceSeason: ((j['features'] as Map?)?['season_plan'] as bool? ?? true)
          ? p['season'] as String?
          : null,
      features: AppFeatures.fromJson(
        (j['features'] as Map?)?.cast<String, dynamic>(),
      ),
    );
  }
}
