import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dugsisare/features/progress/progress_repository.dart';
import 'package:dugsisare/features/quiz/quiz_engine.dart';
import 'package:dugsisare/features/quiz/quiz_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A server whose answers to POST /attempts wait until the test lets them go.
class GatedServer implements HttpClientAdapter {
  final accepted = <String>{};
  final _waiting = <(String, Completer<bool>)>[];

  /// client_ids of the posts waiting for an answer, oldest first.
  List<String> get waiting => [for (final w in _waiting) w.$1];

  /// Answers the oldest waiting post: saved, or "no network".
  void answer({bool online = true}) {
    final (id, c) = _waiting.removeAt(0);
    if (online) accepted.add(id);
    c.complete(online);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    final id = (o.data as Map)['client_id'] as String;
    final c = Completer<bool>();
    _waiting.add((id, c));
    if (!await c.future) {
      throw DioException.connectionError(requestOptions: o, reason: 'offline');
    }
    return ResponseBody.fromString(
      jsonEncode({'attempt': {}}),
      201,
      headers: {
        'content-type': ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<void> idle() => Future<void>.delayed(const Duration(milliseconds: 30));

void main() {
  late SharedPreferences prefs;
  late GatedServer server;
  late Dio dio;

  ProgressRepository repo() =>
      ProgressRepository(dio, prefs, 1, () => DateTime.utc(2026, 12, 20, 9));

  String item(String id) => jsonEncode({
    'client_id': id,
    'quiz_id': 1,
    'mode': 'practice',
    'answers': [],
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    server = GatedServer();
    dio = Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'))
      ..httpClientAdapter = server;
  });

  List<String> queued() => [
    for (final s in prefs.getStringList('pending_attempts:1') ?? const [])
      (jsonDecode(s) as Map)['client_id'] as String,
  ];

  test(
    'a quiz finished while the queue is full and sending is never lost unsent',
    () async {
      await prefs.setStringList('pending_attempts:1', [
        for (var i = 0; i < 100; i++) item('q$i'),
      ]);
      final r = repo();
      final sending = r.flush();
      await idle();
      expect(server.waiting, ['q0']);

      // A quiz is finished now: the queue keeps the newest 100, so q0 (being sent) leaves it.
      final quiz = QuizData(
        id: 1,
        subjectId: 1,
        title: 'T',
        isPremium: false,
        questions: const [
          QuizQuestion(
            id: 1,
            prompt: 'p',
            options: ['a', 'b'],
            correctIndex: 0,
          ),
        ],
      );
      final s = QuizSession(quiz, mode: QuizMode.practice)..choose(0);
      unawaited(
        r.recordAttempt(
          quizId: 1,
          mode: QuizMode.practice,
          result: s.result(elapsed: Duration.zero),
        ),
      );
      await idle();
      expect(queued().first, 'q1');

      server.answer(); // q0 saved
      await idle();
      // q1 was never sent, so it must still be waiting (or on its way).
      expect(queued().contains('q1') || server.waiting.contains('q1'), isTrue);

      // Then the phone goes offline.
      while (server.waiting.isNotEmpty) {
        server.answer(online: false);
        await idle();
      }
      await sending;
      expect(queued(), contains('q1'));
    },
  );

  test(
    'quizzes still waiting are not sent once another student uses the phone',
    () async {
      await prefs.setStringList('pending_attempts:1', [item('a'), item('b')]);
      var signedIn = 1;
      final r = ProgressRepository(
        dio,
        prefs,
        1,
        () => DateTime.utc(2026, 12, 20, 9),
        signedInId: () => signedIn,
      );
      final sending = r.flush();
      await idle();
      expect(server.waiting, ['a']);

      signedIn =
          2; // signed out, and a friend signed in, while "a" was on its way
      server.answer();
      await idle();
      expect(server.waiting, isEmpty);
      await sending;
      expect(queued(), ['b']); // waits for its own student
    },
  );

  test(
    'two copies of the queue sending at once never drop an unsent quiz',
    () async {
      // The repository is rebuilt (for example after the sign-in state refreshes) while the
      // old one is still sending.
      await prefs.setStringList('pending_attempts:1', [
        item('a'),
        item('b'),
        item('c'),
      ]);
      final first = repo().flush();
      await idle();
      final second = repo().flush();
      await idle();

      // Answer everything that comes, saved, until a post of "b" is waiting; then the network drops.
      for (var i = 0; i < 10 && server.waiting.isNotEmpty; i++) {
        final offline = server.waiting.first == 'b';
        server.answer(online: !offline);
        await idle();
      }
      while (server.waiting.isNotEmpty) {
        server.answer(online: false);
        await idle();
      }
      await Future.wait([first, second]);

      // "b" was never saved by the server, so the phone must still have it.
      expect(server.accepted, isNot(contains('b')));
      expect(queued(), contains('b'));
    },
  );
}
