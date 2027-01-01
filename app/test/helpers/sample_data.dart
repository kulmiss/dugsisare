/// API-shaped sample data used across tests and goldens. Not real exams.
const catalogJson = {
  'grades': [
    {
      'id': 1,
      'name': 'Grade 12',
      'subjects': [
        {
          'id': 1,
          'name': 'Mathematics',
          'icon': 'math',
          'exam_count': 3,
          'book_count': 1,
          'quiz_count': 1,
        },
        {
          'id': 2,
          'name': 'Physics',
          'icon': 'physics',
          'exam_count': 2,
          'book_count': 0,
          'quiz_count': 0,
        },
        {
          'id': 3,
          'name': 'Chemistry',
          'icon': 'chemistry',
          'exam_count': 2,
          'book_count': 1,
          'quiz_count': 0,
        },
        {
          'id': 4,
          'name': 'Biology',
          'icon': 'biology',
          'exam_count': 1,
          'book_count': 1,
          'quiz_count': 0,
        },
        {
          'id': 5,
          'name': 'English',
          'icon': 'language',
          'exam_count': 2,
          'book_count': 0,
          'quiz_count': 0,
        },
        {
          'id': 6,
          'name': 'Islamic Studies',
          'icon': 'islamic',
          'exam_count': 1,
          'book_count': 0,
          'quiz_count': 0,
        },
      ],
    },
  ],
};

Map<String, Object?> exam(
  int id,
  int year, {
  bool premium = false,
  bool isNew = false,
  int size = 2400000,
  Map<String, Object?>? quiz,
}) => {
  'id': id,
  'title': 'Mathematics $year',
  'year': year,
  'is_premium': premium,
  'is_new': isNew,
  'size': size,
  'sha256': null,
  'quiz': quiz,
};

/// The quiz of an exam, as GET /subjects/1 lists it.
Map<String, Object?> examQuiz(
  int id, {
  bool premium = false,
  int questions = 5,
}) => {
  'id': id,
  'is_premium': premium,
  'question_count': questions,
  'time_limit_minutes': 120,
  'size': 1500000,
};

final subjectJson = {
  'id': 1,
  'name': 'Mathematics',
  'icon': 'math',
  'exams': [
    exam(11, 2024, isNew: true, quiz: examQuiz(31)),
    exam(12, 2023, isNew: true),
    exam(13, 2022),
    exam(14, 2021, premium: true, quiz: examQuiz(34, premium: true)),
    exam(15, 2020, premium: true),
  ],
  'textbooks': [
    {
      'id': 21,
      'title': 'Mathematics Student Book 4',
      'is_premium': false,
      'is_new': false,
      'size': 18600000,
      'sha256': null,
    },
  ],
  'quizzes': <Object?>[],
  'quiz_only_exams': <Object?>[],
  'topics': [
    {'name': 'Algebra', 'question_count': 6},
    {'name': 'Quadratic equations', 'question_count': 4},
  ],
};

const configJson = {
  'maintenance': false,
  'announcement': null,
  'min_app_version': '1.0.0',
  'prices': {
    'monthly': '1.00',
    'season': '2.50',
    'yearly': '8.00',
    'currency': 'USD',
  },
  'access': {
    'exams': 'choose',
    'quizzes': 'choose',
    'solutions': 'choose',
    'textbooks': 'choose',
    'topics': 'premium',
    'mistakes': 'premium',
    'offline_quizzes': 'premium',
    'progress': 'free',
    'study_plan': 'premium',
  },
  'free_questions': 10,
  'support': {'whatsapp': null, 'email': null},
};

/// A payment as GET /payments returns it.
Map<String, Object?> payment({
  int id = 7,
  String status = 'approved',
  String plan = 'yearly',
  String? message,
}) => {
  'id': id,
  'reference_id': 'DS-ABC123',
  'plan': plan,
  'amount': plan == 'yearly' ? '8.00' : '1.00',
  'currency': 'USD',
  'phone': '2526•••5678',
  'status': status,
  'transaction_id': status == 'approved' ? 'T-991' : null,
  'message': message,
  'period_start': status == 'approved' ? '2026-12-14T09:00:00Z' : null,
  'period_end': status == 'approved' ? '2027-12-14T09:00:00Z' : null,
  'paid_at': status == 'approved' ? '2026-12-14T09:00:00Z' : null,
  'created_at': '2026-12-14T09:00:00Z',
};

/// Config with the national exam date set by the admin.
const configWithExamJson = {
  ...configJson,
  'exam': {'date': '2027-05-20', 'days_left': 157},
};

/// GET /progress for a student with a 3-week streak and a weak topic.
const progressJson = {
  'quizzes_done': 6,
  'average_percent': 64,
  'streak': {
    'current': 3,
    'best': 5,
    'active_this_week': true,
    'recent_weeks': [
      false,
      true,
      true,
      true,
      true,
      true,
      false,
      false,
      false,
      true,
      true,
      true,
    ],
    'badges': [
      {'weeks': 4, 'earned': true},
      {'weeks': 8, 'earned': false},
      {'weeks': 12, 'earned': false},
    ],
  },
  'history': [
    {
      'id': 1,
      'quiz_id': 1,
      'subject_id': 1,
      'quiz_title': 'Algebra basics',
      'correct': 4,
      'total': 10,
      'percent': 40,
      'completed_at': '2026-12-01T10:00:00Z',
    },
    {
      'id': 2,
      'quiz_id': 1,
      'subject_id': 1,
      'quiz_title': 'Algebra basics',
      'correct': 5,
      'total': 10,
      'percent': 50,
      'completed_at': '2026-12-03T10:00:00Z',
    },
    {
      'id': 3,
      'quiz_id': 2,
      'subject_id': 4,
      'quiz_title': 'Cells',
      'correct': 7,
      'total': 10,
      'percent': 70,
      'completed_at': '2026-12-06T10:00:00Z',
    },
    {
      'id': 4,
      'quiz_id': 1,
      'subject_id': 1,
      'quiz_title': 'Algebra basics',
      'correct': 6,
      'total': 10,
      'percent': 60,
      'completed_at': '2026-12-09T10:00:00Z',
    },
    {
      'id': 5,
      'quiz_id': 2,
      'subject_id': 4,
      'quiz_title': 'Cells',
      'correct': 9,
      'total': 10,
      'percent': 90,
      'completed_at': '2026-12-12T10:00:00Z',
    },
    {
      'id': 6,
      'quiz_id': 1,
      'subject_id': 1,
      'quiz_title': 'Algebra basics',
      'correct': 7,
      'total': 10,
      'percent': 70,
      'completed_at': '2026-12-14T06:00:00Z',
    },
  ],
  'subjects': [
    {
      'id': 1,
      'name': 'Mathematics',
      'quizzes_done': 4,
      'average_percent': 55,
      'weak_count': 1,
      'topics': [
        {
          'topic': 'Quadratic equations',
          'answered': 12,
          'percent': 33,
          'weak': true,
        },
        {'topic': 'Algebra', 'answered': 28, 'percent': 64, 'weak': false},
      ],
    },
    {
      'id': 4,
      'name': 'Biology',
      'quizzes_done': 2,
      'average_percent': 80,
      'weak_count': 0,
      'topics': [
        {'topic': 'Cells', 'answered': 20, 'percent': 80, 'weak': false},
      ],
    },
  ],
  'exam': {'date': '2027-05-20', 'days_left': 157},
};

/// GET /study-plan for a Premium student.
Map<String, Object?> planJson({int goal = 30, bool custom = false}) => {
  'exam': {'date': '2027-05-20', 'days_left': 157},
  'goal': goal,
  'goal_is_custom': custom,
  'suggested_goal': 10,
  'goal_options': [10, 20, 30, 40, 50],
  'answered_today': 10,
  'week': [
    {'date': '2026-12-12', 'answered': 30, 'goal_met': true},
    {'date': '2026-12-13', 'answered': 12, 'goal_met': false},
    {'date': '2026-12-14', 'answered': 10, 'goal_met': false},
    {'date': '2026-12-15', 'answered': 0, 'goal_met': false},
    {'date': '2026-12-16', 'answered': 0, 'goal_met': false},
    {'date': '2026-12-17', 'answered': 0, 'goal_met': false},
    {'date': '2026-12-18', 'answered': 0, 'goal_met': false},
  ],
  'focus': [
    {
      'topic': 'Quadratic equations',
      'subject_name': 'Mathematics',
      'subject_id': 1,
      'percent': 33,
      'answered': 12,
      'weak': true,
    },
  ],
  'next_quiz': null,
  'next_exam': {
    'exam_id': 11,
    'quiz_id': 31,
    'title': 'Mathematics 2024',
    'subject_id': 1,
    'subject_name': 'Mathematics',
  },
};

const notificationsJson = {
  'new_content': true,
  'new_quizzes': true,
  'daily_reminder': true,
  'streak': true,
  'reminder_time': '19:00',
};

/// GET /quizzes/1: two questions, the second option is right.
const quizJson = {
  'id': 1,
  'subject_id': 1,
  'title': 'Algebra basics',
  'is_premium': false,
  'time_limit_minutes': null,
  'questions': [
    {
      'id': 101,
      'prompt': '2 + 2?',
      'options': ['3', '4'],
      'correct_index': 1,
      'explanation': null,
    },
    {
      'id': 102,
      'prompt': '3 x 3?',
      'options': ['6', '9'],
      'correct_index': 1,
      'explanation': null,
    },
  ],
};

/// The same list with only these grades, like when the others are empty.
Map<String, Object?> onlyGrades(Set<int> orders) => {
  'grades': [
    for (final g in fiveGradesJson['grades']!)
      if (orders.contains(g['order'])) g,
  ],
};

/// GET /catalog with grades 8 to 12, highest first like the server sends them.
/// Ids are not in grade order: Grade 12 was there first.
final fiveGradesJson = {
  'grades': [
    {
      'id': 1,
      'name': 'Grade 12',
      'order': 12,
      'exam_date': '2027-05-20',
      'subjects': catalogJson['grades']![0]['subjects'],
    },
    for (final (id, n) in [(5, 11), (4, 10), (3, 9)])
      {
        'id': id,
        'name': 'Grade $n',
        'order': n,
        'exam_date': null,
        'subjects': [
          {
            'id': n * 10,
            'name': 'English $n',
            'icon': 'language',
            'exam_count': 0,
            'book_count': 1,
            'quiz_count': 0,
          },
        ],
      },
    {
      'id': 2,
      'name': 'Grade 8',
      'order': 8,
      'exam_date': '2027-05-06',
      'subjects': [
        {
          'id': 80,
          'name': 'Science',
          'icon': 'biology',
          'exam_count': 2,
          'book_count': 1,
          'quiz_count': 1,
        },
        {
          'id': 81,
          'name': 'Social Studies',
          'icon': 'geography',
          'exam_count': 2,
          'book_count': 1,
          'quiz_count': 0,
        },
      ],
    },
  ],
};

const notificationHistoryJson = {
  'notifications': [
    {
      'id': 3,
      'title': 'Exam week',
      'body': 'Exams start on Saturday. Good luck!',
      'data': {'type': 'announcements'},
      'sent_at': '2026-12-14T05:00:00Z',
    },
    {
      'id': 2,
      'title': 'New exam paper',
      'body': 'Mathematics 2024',
      'data': {'type': 'new_content_grade_1', 'subject_id': 1},
      'sent_at': '2026-12-13T09:30:00Z',
    },
    {
      'id': 1,
      'title': 'Time to study',
      'body': 'A short quiz today keeps your streak going.',
      'data': {'type': 'daily_reminder'},
      'sent_at': '2026-12-12T16:00:00Z',
    },
  ],
};
