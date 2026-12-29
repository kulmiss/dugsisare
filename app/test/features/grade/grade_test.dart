import 'dart:convert';

import 'package:dugsisare/core/content/content_repository.dart';
import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:dugsisare/features/auth/auth_controller.dart';
import 'package:dugsisare/features/grade/grade_controller.dart';
import 'package:dugsisare/features/notifications/push_service.dart';
import 'package:dugsisare/l10n/gen/app_localizations_en.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';

final l = AppLocalizationsEn();

FakeApi api({int putStatus = 200}) => FakeApi()
  ..on('GET', '/catalog', (_) => (200, fiveGradesJson))
  ..on('GET', '/config', (_) => (200, configWithExamJson))
  ..on('GET', '/progress', (_) => (200, progressJson))
  ..on('GET', '/notifications', (_) => (200, notificationsJson))
  ..on('PUT', '/push-token', (_) => (204, null))
  ..on('PUT', '/me/grade', (_) => (putStatus, <String, Object?>{}));

List<Object?> sentGrades(FakeApi a) => [
  for (final r in a.requests)
    if (r.path == '/me/grade') (r.data as Map)['grade_id'],
];

class _Topics extends NoPushService {
  final topics = <String>{'new_content', 'new_quizzes'};
  @override
  Future<bool> start() async => true;
  @override
  Future<void> subscribe(String topic) async => topics.add(topic);
  @override
  Future<void> unsubscribe(String topic) async => topics.remove(topic);
}

const _open = {'onboarding_done': true};

void main() {
  group('catalog', () {
    test('lists grades low to high and starts on the highest', () {
      final c = Catalog.fromJson(fiveGradesJson);
      expect(c.grades.map((g) => g.order), [8, 9, 10, 11, 12]);
      expect(c.grade!.name, 'Grade 12');
      expect(c.needsGrade, isTrue);
      expect(c.forGrade(2).grade!.name, 'Grade 8');
      expect(c.forGrade(2).needsGrade, isFalse);
    });

    test('a picked grade that is hidden now asks again', () {
      final c = Catalog.fromJson(fiveGradesJson).forGrade(99);
      expect(c.grade!.name, 'Grade 12');
      expect(c.needsGrade, isTrue);
    });

    test('a grade with nothing switched on in it is hidden', () {
      final c = Catalog.fromJson(fiveGradesJson).forGrade(3);
      final v = c.visible(const AppFeatures({'textbooks'}));
      expect(v.grades.map((g) => g.order), [8, 12]);
      expect(v.grade!.name, 'Grade 12');
      expect(c.visible(const AppFeatures()).grades, hasLength(5));
    });

    test('one grade never asks, and no grades is empty', () {
      expect(Catalog.fromJson(catalogJson).needsGrade, isFalse);
      final none = Catalog.fromJson(const {'grades': []});
      expect(none.grade, isNull);
      expect(none.subjects, isEmpty);
    });
  });

  testWidgets('Home asks once, then shows only that grade', (t) async {
    final fake = api();
    await pumpApp(t, prefs: _open, api: fake);
    expect(find.text(l.gradeQuestion), findsOneWidget);
    expect(find.text('Mathematics'), findsOneWidget);

    await t.tap(find.byKey(const Key('grade-chip-2')));
    await settle(t);
    expect(find.text(l.gradeQuestion), findsNothing);
    expect(find.text('Science'), findsOneWidget);
    expect(find.text('Mathematics'), findsNothing);
    // Grade 8 has its own exam day: 6 May, not 20 May.
    expect(find.text(l.examCountdownDays(143)), findsOneWidget);
    expect(sentGrades(fake), isEmpty); // signed out: stays on the phone
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('grade_id'), 2);
  });

  testWidgets('the grade can be changed on Home, and a grade with no exam has '
      'no countdown', (t) async {
    final fake = api();
    await pumpApp(t, prefs: {...signedInPrefs, 'grade_id': 1}, api: fake);
    expect(find.text(l.examCountdownDays(157)), findsOneWidget);
    await t.tap(find.byKey(const Key('grade-button')));
    await settle(t);
    await t.tap(find.byKey(const Key('grade-option-3')));
    await settle(t);
    expect(find.text('Grade 9'), findsOneWidget);
    expect(find.text('English 9'), findsOneWidget);
    expect(find.byKey(const Key('exam-countdown')), findsNothing);
    expect(sentGrades(fake), [3]);
    expect(
      (await SharedPreferences.getInstance()).getBool('grade_unsent'),
      isNull,
    );
  });

  testWidgets('Library and Profile show the grade too', (t) async {
    final prefs = {..._open, 'grade_id': 2};
    await pumpApp(t, prefs: prefs, api: api(), location: '/library');
    expect(find.text('Grade 8'), findsOneWidget);
    expect(find.text('Social Studies'), findsOneWidget);
    await t.tap(find.text(l.navProfile));
    await settle(t);
    await t.tap(find.byKey(const Key('grade-row')));
    await settle(t);
    await t.tap(find.byKey(const Key('grade-option-1')));
    await settle(t);
    expect(find.text('Grade 12'), findsOneWidget);
  });

  testWidgets('with one grade nothing about grades is shown', (t) async {
    final fake = api()..on('GET', '/catalog', (_) => (200, catalogJson));
    await pumpApp(t, prefs: _open, api: fake);
    expect(find.text(l.gradeQuestion), findsNothing);
    expect(find.byKey(const Key('grade-button')), findsNothing);
  });

  testWidgets('a chosen grade that becomes empty is hidden, and comes back', (
    t,
  ) async {
    var orders = {8, 12};
    final fake = api()..on('GET', '/catalog', (_) => (200, onlyGrades(orders)));
    final (_, c) = await pumpApp(
      t,
      prefs: {...signedInPrefs, 'grade_id': 2},
      api: fake,
    );
    Future<void> reload(Set<int> now) async {
      orders = now;
      await t.runAsync(() => c.read(catalogProvider.notifier).reload());
      await settle(t);
    }

    expect(find.text('Science'), findsOneWidget);
    await reload({12}); // the only one left is shown, without a question
    expect(find.text('Mathematics'), findsOneWidget);
    expect(find.text(l.gradeQuestion), findsNothing);
    await reload({9, 12}); // more to choose from: Home asks
    expect(find.text(l.gradeQuestion), findsOneWidget);
    expect(find.byKey(const Key('grade-chip-2')), findsNothing);
    await reload({}); // nothing at all: no countdown of a grade nobody sees
    expect(find.text(l.nothingYet), findsOneWidget);
    expect(find.text(l.gradeQuestion), findsNothing);
    expect(find.byKey(const Key('exam-countdown')), findsNothing);
    await reload({8, 9, 12});
    expect(find.text('Science'), findsOneWidget);
    expect(find.text(l.gradeQuestion), findsNothing);
    expect(sentGrades(fake), isEmpty); // the choice itself never changed
  });

  testWidgets('a change made offline is sent at the next start', (t) async {
    final fake = api();
    await pumpApp(
      t,
      prefs: {...signedInPrefs, 'grade_id': 2, 'grade_unsent': true},
      api: fake,
    );
    expect(sentGrades(fake), [2]);
  });

  testWidgets('a server error keeps the change for later, a refusal does not', (
    t,
  ) async {
    for (final (status, kept) in [(500, true), (422, null)]) {
      final (_, c) = await pumpApp(
        t,
        prefs: signedInPrefs,
        api: api(putStatus: status),
      );
      await t.runAsync(() => c.read(gradeChoiceProvider.notifier).pick(2));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('grade_unsent'), kept, reason: '$status');
      await t.pumpWidget(const SizedBox());
    }
  });

  group('sign-in', () {
    Future<(FakeApi, int?)> signIn(
      WidgetTester t,
      Map<String, Object> prefs,
      int? onServer,
    ) async {
      final fake = api()
        ..on(
          'POST',
          '/auth/google',
          (_) => (
            200,
            {
              'token': 'x',
              'user': {
                'id': 1,
                'name': 'Amina',
                'email': 'a@example.com',
                'grade_id': onServer,
              },
            },
          ),
        );
      final (_, c) = await pumpApp(t, prefs: {..._open, ...prefs}, api: fake);
      await t.runAsync(
        () => c.read(authControllerProvider.notifier).signInWithGoogle(),
      );
      await settle(t);
      return (fake, c.read(gradeChoiceProvider));
    }

    testWidgets('a new phone gets the grade of the account', (t) async {
      final (fake, grade) = await signIn(t, const {}, 2);
      expect(grade, 2);
      expect(sentGrades(fake), isEmpty);
    });

    testWidgets('a grade picked before sign-in goes to the account', (t) async {
      final (fake, grade) = await signIn(t, const {
        'grade_id': 3,
        'grade_unsent': true,
      }, 2);
      expect(grade, 3);
      expect(sentGrades(fake), [3]);
    });

    testWidgets('the last student\'s grade does not win on a shared phone', (
      t,
    ) async {
      final (fake, grade) = await signIn(t, const {'grade_id': 3}, 2);
      expect(grade, 2);
      expect(sentGrades(fake), isEmpty);
    });
  });

  testWidgets('notifications follow the grade', (t) async {
    final push = _Topics();
    final (_, c) = await pumpApp(
      t,
      prefs: {...signedInPrefs, 'grade_id': 1},
      api: api(),
      push: push,
    );
    // The shared topics from before there were grades are left.
    expect(push.topics, {
      'announcements',
      'new_content_grade_1',
      'new_quizzes_grade_1',
    });
    await t.runAsync(() => c.read(gradeChoiceProvider.notifier).pick(2));
    await settle(t);
    expect(push.topics, {
      'announcements',
      'new_content_grade_2',
      'new_quizzes_grade_2',
    });
  });

  group('only the grade on screen', () {
    ContentItem paper(int id, int subjectId, String title) => ContentItem(
      kind: ContentKind.exam,
      id: id,
      subjectId: subjectId,
      subjectName: 'x',
      title: title,
      year: 2024,
      paper: 1,
      isPremium: false,
      isNew: false,
      size: 1000,
    );

    test('a subject the list does not know is never "another grade"', () {
      final c = Catalog.fromJson(fiveGradesJson).forGrade(2);
      expect(c.isOtherGrade(1), isTrue);
      expect(c.isOtherGrade(80), isFalse);
      expect(c.isOtherGrade(999), isFalse);
    });

    testWidgets('Downloads and Continue hide files of the other grade, and '
        'bring them back', (t) async {
      final items = [
        paper(1, 1, 'Maths twelve'),
        paper(2, 80, 'Science eight'),
        paper(3, 999, 'Old paper'),
      ];
      final (_, c) = await pumpApp(
        t,
        prefs: {
          ..._open,
          'grade_id': 2,
          'last_read': jsonEncode({'key': 'exam:1', 'page': 4}),
        },
        api: api(),
        location: '/downloads',
        overrides: [
          downloadManagerProvider.overrideWith(
            () => PresetDownloads({
              'exam:1': DownloadState(DownloadStatus.done, item: items[0]),
              for (final i in items.skip(1))
                i.key: DownloadState(DownloadStatus.queued, item: i),
              'exam:4': DownloadState(
                DownloadStatus.queued,
                item: paper(4, 2, 'Physics twelve'),
              ),
            }),
          ),
        ],
      );
      expect(find.text('Science eight'), findsOneWidget);
      expect(find.text('Old paper'), findsOneWidget);
      expect(find.text('Physics twelve'), findsNothing);
      expect(find.text(l.downloadsOtherGrades(1)), findsOneWidget);
      await t.tap(find.text(l.navHome));
      await settle(t);
      expect(find.text('Maths twelve'), findsNothing);

      await t.runAsync(() => c.read(gradeChoiceProvider.notifier).pick(1));
      await settle(t);
      expect(find.text('Maths twelve'), findsOneWidget);
      await t.tap(find.text(l.navDownloads));
      await settle(t);
      expect(find.text('Physics twelve'), findsOneWidget);
      expect(find.text('Science eight'), findsNothing);
    });

    testWidgets('Progress asks for the grade and never shows the other one, '
        'also offline', (t) async {
      var offline = false;
      final asked = <Object?>[];
      final fake = api()
        ..on('GET', '/progress', (o) {
          if (offline) return (500, null);
          asked.add(o.queryParameters['grade_id']);
          return (200, progressJson);
        });
      final (_, c) = await pumpApp(
        t,
        prefs: {...signedInPrefs, 'grade_id': 1},
        api: fake,
        location: '/progress',
      );
      expect(asked.toSet(), {1});
      expect(find.text(l.quizzesDone), findsOneWidget);

      offline = true;
      await t.runAsync(() => c.read(gradeChoiceProvider.notifier).pick(2));
      await settle(t);
      expect(find.text(l.quizzesDone), findsNothing);

      await t.runAsync(() => c.read(gradeChoiceProvider.notifier).pick(1));
      await settle(t);
      expect(find.text(l.quizzesDone), findsOneWidget); // the saved copy
    });
  });
}
