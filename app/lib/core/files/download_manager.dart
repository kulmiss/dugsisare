import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../analytics/analytics.dart';
import '../api/api_client.dart';
import '../content/content_repository.dart';
import '../content/models.dart';
import '../storage/prefs.dart';
import '../storage/secure_store.dart';
import 'file_vault.dart';

enum DownloadStatus { none, queued, downloading, done, failed }

class DownloadState {
  const DownloadState(
    this.status, {
    this.received = 0,
    this.total = 0,
    this.error,
    this.item,
  });
  final DownloadStatus status;
  final int received;
  final int total;
  final String? error;
  final ContentItem? item;
  double get progress => total <= 0 ? 0 : (received / total).clamp(0, 1);
}

class DownloadedFile {
  const DownloadedFile(this.item, this.bytes, this.savedAt);
  final ContentItem item;
  final int bytes;
  final DateTime savedAt;
}

/// App-private folder for downloads. Overridden in tests.
final filesDirProvider = Provider<Directory>(
  (ref) => throw UnimplementedError('override filesDirProvider'),
);

/// Downloads PDFs, resumes broken downloads, checks the checksum, then keeps
/// only an encrypted copy. Opens them back into memory for the reader.
class DownloadManager extends Notifier<Map<String, DownloadState>> {
  static const _indexKey = 'downloads_index';
  final _cancel = <String, CancelToken>{};
  final _index = <String, Map<String, dynamic>>{};
  Future<void> _queue = Future.value();

  @override
  Map<String, DownloadState> build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_indexKey);
    _index.clear();
    if (raw != null) {
      (jsonDecode(raw) as Map<String, dynamic>).forEach(
        (k, v) => _index[k] = (v as Map).cast<String, dynamic>(),
      );
    }
    Future.microtask(_removeStrayFiles);
    // Signed out: the server refuses every file still waiting, one by one.
    ref.listen(authControllerProvider, (prev, next) {
      if (next is SignedOut && prev is SignedIn) {
        state.keys.toList().forEach(cancel);
      }
    });
    return {
      for (final e in _index.entries)
        e.key: DownloadState(
          DownloadStatus.done,
          item: ContentItem.fromStored(
            (e.value['item'] as Map).cast<String, dynamic>(),
          ),
        ),
    };
  }

  Directory get _dir => Directory('${ref.read(filesDirProvider).path}/files');
  File _part(String key) =>
      File('${_dir.path}/${key.replaceAll(':', '_')}.part');
  File _enc(String key) => File('${_dir.path}/${key.replaceAll(':', '_')}.enc');

  Future<FileVault> _vault() async {
    final store = ref.read(secureStoreProvider);
    var k = await store.read('file_key');
    if (k == null) {
      final r = Random.secure();
      k = base64Encode(List<int>.generate(32, (_) => r.nextInt(256)));
      await store.write('file_key', k);
    }
    return FileVault(base64Decode(k));
  }

  Future<void> _save() => ref
      .read(sharedPreferencesProvider)
      .setString(_indexKey, jsonEncode(_index));

  void _set(String key, DownloadState s) => state = {...state, key: s};

  bool isDone(String key) => state[key]?.status == DownloadStatus.done;

  /// True when this file is on the phone but the admin has since replaced it
  /// on the server (for example a corrected exam paper).
  bool isOutdated(ContentItem item) {
    final saved = _index[item.key]?['item'];
    if (saved is! Map) return false;
    final old = saved['sha256'] as String?;
    return old != null && item.sha256 != null && old != item.sha256;
  }

  /// Fetches the new version of an outdated file. The old copy stays and opens
  /// until the new one is complete, and stays if the update fails (offline).
  Future<void> update(ContentItem item) {
    final s = state[item.key]?.status;
    if (!isOutdated(item) ||
        s == DownloadStatus.downloading ||
        s == DownloadStatus.queued) {
      return Future.value();
    }
    return _enqueue(item);
  }

  /// What to show when no download runs: the saved copy if there is one.
  DownloadState _idle(String key) {
    final saved = _index[key]?['item'];
    return saved is Map
        ? DownloadState(
            DownloadStatus.done,
            item: ContentItem.fromStored(saved.cast<String, dynamic>()),
          )
        : const DownloadState(DownloadStatus.none);
  }

  /// Downloads one after another, so phones on slow data are not overloaded.
  Future<void> download(ContentItem item) {
    if (isDone(item.key) ||
        state[item.key]?.status == DownloadStatus.downloading) {
      return Future.value();
    }
    return _enqueue(item);
  }

  Future<void> _enqueue(ContentItem item) {
    _set(
      item.key,
      DownloadState(DownloadStatus.queued, total: item.size, item: item),
    );
    final run = _queue.then((_) => _download(item));
    _queue = run.catchError((_) {});
    return run;
  }

  Future<void> downloadAll(Iterable<ContentItem> items) =>
      Future.wait(items.map(download));

  Future<void> _download(ContentItem item) async {
    final key = item.key;
    if (state[key]?.status != DownloadStatus.queued) {
      return; // cancelled while waiting
    }
    final f = ref.read(featuresProvider);
    if (!f.downloads || !f.showsKind(item.kind)) {
      // Switched off by the admin while waiting in the queue: do not ask the server.
      _set(key, _idle(key));
      return;
    }
    final part = _part(key);
    final token = CancelToken();
    _cancel[key] = token;

    try {
      await _dir.create(recursive: true);
      var have = await part.exists() ? await part.length() : 0;
      if (item.size > 0 && have > item.size) {
        // Left from an older, bigger version of this file: start over.
        await part.delete();
        have = 0;
      }
      _set(
        key,
        DownloadState(
          DownloadStatus.downloading,
          received: have,
          total: item.size,
          item: item,
        ),
      );
      // The whole file arrived last time, but the app closed before saving it.
      // Asking for the bytes after the end would only get "416" from the server.
      if (item.size == 0 || have < item.size) {
        await _fetch(item, part, have, token);
      }

      if (item.sha256 != null) {
        final digest = await crypto.sha256.bind(part.openRead()).first;
        if (digest.toString() != item.sha256) {
          await part.delete();
          throw ApiException('checksum');
        }
      }

      await (await _vault()).encryptFile(part, _enc(key));
      await part.delete();
      _index[key] = {
        'item': item.toJson(),
        'bytes': await _enc(key).length(),
        'saved_at': DateTime.now().toIso8601String(),
      };
      await _save();
      ref.read(analyticsProvider).event('content_download', {
        'kind': item.kind.name,
        'item_id': '${item.id}',
      });
      _set(
        key,
        DownloadState(
          DownloadStatus.done,
          received: item.size,
          total: item.size,
          item: item,
        ),
      );
    } catch (e) {
      final err = toApiException(e);
      // Refused, not a network drop: do not keep a partial file.
      // A pause by the admin is not a refusal of this file, so keep it then.
      if (err.refused && err.code != 'feature_off' && await part.exists()) {
        await part.delete();
      }
      final cancelled = CancelToken.isCancel(
        e is DioException ? e : DioException(requestOptions: RequestOptions()),
      );
      if (cancelled || _index.containsKey(key)) {
        // Cancelled, or an update that failed: the saved copy (if any) still opens.
        _set(key, _idle(key));
      } else {
        _set(
          key,
          DownloadState(
            DownloadStatus.failed,
            error: _noSpace(e) ? 'no_space' : err.code,
            total: item.size,
            item: item,
          ),
        );
      }
    } finally {
      _cancel.remove(key);
    }
  }

  /// The phone's storage is full (ENOSPC).
  static bool _noSpace(Object e) =>
      e is FileSystemException && e.osError?.errorCode == 28;

  /// Asks the server for the file (the rest of it, when [have] bytes are kept)
  /// and appends what arrives to [part].
  Future<void> _fetch(
    ContentItem item,
    File part,
    int have,
    CancelToken token,
  ) async {
    final key = item.key;
    final res = await ref
        .read(dioProvider)
        .get<ResponseBody>(
          '/files/${item.kind.name}/${item.id}',
          options: Options(
            responseType: ResponseType.stream,
            headers: {if (have > 0) 'Range': 'bytes=$have-'},
            receiveTimeout: const Duration(minutes: 2),
            validateStatus: (_) => true,
          ),
          cancelToken: token,
        );
    final status = res.statusCode ?? 0;
    if (status >= 400) {
      // Read the small JSON error body, e.g. {"code": "premium_required"}.
      final body = await utf8.decodeStream(res.data!.stream);
      String code = 'http_$status';
      Object? j;
      try {
        j = jsonDecode(body);
        if (j is Map && j['code'] is String) code = j['code'] as String;
      } catch (_) {}
      if (status == 416) {
        await part.delete(); // our partial file is bad: start over next time
      }
      if (code == 'feature_off') {
        // This request skips the usual error path, so tell the switches directly.
        ref.read(featureOffEventsProvider).add(null);
      }
      throw ApiException(code, status, isRefusal(status, j));
    }
    if (res.statusCode == 200 && have > 0) {
      // Server ignored the range: start again.
      await part.writeAsBytes(const [], flush: true);
      have = 0;
    }
    // Each write is waited for: on a full phone the download stops at the first piece
    // that does not fit, instead of fetching the rest for nothing.
    final out = await part.open(mode: FileMode.append);
    var received = have;
    var lastTick = DateTime.now();
    try {
      await for (final chunk in res.data!.stream) {
        await out.writeFrom(chunk);
        received += chunk.length;
        final now = DateTime.now();
        if (now.difference(lastTick).inMilliseconds > 150) {
          lastTick = now;
          _set(
            key,
            DownloadState(
              DownloadStatus.downloading,
              received: received,
              total: item.size,
              item: item,
            ),
          );
        }
      }
    } finally {
      await out.close();
    }
  }

  void cancel(String key) {
    _cancel[key]?.cancel();
    if (state[key]?.status == DownloadStatus.queued) {
      _set(key, _idle(key));
    }
  }

  /// Removes files no download points to: leftovers from a crash, an unfinished
  /// encryption, or a partial download nobody resumed within a week.
  Future<void> _removeStrayFiles() async {
    try {
      final dir = _dir;
      if (!await dir.exists()) return;
      final keep = {
        for (final k in _index.keys) _enc(k).path,
        for (final e in state.entries)
          if (e.value.status == DownloadStatus.downloading ||
              e.value.status == DownloadStatus.queued)
            _part(e.key).path,
      };
      final weekAgo = DateTime.now().subtract(const Duration(days: 7));
      await for (final f in dir.list()) {
        if (f is! File || keep.contains(f.path)) continue;
        final p = f.path;
        final stale =
            p.endsWith('.tmp') ||
            p.endsWith('.enc') ||
            (p.endsWith('.part') && (await f.lastModified()).isBefore(weekAgo));
        if (stale) await f.delete();
      }
    } catch (_) {
      // Cleaning up is best effort.
    }
  }

  /// Decrypts into memory for the reader. Never writes the PDF back to disk.
  Future<Uint8List> openBytes(String key) async =>
      (await _vault()).decryptFile(_enc(key));

  Future<void> delete(String key) async {
    cancel(key);
    for (final f in [_enc(key), _part(key)]) {
      if (await f.exists()) await f.delete();
    }
    _index.remove(key);
    await _save();
    state = {...state}..remove(key);
  }

  List<DownloadedFile> downloaded() =>
      _index.entries
          .map(
            (e) => DownloadedFile(
              ContentItem.fromStored(
                (e.value['item'] as Map).cast<String, dynamic>(),
              ),
              (e.value['bytes'] as int?) ?? 0,
              DateTime.tryParse(e.value['saved_at'] as String? ?? '') ??
                  DateTime(2000),
            ),
          )
          .toList()
        ..sort((a, b) => b.savedAt.compareTo(a.savedAt));

  /// Size of the original PDFs (what the student downloaded).
  int totalBytes() => downloaded().fold(0, (sum, d) => sum + d.item.size);
}

final downloadManagerProvider =
    NotifierProvider<DownloadManager, Map<String, DownloadState>>(
      DownloadManager.new,
    );
