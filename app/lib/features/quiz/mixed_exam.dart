import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/content/models.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';
import 'quiz_models.dart';

/// Fewer years than this is not a mix, only the same exam in another order.
const mixedMinYears = 2;

/// Questions of the short mixed exam. Also the least that counts for score badges.
const mixedShortCount = 20;

/// The years a mixed exam of this subject can take questions from, oldest first.
List<int> mixedYears(SubjectDetail s, {required bool premium}) => {
  for (final e in s.examsFor(const AppFeatures()))
    if (e.quiz case final q?
        when q.questionCount > 0 && (premium || !q.isPremium))
      ?e.year,
}.toList()..sort();

/// Whether the subject has a mixed exam at all, also for a student who must buy Premium first.
bool hasMixedExam(SubjectDetail s, AppFeatures f, AppAccess a) =>
    f.mixedExam &&
    a.knowsMixedExam &&
    mixedYears(s, premium: true).length >= mixedMinYears;

/// True when only Premium opens it: the section is Premium, or the free exams are too few to mix.
bool mixedExamLocked(SubjectDetail s, AppAccess a, {required bool premium}) =>
    !premium &&
    (a.mixedExamPremium ||
        mixedYears(s, premium: false).length < mixedMinYears);

/// How long a mixed exam is.
class MixedLength {
  const MixedLength(this.count, this.minutes);
  final int count;

  /// Null when the real exam has no time limit.
  final int? minutes;

  /// As long as the newest real exam.
  factory MixedLength.full(SubjectDetail s) {
    final q = s.quizzes.firstWhere((q) => q.questionCount > 0);
    return MixedLength(q.questionCount, q.timeLimitMinutes);
  }

  /// The same time for each question, in steps of 5 minutes.
  MixedLength withCount(int n) => n == count
      ? this
      : MixedLength(n, switch (minutes) {
          final m? => max(5, (m * n / count / 5).round() * 5),
          _ => null,
        });
}

// ------------------------------------------------------ which questions

final _spaces = RegExp(r'\s+');
final _arabicVowels = RegExp('[\u064B-\u0652\u0670\u0640]');
String _plain(String s) => s
    .replaceAll(_arabicVowels, '')
    .replaceAll(_spaces, ' ')
    .trim()
    .toLowerCase();

/// The same question often comes back in another year. "Which sentence is correct?" with
/// another answer, or with another picture, is another question.
String _same(QuizQuestion q) => [
  _plain(q.prompt).replaceAll(RegExp(r'[\s.:؟?…]+$'), ''),
  _plain(q.options[q.correctIndex]),
  q.image?.sha256 ?? '',
].join('\n');

final _otherQuestion = RegExp(
  r'\bquestions?\s+(no\.?\s*)?\(?\d'
  r'|\b(previous|preceding|last) (question|passage|text|poem|answer)'
  r"|\bsu.?aa(l|sha)\s+((hore|kore)\b|\(?\d)"
  r'|السؤال\s+(السابق|رقم|\(?[\d٠-٩])'
  r'|(القطعة|النص|الفقرة|القصيدة)\s+السابقة?',
  caseSensitive: false,
);
final _above = RegExp(
  r'\b(above|kore ku (xusan|yaal))\b|أعلاه',
  caseSensitive: false,
);
// "The author of a poem is called" needs no poem, so "poem" alone is not enough.
final _text = RegExp(
  r'\b(passage|qoraalka)\b|\b(according to|read) (the|this) poem\b|القطعة'
  r'|(حسب|اقرأ)\s+(هذه\s+)?القصيدة',
  caseSensitive: false,
);
final _quoted = RegExp('[“«"\n]');

/// False for a question that only makes sense next to another one: "the answer of question
/// 12", or a passage that is not in the question itself. It stays in its own exam.
bool standsAlone(QuizQuestion q) {
  final p = q.prompt;
  if (_otherQuestion.hasMatch(p)) return false;
  if (q.image != null || _quoted.hasMatch(p)) return true;
  return !_above.hasMatch(p) && !_text.hasMatch(p);
}

/// The questions a mixed exam can take, each only once, newest year first.
List<QuizQuestion> mixedPool(Iterable<QuizQuestion> all) {
  final seen = <String>{};
  return [
    for (final q in all)
      if (q.year != null && standsAlone(q) && seen.add(_same(q))) q,
  ];
}

/// Picks [count] questions. Every topic gets its share, as in the real exams; the years take
/// turns; and questions from earlier mixed exams come back only when the new ones are used up.
/// [used] says in which try a question came last.
List<QuizQuestion> pickMixed(
  List<QuizQuestion> pool,
  int count, {
  Map<int, int> used = const {},
  Random? random,
}) {
  final rnd = random ?? Random();
  final byTopic = <String, List<QuizQuestion>>{};
  // Shuffled first: what is equal below then falls in a random order.
  for (final q in [...pool]..shuffle(rnd)) {
    (byTopic[_plain(q.topic ?? '')] ??= []).add(q);
  }
  final n = min(count, pool.length);
  final share = {
    for (final e in byTopic.entries) e.key: n * e.value.length / pool.length,
  };
  final perYear = <int, int>{};
  final picked = <QuizQuestion>[];
  int compare(QuizQuestion a, QuizQuestion b) {
    final byUse = (used[a.id] ?? 0).compareTo(used[b.id] ?? 0);
    return byUse != 0
        ? byUse
        : (perYear[a.year] ?? 0).compareTo(perYear[b.year] ?? 0);
  }

  while (picked.length < n) {
    final topic = share.keys
        .where((t) => byTopic[t]!.isNotEmpty)
        .reduce((a, b) => share[b]! > share[a]! ? b : a);
    final list = byTopic[topic]!;
    final q = list.reduce((a, b) => compare(b, a) < 0 ? b : a);
    list.remove(q);
    share[topic] = share[topic]! - 1;
    perYear[q.year!] = (perYear[q.year!] ?? 0) + 1;
    picked.add(q);
  }
  return _inPaperOrder(picked);
}

/// As on a real paper: what came early there comes early here. Questions about the same
/// passage of one exam follow each other.
List<QuizQuestion> _inPaperOrder(List<QuizQuestion> picked) {
  final place = {for (final (i, q) in picked.indexed) q.id: q.number ?? i};
  final sorted = [...picked]
    ..sort((a, b) => place[a.id]!.compareTo(place[b.id]!));
  final groups = <String, List<QuizQuestion>>{};
  for (final q in sorted) {
    final lead = q.prompt.split('\n').first;
    final key = lead.length >= 60 ? '${q.year} ${_plain(lead)}' : '${q.id}';
    (groups[key] ??= []).add(q);
  }
  return [for (final g in groups.values) ...g];
}

// --------------------------------------------------- what came before

/// Which questions this student had in mixed exams on this phone, and in which try.
class MixedHistory {
  MixedHistory(this._ref);
  final Ref _ref;

  String _key(int subjectId) {
    final auth = _ref.read(authControllerProvider);
    return 'mixed_used:${auth is SignedIn ? auth.user.id : 0}:$subjectId';
  }

  Map<int, int> used(int subjectId) {
    final raw = _ref.read(sharedPreferencesProvider).getString(_key(subjectId));
    try {
      return {
        for (final e
            in (jsonDecode(raw ?? '{}') as Map<String, dynamic>).entries)
          int.parse(e.key): e.value as int,
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> add(int subjectId, Iterable<QuizQuestion> questions) {
    final before = used(subjectId);
    final now = before.values.fold(0, max) + 1;
    return _ref
        .read(sharedPreferencesProvider)
        .setString(
          _key(subjectId),
          jsonEncode({
            for (final e in before.entries) '${e.key}': e.value,
            for (final q in questions) '${q.id}': now,
          }),
        );
  }
}

final mixedHistoryProvider = Provider<MixedHistory>(MixedHistory.new);

/// Tests give one that always picks the same.
final mixedRandomProvider = Provider<Random>((_) => Random());

/// Where the best score of a mixed exam is kept, beside the scores of quizzes. Below 0, so it
/// is never a real quiz; each length has its own, because 15 of 20 is not 15 of 55.
int mixedScoreId(int subjectId, int count) => -(subjectId * 1000 + count);
