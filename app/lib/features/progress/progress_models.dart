/// Progress data as the server sends it. The server marks quizzes and keeps the history.
library;

int _int(Object? v, [int fallback = 0]) => (v as num?)?.toInt() ?? fallback;

/// One of the 100 badges, and how far the student is.
class EarnableBadge {
  const EarnableBadge({
    required this.key,
    required this.group,
    required this.counts,
    required this.target,
    required this.progress,
    this.earnedAt,
  });
  final String key;
  final String group;

  /// What is counted, like "questions".
  final String counts;
  final int target;
  final int progress;

  /// Null: not earned yet.
  final DateTime? earnedAt;
  bool get earned => earnedAt != null;

  factory EarnableBadge.fromJson(Map<String, dynamic> j) => EarnableBadge(
    key: (j['key'] as String?) ?? '',
    group: (j['group'] as String?) ?? '',
    counts: (j['counts'] as String?) ?? '',
    target: _int(j['target'], 1),
    progress: _int(j['progress']),
    earnedAt: DateTime.tryParse((j['earned_at'] as String?) ?? ''),
  );
}

/// GET /badges.
class BadgeList {
  const BadgeList({
    required this.earned,
    required this.total,
    required this.badges,
  });
  final int earned;
  final int total;
  final List<EarnableBadge> badges;

  /// The groups in the order of the server.
  Map<String, List<EarnableBadge>> get groups {
    final map = <String, List<EarnableBadge>>{};
    for (final b in badges) {
      (map[b.group] ??= []).add(b);
    }
    return map;
  }

  factory BadgeList.fromJson(Map<String, dynamic> j) => BadgeList(
    earned: _int(j['earned']),
    total: _int(j['total']),
    badges: ((j['badges'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(EarnableBadge.fromJson)
        .toList(),
  );
}

/// "12 of 100 badges" and the newest ones, for Profile.
class BadgeSummary {
  const BadgeSummary({
    required this.earned,
    required this.total,
    required this.latest,
  });
  final int earned;
  final int total;

  /// Keys, newest first.
  final List<String> latest;

  factory BadgeSummary.fromJson(Map<String, dynamic> j) => BadgeSummary(
    earned: _int(j['earned']),
    total: _int(j['total']),
    latest: ((j['latest'] as List?) ?? const []).whereType<String>().toList(),
  );
}

class Streak {
  const Streak({
    required this.current,
    required this.best,
    required this.activeThisWeek,
    required this.recentWeeks,
  });

  final int current;
  final int best;
  final bool activeThisWeek;

  /// Last 12 weeks, oldest first, this week last.
  final List<bool> recentWeeks;

  static const empty = Streak(
    current: 0,
    best: 0,
    activeThisWeek: false,
    recentWeeks: [],
  );

  factory Streak.fromJson(Map<String, dynamic> j) => Streak(
    current: _int(j['current']),
    best: _int(j['best']),
    activeThisWeek: (j['active_this_week'] as bool?) ?? false,
    recentWeeks: ((j['recent_weeks'] as List?) ?? const [])
        .map((e) => e == true)
        .toList(),
  );
}

class ExamCountdown {
  const ExamCountdown({this.date, this.daysLeft});
  final DateTime? date;
  final int? daysLeft;

  /// False once the exam day has passed, so nobody reads "the exam starts today"
  /// for weeks after it (the admin may not clear the date at once).
  bool showOn(DateTime now) {
    final d = date;
    if (d == null || daysLeft == null) return false;
    return !DateTime(
      now.year,
      now.month,
      now.day,
    ).isAfter(DateTime(d.year, d.month, d.day));
  }

  /// Days left counted from [now] on the phone, so a copy saved days ago
  /// (the app works offline) still counts down. Never below 0.
  int? daysLeftOn(DateTime now) {
    final d = date;
    if (d == null) return daysLeft;
    final today = DateTime.utc(now.year, now.month, now.day);
    final exam = DateTime.utc(d.year, d.month, d.day);
    final days = exam.difference(today).inDays;
    return days < 0 ? 0 : days;
  }

  factory ExamCountdown.fromJson(Map<String, dynamic>? j) => ExamCountdown(
    date: DateTime.tryParse((j?['date'] as String?) ?? ''),
    daysLeft: (j?['days_left'] as num?)?.toInt(),
  );
}

class ScorePoint {
  const ScorePoint({
    required this.quizTitle,
    required this.percent,
    required this.completedAt,
    this.subjectId,
  });
  final String quizTitle;
  final int percent;
  final DateTime completedAt;
  final int? subjectId;

  factory ScorePoint.fromJson(Map<String, dynamic> j) => ScorePoint(
    quizTitle: (j['quiz_title'] as String?) ?? '',
    percent: _int(j['percent']),
    completedAt:
        DateTime.tryParse((j['completed_at'] as String?) ?? '') ??
        DateTime(2000),
    subjectId: (j['subject_id'] as num?)?.toInt(),
  );
}

class TopicStat {
  const TopicStat({
    required this.topic,
    required this.answered,
    required this.percent,
    required this.weak,
  });
  final String topic;
  final int answered;
  final int percent;
  final bool weak;

  factory TopicStat.fromJson(Map<String, dynamic> j) => TopicStat(
    topic: (j['topic'] as String?) ?? '',
    answered: _int(j['answered']),
    percent: _int(j['percent']),
    weak: (j['weak'] as bool?) ?? false,
  );
}

class SubjectProgress {
  const SubjectProgress({
    required this.id,
    required this.name,
    required this.quizzesDone,
    required this.averagePercent,
    required this.topics,
  });
  final int id;
  final String name;
  final int quizzesDone;
  final int averagePercent;
  final List<TopicStat> topics;
  List<TopicStat> get weakTopics => topics.where((t) => t.weak).toList();

  factory SubjectProgress.fromJson(Map<String, dynamic> j) => SubjectProgress(
    id: _int(j['id']),
    name: (j['name'] as String?) ?? '',
    quizzesDone: _int(j['quizzes_done']),
    averagePercent: _int(j['average_percent']),
    topics: ((j['topics'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(TopicStat.fromJson)
        .toList(),
  );
}

class ProgressSummary {
  const ProgressSummary({
    required this.quizzesDone,
    required this.averagePercent,
    required this.streak,
    required this.history,
    required this.subjects,
    required this.exam,
    this.gradeId,
    this.locked = false,
    this.badges,
  });

  /// The scores are for Premium students. The streak still counts.
  final bool locked;

  /// Null when switched off, or from a server without the 100 badges.
  final BadgeSummary? badges;

  /// The grade that was asked for.
  final int? gradeId;
  final int quizzesDone;
  final int? averagePercent;
  final Streak streak;
  final List<ScorePoint> history;
  final List<SubjectProgress> subjects;
  final ExamCountdown exam;

  factory ProgressSummary.fromJson(
    Map<String, dynamic> j, {
    int? gradeId,
  }) => ProgressSummary(
    gradeId: gradeId,
    locked: j['locked'] == true,
    badges: j['badges'] is Map
        ? BadgeSummary.fromJson((j['badges'] as Map).cast<String, dynamic>())
        : null,
    quizzesDone: _int(j['quizzes_done']),
    averagePercent: (j['average_percent'] as num?)?.toInt(),
    streak: j['streak'] is Map
        ? Streak.fromJson((j['streak'] as Map).cast<String, dynamic>())
        : Streak.empty,
    history: ((j['history'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(ScorePoint.fromJson)
        .toList(),
    subjects: ((j['subjects'] as List?) ?? const [])
        .cast<Map<String, dynamic>>()
        .map(SubjectProgress.fromJson)
        .toList(),
    exam: ExamCountdown.fromJson((j['exam'] as Map?)?.cast<String, dynamic>()),
  );
}

class PlanDay {
  const PlanDay(this.date, this.answered, this.goalMet);
  final DateTime date;
  final int answered;
  final bool goalMet;
}

class FocusTopic {
  const FocusTopic({
    required this.topic,
    required this.subjectName,
    required this.percent,
  });
  final String topic;
  final String subjectName;
  final int percent;
}

/// The exam to practise next.
class NextExam {
  const NextExam({
    required this.examId,
    required this.subjectId,
    required this.title,
    required this.subjectName,
  });
  final int examId;
  final int subjectId;
  final String title;
  final String subjectName;
}

class StudyPlan {
  const StudyPlan({
    required this.exam,
    required this.goal,
    required this.goalIsCustom,
    required this.suggestedGoal,
    required this.goalOptions,
    required this.answeredToday,
    required this.week,
    required this.focus,
    this.nextExam,
  });
  final ExamCountdown exam;
  final int goal;
  final bool goalIsCustom;
  final int suggestedGoal;
  final List<int> goalOptions;
  final int answeredToday;
  final List<PlanDay> week;
  final List<FocusTopic> focus;
  final NextExam? nextExam;

  double get todayFraction =>
      goal <= 0 ? 0 : (answeredToday / goal).clamp(0, 1).toDouble();

  factory StudyPlan.fromJson(Map<String, dynamic> j) {
    final next = (j['next_exam'] as Map?)?.cast<String, dynamic>();
    return StudyPlan(
      exam: ExamCountdown.fromJson(
        (j['exam'] as Map?)?.cast<String, dynamic>(),
      ),
      goal: _int(j['goal'], 20),
      goalIsCustom: (j['goal_is_custom'] as bool?) ?? false,
      suggestedGoal: _int(j['suggested_goal'], 20),
      goalOptions: ((j['goal_options'] as List?) ?? const [10, 20, 30, 40, 50])
          .map((e) => _int(e))
          .toList(),
      answeredToday: _int(j['answered_today']),
      week: ((j['week'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()
          .map(
            (d) => PlanDay(
              DateTime.tryParse((d['date'] as String?) ?? '') ?? DateTime(2000),
              _int(d['answered']),
              (d['goal_met'] as bool?) ?? false,
            ),
          )
          .toList(),
      focus: ((j['focus'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()
          .map(
            (f) => FocusTopic(
              topic: (f['topic'] as String?) ?? '',
              subjectName: (f['subject_name'] as String?) ?? '',
              percent: _int(f['percent']),
            ),
          )
          .toList(),
      nextExam: next == null
          ? null
          : NextExam(
              examId: _int(next['exam_id']),
              subjectId: _int(next['subject_id']),
              title: (next['title'] as String?) ?? '',
              subjectName: (next['subject_name'] as String?) ?? '',
            ),
    );
  }
}
