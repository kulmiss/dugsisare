import 'dart:async';

import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

/// Letters only, no real sentence: this checks the reading direction, not the language.
const _prompt = 'ابت ثجح خدذ؟';
const _right = 'رزس رزس رزس';
const _wrong = 'شصض شصض شصض';
const _why = 'طظع غفق.';

void main() {
  final l = AppLocalizationsEn();

  testWidgets('Arabic questions read from right to left, English ones do not', (
    t,
  ) async {
    final api = FakeApi()
      ..on('GET', '/config', (_) => (200, configJson))
      ..on('GET', '/catalog', (_) => (200, catalogJson))
      ..on(
        'GET',
        '/quizzes/1',
        (_) => (
          200,
          {
            'id': 1,
            'subject_id': 1,
            'title': 'Reading',
            'is_premium': false,
            'time_limit_minutes': null,
            'questions': [
              {
                'id': 1,
                'prompt': _prompt,
                'options': [_right, _wrong, '12'],
                'correct_index': 0,
                'explanation': _why,
              },
            ],
          },
        ),
      );
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: api);
    unawaited(c.read(routerProvider).push('/quiz/1'));
    await settle(t);
    await t.tap(find.text(l.startQuiz));
    await settle(t);

    TextDirection? dir(String text) =>
        t.widget<Text>(find.text(text)).textDirection;
    expect(dir(_prompt), TextDirection.rtl);
    expect(dir(_right), TextDirection.rtl);
    // Arabic letters join, so nothing may push them apart.
    expect(t.widget<Text>(find.text(_prompt)).style!.letterSpacing, 0);
    expect(dir('12'), isNot(TextDirection.rtl));

    await t.tap(find.text(_wrong));
    await settle(t);
    expect(dir(_why), TextDirection.rtl);
    await t.tap(find.text(l.finish));
    await settle(t);

    await t.tap(find.text(l.seeAnswers));
    await settle(t);
    // The review: the question against the right edge, and each answer kept in
    // its own place inside the English sentence.
    await t.scrollUntilVisible(
      find.text('1. $_prompt'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(dir('1. $_prompt'), TextDirection.rtl);
    expect(
      t.getTopRight(find.text('1. $_prompt')).dx,
      closeTo(t.getTopLeft(find.byKey(const Key('save-1'))).dx - 8, 1),
    );
    // The sentence itself is English. From right to left, "You chose" would stand
    // next to the right answer and not next to the one that was chosen.
    expect(
      dir(l.youChose('\u2068$_wrong\u2069', '\u2068$_right\u2069')),
      TextDirection.ltr,
    );
  });
}
