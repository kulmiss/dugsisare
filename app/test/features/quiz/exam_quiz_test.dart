import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dugsisare/core/router/router.dart';
import 'package:dugsisare/features/premium/premium_access.dart';
import 'package:dugsisare/features/premium/premium_screen.dart';
import 'package:dugsisare/features/progress/progress_repository.dart';
import 'package:dugsisare/features/quiz/mistakes.dart';
import 'package:dugsisare/features/quiz/offline_subjects.dart';
import 'package:dugsisare/features/quiz/question_picture.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

/// A 1 x 1 picture.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// Made-up questions. "right n" is always the answer.
Map<String, Object?> question(
  int id, {
  String topic = 'Algebra',
  bool image = false,
}) => {
  'id': id,
  'number': id % 100,
  'topic': topic,
  'prompt':
      r'Made-up $x^2$ '
      'number $id',
  'options': ['wrong $id', 'right $id'],
  'correct_index': 1,
  'explanation': 'First. Second.',
  'steps': ['First step', r'Second step $a+b$'],
  'image': image
      ? {
          'path': '/quizzes/31/questions/$id/image',
          'sha256': sha256.convert(_png).toString(),
          'size': _png.length,
          'width': 10,
          'height': 10,
        }
      : null,
};

Map<String, Object?> quiz(
  int id,
  int year,
  List<Map<String, Object?>> questions, {
  bool premium = false,
  int? total,
}) => {
  'id': id,
  'exam_id': id == 31 ? 11 : 14,
  'subject_id': 1,
  'title': 'Mathematics $year',
  'year': year,
  'is_premium': premium,
  'time_limit_minutes': 120,
  'questions': questions,
  'total': ?total,
};

final quiz31 = quiz(31, 2024, [
  question(101, image: true),
  question(102, topic: 'Quadratic equations'),
  question(103),
]);
final quiz34 = quiz(34, 2021, [question(401), question(402)], premium: true);

FakeApi server({Map<String, Object?> config = const {}}) => FakeApi()
  ..on('GET', '/catalog', (_) => (200, catalogJson))
  ..on('GET', '/config', (_) => (200, {...configJson, ...config}))
  ..on('GET', '/progress', (_) => (200, progressJson))
  ..on('GET', '/subjects/1', (_) => (200, subjectJson))
  ..on('GET', '/quizzes/31', (_) => (200, quiz31))
  ..on('GET', '/quizzes/34', (_) => (200, quiz34))
  ..on('GET', '/quizzes/31/questions/101/image', (_) => (200, _png))
  ..on('GET', '/subjects/1/mistakes', (_) => (200, {'question_ids': []}))
  ..on(
    'GET',
    '/subjects/1/offline',
    (_) => (
      200,
      {
        'quiz_ids': [31, 34],
      },
    ),
  )
  ..on('POST', '/attempts', (_) => (201, {'attempt': {}}));

List<Map<String, dynamic>> attempts(FakeApi a) => [
  for (final r in a.requests)
    if (r.path == '/attempts') r.data as Map<String, dynamic>,
];

Future<(FakeApi, ProviderContainer)> open(
  WidgetTester t,
  String path, {
  bool premium = true,
  FakeApi? api,
  Map<String, Object> prefs = signedInPrefs,
  Size screen = phoneSize,
  double textScale = 1,
}) async {
  final (a, c) = await pumpApp(
    t,
    prefs: prefs,
    api: api ?? server(),
    screen: screen,
    textScale: textScale,
    overrides: [premiumActiveProvider.overrideWithValue(premium)],
  );
  unawaited(c.read(routerProvider).push(path));
  await settle(t);
  return (a, c);
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await settle(t, rounds: 4);
}

Future<void> answer(WidgetTester t, String option, {bool last = false}) async {
  await tap(t, find.text(option));
  await tap(t, find.text(last ? l.finish : l.nextQuestion));
}

void main() {
  group('the page of an exam', () {
    testWidgets('opens from the list, with its quiz and its papers', (t) async {
      await open(t, '/subject/1');
      await tap(t, find.text('Mathematics 2024'));
      expect(find.text(l.nationalExam('2024')), findsOneWidget);
      expect(find.text('5 questions · 2 hours'), findsOneWidget);
      expect(find.text(l.modePractice), findsOneWidget);
      expect(find.text(l.examCard), findsOneWidget);
      expect(find.text(l.readExam), findsOneWidget);
    });

    testWidgets('practice: steps after each answer, then the result', (
      t,
    ) async {
      final (a, c) = await open(t, '/subject/1/exam/11');
      await tap(t, find.byKey(const Key('mode-practice')));
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.byType(QuestionPicture), findsOneWidget);
      await tap(t, find.text('wrong 101'));
      expect(find.text(l.notQuiteAnswer('B')), findsOneWidget);
      expect(find.text('First step'), findsOneWidget);
      await tap(t, find.text(l.nextQuestion));
      await answer(t, 'right 102');
      await answer(t, 'right 103', last: true);

      expect(find.text('67%'), findsOneWidget);
      // One of two in Algebra is under 65%.
      expect(
        find.text('${l.resultGood} ${l.resultTopic('Algebra')}'),
        findsOneWidget,
      );
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text(l.toFix(1)), findsOneWidget);
      final sent = attempts(a).single;
      expect((sent['quiz_id'], sent['mode']), (31, 'practice'));
      expect(c.read(mistakesProvider(1)), [101]);

      await tap(t, find.text(l.seeAnswers));
      expect(find.text(l.rightWrong(2, 1)), findsOneWidget);
      await tap(t, find.bySemanticsLabel(RegExp('101')).first);
      expect(find.text('First step'), findsOneWidget);
    });

    testWidgets('practice goes on from the same question, also from Home', (
      t,
    ) async {
      final (_, c) = await open(t, '/subject/1/exam/11');
      await tap(t, find.byKey(const Key('mode-practice')));
      await answer(t, 'right 101');
      await tap(t, find.byIcon(Icons.close));
      expect(find.text(l.quitQuizTitle), findsNothing);
      expect(find.text(l.continueFrom(2)), findsOneWidget);

      c.read(routerProvider).go('/home');
      await settle(t);
      expect(find.text(l.practiceAt(2, 3)), findsOneWidget);
      await tap(t, find.byKey(const Key('continue-practice')));
      expect(find.text('2 / 3'), findsOneWidget);
      await answer(t, 'right 102');
      await answer(t, 'right 103', last: true);
      expect(find.text('100%'), findsOneWidget);
      await tap(t, find.text(l.done));
      expect(find.byKey(const Key('continue-practice')), findsNothing);
    });

    testWidgets(
      'exam mode: no answers shown, a way back, asks before leaving',
      (t) async {
        final (a, _) = await open(t, '/subject/1/exam/11');
        await tap(t, find.byKey(const Key('mode-exam')));
        expect(find.textContaining('1:59:'), findsOneWidget);
        await tap(t, find.text('wrong 101'));
        expect(find.text('First step'), findsNothing);
        await tap(t, find.text(l.nextQuestion));
        await tap(t, find.text(l.back));
        await answer(t, 'right 101');
        await tap(t, find.byIcon(Icons.close).first);
        expect(find.text(l.quitQuizTitle), findsOneWidget);
        await tap(t, find.text(l.stay));
        await answer(t, 'right 102');
        await answer(t, 'right 103', last: true);
        expect(attempts(a).single['mode'], 'exam');
        await tap(t, find.text(l.done));
        expect(find.text(l.bestScoreLong(3, 5)), findsOneWidget);
      },
    );
  });

  group('a Premium exam without Premium', () {
    final trial = quiz(
      34,
      2021,
      [question(401), question(402)],
      premium: true,
      total: 55,
    );

    testWidgets('the free questions, then the offer, and nothing is saved', (
      t,
    ) async {
      final (a, _) = await open(
        t,
        '/subject/1/exam/14',
        premium: false,
        api: server()..on('GET', '/quizzes/34/trial', (_) => (200, trial)),
      );
      expect(find.text(l.tryFreeQuestions(10)), findsOneWidget);
      await tap(t, find.byKey(const Key('mode-practice')));
      expect(find.text('1 / 55'), findsOneWidget);
      expect(find.text(l.freeQuestionOf(1, 2)), findsOneWidget);
      await answer(t, 'right 401');
      await answer(t, 'wrong 402', last: true);
      expect(find.text(l.offerTitle(2)), findsOneWidget);
      expect(find.text(l.offerScore(1, 2)), findsOneWidget);
      expect(find.text(l.offerBody(53)), findsOneWidget);
      expect(find.text(r'$2.50'), findsOneWidget);
      expect(attempts(a), isEmpty);

      await tap(t, find.text(l.notNow));
      expect(find.text(l.usedFree), findsOneWidget);
      await tap(t, find.byKey(const Key('mode-practice')));
      expect(find.byKey(const Key('trial-offer')), findsOneWidget);
      await tap(t, find.text(l.seePremium));
      expect(find.byType(PremiumScreen), findsOneWidget);
    });

    testWidgets('exam mode asks for Premium', (t) async {
      await open(t, '/subject/1/exam/14', premium: false);
      await tap(t, find.byKey(const Key('mode-exam')));
      expect(find.byType(PremiumScreen), findsOneWidget);
    });

    testWidgets('no free questions: practice asks for Premium too', (t) async {
      await open(
        t,
        '/subject/1/exam/14',
        premium: false,
        api: server(config: {'free_questions': 0}),
      );
      expect(find.text(l.tryFreeQuestions(10)), findsNothing);
      await tap(t, find.byKey(const Key('mode-practice')));
      expect(find.byType(PremiumScreen), findsOneWidget);
    });
  });

  group('topics and mistakes', () {
    testWidgets('weak topics come first and open their questions', (t) async {
      final (a, _) = await open(t, '/subject/1?tab=topics');
      expect(find.text(l.practiseFirst), findsOneWidget);
      await tap(t, find.text('Quadratic equations'));
      expect(find.text('1 / 1'), findsOneWidget);
      await tap(t, find.text('right 102'));
      await tap(t, find.text(l.done));
      final sent = attempts(a).single;
      expect(
        (sent['mode'], sent['subject_id'], sent['quiz_id']),
        ('topic', 1, null),
      );
    });

    testWidgets('closed half way, the answers so far still count', (t) async {
      final (a, c) = await open(t, '/practice/1?topic=Algebra');
      // Two from 2024 and two from 2021.
      expect(find.text('1 / 4'), findsOneWidget);
      await answer(t, 'wrong 101');
      await tap(t, find.byIcon(Icons.close));
      expect(attempts(a).single['answers'], [
        {'question_id': 101, 'chosen': 0},
      ]);
      expect(c.read(mistakesProvider(1)), [101]);
    });

    testWidgets('a mistake answered right leaves the list', (t) async {
      final (a, _) = await open(
        t,
        '/subject/1?tab=mistakes',
        api: server()
          ..on(
            'GET',
            '/subjects/1/mistakes',
            (_) => (
              200,
              {
                'question_ids': [402, 101],
              },
            ),
          ),
      );
      a.on(
        'POST',
        '/attempts',
        (_) => throw DioException.connectionError(
          requestOptions: RequestOptions(),
          reason: 'offline',
        ),
      );
      expect(find.text(l.practiseCount(2)), findsOneWidget);
      await tap(t, find.text('Algebra · ${l.questionSource('2021', 2)}'));
      await tap(t, find.text('right 402'));
      await tap(t, find.text(l.done));
      expect(find.text(l.practiseCount(1)), findsOneWidget);
    });

    testWidgets('locked without Premium, with what they do and the price', (
      t,
    ) async {
      await open(t, '/subject/1?tab=topics', premium: false);
      expect(find.text(l.topicsGateTitle), findsOneWidget);
      expect(find.text(l.fromPrice(r'$1')), findsOneWidget);
      await tap(t, find.text(l.tabMistakes));
      expect(find.text(l.mistakesGateTitle), findsOneWidget);
    });

    testWidgets('made free by the admin: open, with the exams that are free', (
      t,
    ) async {
      await open(
        t,
        '/practice/1?topic=Algebra',
        premium: false,
        api: server(
          config: const {
            'access': {'topics': 'free'},
          },
        ),
      );
      expect(find.text('1 / 2'), findsOneWidget);
    });

    testWidgets('switched off by the admin: no tab', (t) async {
      await open(
        t,
        '/subject/1',
        api: server(
          config: const {
            'features': {'topics': false, 'mistakes': false},
          },
        ),
      );
      expect(find.text(l.tabTopics), findsNothing);
      expect(find.text(l.tabMistakes), findsNothing);
      expect(find.text(l.tabTextbooks), findsOneWidget);
    });
  });

  group('without internet', () {
    testWidgets('a downloaded subject works: quizzes, pictures and topics', (
      t,
    ) async {
      final (a, c) = await open(t, '/subject/1');
      await tap(t, find.byKey(const Key('offline-download')));
      await settle(t);
      expect(find.byKey(const Key('offline-saved')), findsOneWidget);
      final saved = c.read(offlineSubjectsProvider)[1]!;
      expect(saved.quizIds, [31, 34]);
      expect(saved.questions, 5);

      a.handlers.clear();
      unawaited(c.read(routerProvider).push('/quiz/34?mode=practice'));
      await settle(t);
      expect(find.text('1 / 2'), findsOneWidget);
      c.read(routerProvider).pop();
      await settle(t);
      unawaited(c.read(routerProvider).push('/practice/1?topic=Algebra'));
      await settle(t);
      expect(find.text('1 / 4'), findsOneWidget);
      expect(find.text(l.pictureFailed), findsNothing);
      c.read(routerProvider).pop();
      await settle(t);

      c.read(routerProvider).go('/downloads');
      await settle(t);
      await tap(t, find.byTooltip(l.deleteNamed('Mathematics')));
      await tap(t, find.text(l.delete));
      expect(c.read(offlineSubjectsProvider), isEmpty);
      unawaited(c.read(routerProvider).push('/quiz/34?mode=practice'));
      await settle(t);
      expect(find.byKey(const Key('no-internet')), findsOneWidget);
    });

    testWidgets('a download that stops can be tried again', (t) async {
      final api = server()..handlers.remove('GET /quizzes/34');
      final (_, _) = await open(t, '/subject/1', api: api);
      await tap(t, find.byKey(const Key('offline-download')));
      await settle(t);
      expect(find.text(l.offlineFailed), findsOneWidget);
      api.on('GET', '/quizzes/34', (_) => (200, quiz34));
      await tap(t, find.byKey(const Key('offline-download')));
      await settle(t);
      expect(find.byKey(const Key('offline-saved')), findsOneWidget);
    });
  });

  testWidgets('a mistake is reported, or kept until there is internet', (
    t,
  ) async {
    final (a, c) = await open(t, '/quiz/31?mode=practice');
    await tap(t, find.byKey(const Key('report')));
    await tap(t, find.byKey(const Key('report-picture')));
    expect(find.text(l.reportLater), findsOneWidget);

    a.on('POST', '/questions/101/reports', (_) => (204, null));
    await t.runAsync(() => c.read(progressRepositoryProvider).load());
    final sent = a.requests.where((r) => r.path.endsWith('/reports')).last;
    expect(sent.data, {'reason': 'picture'});
    await tap(t, find.byKey(const Key('report')));
    await tap(t, find.byKey(const Key('report-answer')));
    await settle(t);
    expect(find.text(l.reportThanks), findsOneWidget);
  });
}
