import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dugsisare/core/api/api_client.dart';
import 'package:dugsisare/core/content/content_repository.dart';
import 'package:dugsisare/core/content/models.dart';
import 'package:dugsisare/core/files/download_manager.dart';
import 'package:dugsisare/core/storage/prefs.dart';
import 'package:dugsisare/core/storage/secure_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_api.dart';

final pdf = Uint8List.fromList([
  ...'%PDF-1.4 '.codeUnits,
  ...List.generate(300000, (i) => i % 251),
]);

ContentItem item({String? sha, bool premium = false}) => ContentItem(
  kind: ContentKind.exam,
  id: 11,
  subjectId: 1,
  subjectName: 'Mathematics',
  title: 'Mathematics 2024 Paper 1',
  year: 2024,
  paper: 1,
  isPremium: premium,
  isNew: false,
  size: pdf.length,
  sha256: sha ?? sha256.convert(pdf).toString(),
);

Future<(ProviderContainer, FakeApi, Directory)> setup({
  Map<String, Object> prefs = const {},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final api = FakeApi();
  final dir = Directory.systemTemp.createTempSync('dl');
  addTearDown(() => dir.deleteSync(recursive: true));
  final store = MemorySecureStore();
  final c = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      secureStoreProvider.overrideWithValue(store),
      dioProvider.overrideWithValue(api.dio()),
      filesDirProvider.overrideWithValue(dir),
    ],
  );
  addTearDown(c.dispose);
  return (c, api, dir);
}

/// Sends the file in small pieces and counts them, like a real connection.
class _Pieces implements HttpClientAdapter {
  int sent = 0;
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async => ResponseBody(_pieces(), 200);

  Stream<Uint8List> _pieces() async* {
    for (var i = 0; i < pdf.length; i += 1000) {
      sent++;
      yield Uint8List.sublistView(pdf, i, min(i + 1000, pdf.length));
      await Future<void>.delayed(Duration.zero);
    }
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('a full phone stops the download at once and says why', () async {
    final (_, _, dir) = await setup();
    final server = _Pieces();
    final c = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
        secureStoreProvider.overrideWithValue(MemorySecureStore()),
        dioProvider.overrideWithValue(Dio()..httpClientAdapter = server),
        filesDirProvider.overrideWithValue(dir),
      ],
    );
    addTearDown(c.dispose);
    Directory('${dir.path}/files').createSync();
    // Every write to /dev/full fails with "No space left on device".
    Link('${dir.path}/files/exam_11.part').createSync('/dev/full');

    await c.read(downloadManagerProvider.notifier).download(item());

    final s = c.read(downloadManagerProvider)['exam:11']!;
    expect(s.status, DownloadStatus.failed);
    expect(s.error, 'no_space');
    // The rest is not fetched for nothing: students pay for their data.
    expect(server.sent, lessThan(pdf.length ~/ 3000));
  }, skip: Platform.isLinux ? false : 'needs /dev/full');

  test(
    'a phone that cannot save files says so, it does not wait forever',
    () async {
      final (c, api, dir) = await setup();
      api.on('GET', '/files/exam/11', (_) => (200, pdf));
      File('${dir.path}/files').writeAsStringSync('in the way');
      await c.read(downloadManagerProvider.notifier).download(item());
      final s = c.read(downloadManagerProvider)['exam:11']!;
      expect(s.status, DownloadStatus.failed);
    },
  );

  test(
    'download saves an encrypted copy and opens it back as the same PDF',
    () async {
      final (c, api, dir) = await setup();
      api.on('GET', '/files/exam/11', (_) => (200, pdf));
      final dm = c.read(downloadManagerProvider.notifier);

      await dm.download(item());

      expect(
        c.read(downloadManagerProvider)['exam:11']!.status,
        DownloadStatus.done,
      );
      final files = dir.listSync(recursive: true).whereType<File>().toList();
      expect(files.where((f) => f.path.endsWith('.part')), isEmpty);
      for (final f in files) {
        expect(
          String.fromCharCodes(f.readAsBytesSync().take(4096)).contains('%PDF'),
          isFalse,
          reason: '${f.path} must not hold a readable PDF',
        );
      }
      expect(await dm.openBytes('exam:11'), pdf);
    },
  );

  test('a broken download resumes from where it stopped', () async {
    final (c, api, dir) = await setup();
    final dm = c.read(downloadManagerProvider.notifier);
    // first attempt: connection drops (no handler)
    await dm.download(item());
    expect(
      c.read(downloadManagerProvider)['exam:11']!.status,
      DownloadStatus.failed,
    );
    // pretend the first 1000 bytes arrived before the drop
    final part = File('${dir.path}/files/exam_11.part')
      ..createSync(recursive: true);
    part.writeAsBytesSync(pdf.sublist(0, 1000));

    String? range;
    api.on('GET', '/files/exam/11', (o) {
      range = o.headers['Range'] as String?;
      return (206, pdf.sublist(1000));
    });
    await dm.download(item());

    expect(range, 'bytes=1000-');
    expect(
      c.read(downloadManagerProvider)['exam:11']!.status,
      DownloadStatus.done,
    );
    expect(await dm.openBytes('exam:11'), pdf);
  });

  test(
    'a busy server or a web page keeps the part already downloaded',
    () async {
      final (c, api, dir) = await setup();
      final part = File('${dir.path}/files/exam_11.part')
        ..createSync(recursive: true)
        ..writeAsBytesSync(pdf.sublist(0, 1000));
      final dm = c.read(downloadManagerProvider.notifier);
      for (final answer in <(int, Object?)>[
        (429, {'message': 'Too Many Attempts.'}),
        (403, '<html>Sign in to the Wi-Fi</html>'),
      ]) {
        api.on('GET', '/files/exam/11', (_) => answer);
        await dm.download(item());
        expect(part.existsSync(), isTrue, reason: '${answer.$1}');
      }
      // A real no from our server: the part is of no use.
      api.on(
        'GET',
        '/files/exam/11',
        (_) => (402, {'code': 'premium_required'}),
      );
      await dm.download(item());
      expect(part.existsSync(), isFalse);
    },
  );

  test('a file that does not match its checksum is thrown away', () async {
    final (c, api, dir) = await setup();
    api.on('GET', '/files/exam/11', (_) => (200, pdf));
    final dm = c.read(downloadManagerProvider.notifier);
    await dm.download(item(sha: 'deadbeef'));
    expect(
      c.read(downloadManagerProvider)['exam:11']!.status,
      DownloadStatus.failed,
    );
    expect(dir.listSync(recursive: true).whereType<File>(), isEmpty);
  });

  test(
    'premium refused by the server shows as locked, not as a crash',
    () async {
      final (c, api, _) = await setup();
      api.on(
        'GET',
        '/files/exam/11',
        (_) => (402, {'code': 'premium_required'}),
      );
      await c
          .read(downloadManagerProvider.notifier)
          .download(item(premium: true));
      final s = c.read(downloadManagerProvider)['exam:11']!;
      expect(s.status, DownloadStatus.failed);
      expect(s.error, 'premium_required');
    },
  );

  test('downloads are listed with total size and can be deleted', () async {
    final (c, api, dir) = await setup();
    api.on('GET', '/files/exam/11', (_) => (200, pdf));
    final dm = c.read(downloadManagerProvider.notifier);
    await dm.download(item());
    expect(dm.downloaded().single.item.title, 'Mathematics 2024 Paper 1');
    expect(dm.totalBytes(), pdf.length);

    await dm.delete('exam:11');
    expect(dm.downloaded(), isEmpty);
    expect(dir.listSync(recursive: true).whereType<File>(), isEmpty);
  });

  test('the list of downloads survives an app restart', () async {
    final (c, api, dir) = await setup();
    api.on('GET', '/files/exam/11', (_) => (200, pdf));
    await c.read(downloadManagerProvider.notifier).download(item());
    final saved = c
        .read(sharedPreferencesProvider)
        .getString('downloads_index')!;
    final key = await c.read(secureStoreProvider).read('file_key');

    final sp2 = c.read(sharedPreferencesProvider);
    final c2 = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp2),
        secureStoreProvider.overrideWithValue(
          MemorySecureStore({'file_key': key!}),
        ),
        dioProvider.overrideWithValue(api.dio()),
        filesDirProvider.overrideWithValue(dir),
      ],
    );
    addTearDown(c2.dispose);
    expect(saved, contains('exam:11'));
    expect(
      c2.read(downloadManagerProvider)['exam:11']!.status,
      DownloadStatus.done,
    );
    expect(
      await c2.read(downloadManagerProvider.notifier).openBytes('exam:11'),
      pdf,
    );
  });

  test(
    'leftover files from a crash are removed at start, real downloads stay',
    () async {
      final (c, api, dir) = await setup();
      api.on('GET', '/files/exam/11', (_) => (200, pdf));
      await c.read(downloadManagerProvider.notifier).download(item());
      final files = Directory('${dir.path}/files');
      final strayEnc = File('${files.path}/exam_99.enc')..writeAsBytesSync([1]);
      final strayTmp = File('${files.path}/exam_98.enc.tmp')
        ..writeAsBytesSync([1]);
      final oldPart = File('${files.path}/exam_97.part')..writeAsBytesSync([1]);
      oldPart.setLastModifiedSync(
        DateTime.now().subtract(const Duration(days: 8)),
      );
      final freshPart = File('${files.path}/exam_96.part')
        ..writeAsBytesSync([1]);

      final c2 = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(
            c.read(sharedPreferencesProvider),
          ),
          secureStoreProvider.overrideWithValue(c.read(secureStoreProvider)),
          dioProvider.overrideWithValue(api.dio()),
          filesDirProvider.overrideWithValue(dir),
        ],
      );
      addTearDown(c2.dispose);
      c2.read(downloadManagerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 200));

      expect(strayEnc.existsSync(), isFalse);
      expect(strayTmp.existsSync(), isFalse);
      expect(oldPart.existsSync(), isFalse);
      expect(freshPart.existsSync(), isTrue, reason: 'may still be resumed');
      expect(File('${files.path}/exam_11.enc').existsSync(), isTrue);
      expect(
        await c2.read(downloadManagerProvider.notifier).openBytes('exam:11'),
        pdf,
      );
    },
  );

  test('downloads switched off: nothing is asked from the server', () async {
    final (c, api, _) = await setup(
      prefs: {'cache:/config': '{"features":{"downloads":false}}'},
    );
    api.on('GET', '/files/exam/11', (_) => (200, pdf));
    await c.read(configProvider.future);
    await c.read(downloadManagerProvider.notifier).download(item());
    expect(api.requests.where((r) => r.path.startsWith('/files/')), isEmpty);
    expect(
      c.read(downloadManagerProvider)['exam:11']!.status,
      DownloadStatus.none,
    );
  });

  test(
    'a "turned off" answer is shown and the switches are checked again',
    () async {
      final (c, api, _) = await setup();
      api.on(
        'GET',
        '/files/exam/11',
        (_) => (403, utf8.encode('{"code":"feature_off"}')),
      );
      var events = 0;
      final sub = c
          .read(featureOffEventsProvider)
          .stream
          .listen((_) => events++);
      addTearDown(sub.cancel);
      await c.read(downloadManagerProvider.notifier).download(item());
      await Future<void>.delayed(Duration.zero);
      final s = c.read(downloadManagerProvider)['exam:11']!;
      expect(s.status, DownloadStatus.failed);
      expect(s.error, 'feature_off');
      expect(events, 1);
    },
  );

  test('a download that arrived whole but was not saved yet finishes without asking again', () async {
    final (c, api, dir) = await setup();
    // The app closed after the last byte arrived, before the encrypted copy was made.
    File('${dir.path}/files/exam_11.part')
      ..createSync(recursive: true)
      ..writeAsBytesSync(pdf);
    var asked = 0;
    api.on('GET', '/files/exam/11', (o) {
      asked++;
      return (
        416,
        {'message': 'Range Not Satisfiable'},
      ); // what Laravel answers
    });
    final dm = c.read(downloadManagerProvider.notifier);
    await dm.download(item());

    expect(asked, 0);
    expect(
      c.read(downloadManagerProvider)['exam:11']!.status,
      DownloadStatus.done,
    );
    expect(await dm.openBytes('exam:11'), pdf);
  });

  group('a file the admin replaced', () {
    final v2 = Uint8List.fromList([...pdf.take(5000), 1, 2, 3]);
    ContentItem itemV2() => ContentItem(
      kind: ContentKind.exam,
      id: 11,
      subjectId: 1,
      subjectName: 'Mathematics',
      title: 'Mathematics 2024 Paper 1',
      year: 2024,
      paper: 1,
      isPremium: false,
      isNew: false,
      size: v2.length,
      sha256: sha256.convert(v2).toString(),
    );

    test('is seen as outdated and is updated to the new file', () async {
      final (c, api, _) = await setup();
      api.on('GET', '/files/exam/11', (_) => (200, pdf));
      final dm = c.read(downloadManagerProvider.notifier);
      await dm.download(item());
      expect(dm.isOutdated(item()), isFalse);
      expect(dm.isOutdated(itemV2()), isTrue);

      api.on('GET', '/files/exam/11', (_) => (200, v2));
      await dm.update(itemV2());

      expect(await dm.openBytes('exam:11'), v2);
      expect(dm.isOutdated(itemV2()), isFalse);
      expect(
        c.read(downloadManagerProvider)['exam:11']!.status,
        DownloadStatus.done,
      );
    });

    test('offline: the old copy stays and still opens', () async {
      final (c, api, _) = await setup();
      api.on('GET', '/files/exam/11', (_) => (200, pdf));
      final dm = c.read(downloadManagerProvider.notifier);
      await dm.download(item());

      api.handlers.clear(); // offline
      await dm.update(itemV2());

      expect(
        c.read(downloadManagerProvider)['exam:11']!.status,
        DownloadStatus.done,
      );
      expect(await dm.openBytes('exam:11'), pdf);
      expect(dm.isOutdated(itemV2()), isTrue);
    });
  });
}
