import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('one file, one week and one quiz are not plural', () {
    final l = AppLocalizationsEn();
    expect(l.downloadsSummary(1, '4 KB'), '1 file · 4 KB');
    expect(l.downloadsSummary(2, '4 KB'), '2 files · 4 KB');
    expect(l.streakBest(1), 'Best: 1 week');
    expect(l.streakBest(5), 'Best: 5 weeks');
    expect(l.lastScores(1), 'Last quiz');
    expect(l.lastScores(6), 'Last 6 quizzes');
  });
}
