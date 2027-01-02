import 'package:material_ui/material_ui.dart';

const _latin = IconData(0xe001, fontFamily: 'SubjectIcons');
const _ain = IconData(0xe002, fontFamily: 'SubjectIcons');

/// Monochrome line icon for a subject, from the admin's icon key.
///
/// The admin has one key for every language, so English and Arabic get their own
/// letters from the [name]. Any other key the admin picked stays as picked.
IconData subjectIcon(String key, String name) => switch (key) {
  'language' when _has(name, 'english', 'ingiriis') => _latin,
  'language' when _has(name, 'arabic', 'carabi') => _ain,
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

bool _has(String name, String english, String somali) {
  final n = name.toLowerCase();
  return n.contains(english) || n.contains(somali);
}
