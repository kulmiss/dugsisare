import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/core/theme/app_theme.dart';
import 'package:dugsisare/core/widgets/skeleton.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';

final l = AppLocalizationsEn();
final freeQuiz = {...quizJson, 'is_premium': false};

FakeApi server([FakeApi? api]) => (api ?? FakeApi())
  ..on('GET', '/config', (_) => (200, configJson))
  ..on('GET', '/catalog', (_) => (200, catalogJson));

/// Answers for a quiz wait until the test lets them through, like slow internet.
class SlowQuizApi extends FakeApi {
  final gate = Completer<void>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    if (o.path.startsWith('/quizzes/')) await gate.future;
    return super.fetch(o, body, cancel);
  }
}

/// Frames only: no time for any network answer.
Future<void> frames(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('subjects are fetched ahead, once, and a 404 skips only one', (
    t,
  ) async {
    final ids = [
      for (final g in catalogJson['grades']! as List)
        for (final s in (g as Map)['subjects'] as List) (s as Map)['id'] as int,
    ];
    final api = server();
    for (final id in ids) {
      api.on(
        'GET',
        '/subjects/$id',
        (_) => id == ids.first
            ? (404, {'message': 'Gone'})
            : (200, {...subjectJson, 'id': id}),
      );
    }
    await pumpApp(t, prefs: signedInPrefs, api: api);
    await settle(t);
    await settle(t);
    final asked = [
      for (final r in api.requests)
        if (r.path.startsWith('/subjects/')) r.path,
    ];
    expect(asked, isNotEmpty);
    expect(asked.toSet(), hasLength(asked.length));
    expect(asked, contains('/subjects/${ids[1]}'));
  });

  testWidgets('a subject still loading already shows its name and a way back', (
    t,
  ) async {
    final (_, c) = await pumpApp(t, prefs: signedInPrefs, api: server());
    unawaited(c.read(routerProvider).push('/subject/1'));
    await frames(t);
    expect(find.byType(SkeletonRows), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Mathematics'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    await settle(t);
  });

  testWidgets('a quiz opened before shows at once, without the server', (
    t,
  ) async {
    final (_, c) = await pumpApp(
      t,
      prefs: {...signedInPrefs, 'cache:/quizzes/1': jsonEncode(freeQuiz)},
      api: server(),
    );
    unawaited(c.read(routerProvider).push('/quiz/1'));
    await frames(t);
    expect(find.text(l.startQuiz), findsOneWidget);
    await settle(t);
    expect(find.text(l.startQuiz), findsOneWidget); // offline: it stays
  });

  testWidgets('a saved quiz the server refuses now is not shown', (t) async {
    final api = server()
      ..on('GET', '/quizzes/1', (_) => (402, {'code': 'premium_required'}));
    await pumpApp(
      t,
      prefs: {...signedInPrefs, 'cache:/quizzes/1': jsonEncode(freeQuiz)},
      api: api,
      location: '/quiz/1',
    );
    expect(find.text(l.startQuiz), findsNothing);
    expect(find.text(l.quizPremiumRequired), findsOneWidget);
  });

  testWidgets('a refusal does not interrupt a quiz that has started', (
    t,
  ) async {
    final api = SlowQuizApi();
    server(api).on('GET', '/quizzes/1', (_) => (404, {'message': 'Gone'}));
    final (_, c) = await pumpApp(
      t,
      prefs: {...signedInPrefs, 'cache:/quizzes/1': jsonEncode(freeQuiz)},
      api: api,
    );
    unawaited(c.read(routerProvider).push('/quiz/1'));
    await frames(t);
    await t.tap(find.text(l.startQuiz));
    await frames(t);
    api.gate.complete();
    await settle(t);
    expect(api.requests.where((r) => r.path == '/quizzes/1'), hasLength(1));
    expect(find.text(l.couldNotLoad), findsNothing);
    expect(find.text(l.nextQuestion), findsOneWidget);
    // Unmounts the running quiz timer.
    await t.pumpWidget(const SizedBox());
  });

  test('page changes are quick and keep Android back swipes', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final b = theme.pageTransitionsTheme.builders[TargetPlatform.android]!;
      expect(b, isA<PredictiveBackPageTransitionsBuilder>());
      expect(b.transitionDuration.inMilliseconds, lessThanOrEqualTo(300));
      expect(
        b.reverseTransitionDuration.inMilliseconds,
        lessThanOrEqualTo(300),
      );
    }
  });
}
