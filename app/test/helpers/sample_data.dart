/// API-shaped sample data used across tests and goldens. Not real exams.
const catalogJson = {
  'grades': [
    {
      'id': 1,
      'name': 'Form 4',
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
  int year,
  int paper, {
  bool premium = false,
  bool isNew = false,
  int size = 2400000,
}) => {
  'id': id,
  'title': 'Mathematics $year Paper $paper',
  'year': year,
  'paper': paper,
  'is_premium': premium,
  'is_new': isNew,
  'size': size,
  'sha256': null,
};

final subjectJson = {
  'id': 1,
  'name': 'Mathematics',
  'icon': 'math',
  'exams': [
    exam(11, 2024, 1, isNew: true),
    exam(12, 2024, 2, isNew: true),
    exam(13, 2023, 1),
    exam(14, 2023, 2, premium: true),
    exam(15, 2022, 1, premium: true),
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
  'quizzes': [
    {
      'id': 31,
      'title': 'Algebra quick check',
      'is_premium': false,
      'question_count': 5,
      'time_limit_minutes': 5,
    },
  ],
};

const configJson = {
  'maintenance': false,
  'announcement': null,
  'min_app_version': '1.0.0',
  'prices': {'monthly': '1.00', 'yearly': '8.00', 'currency': 'USD'},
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
