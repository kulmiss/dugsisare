import 'package:material_ui/material_ui.dart';

/// Monochrome line icon for a subject, from the admin's icon key.
IconData subjectIcon(String key) => switch (key) {
  'math' => Icons.functions,
  'physics' => Icons.bolt_outlined,
  'chemistry' => Icons.science_outlined,
  'biology' => Icons.eco_outlined,
  'language' => Icons.translate,
  'islamic' => Icons.auto_stories_outlined,
  'history' => Icons.history_edu_outlined,
  'geography' => Icons.public,
  'business' => Icons.trending_up,
  'tech' => Icons.memory_outlined,
  _ => Icons.book_outlined,
};
