import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  /// Downloads one after another, so phones on slow data are not overloaded.
  Future<void> download(ContentItem item) {
    if (isDone(item.key) ||
        state[item.key]?.status == DownloadStatus.downloading) {
      return Future.value();
    }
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
      _set(key, const DownloadState(DownloadStatus.none));
      return;
    }
    await _dir.create(recursive: true);
    final part = _part(key);
    var have = await part.exists() ? await part.length() : 0;
    final token = CancelToken();
    _cancel[key] = token;
    _set(
      key,
      DownloadState(
        DownloadStatus.downloading,
        received: have,
        total: item.size,
        item: item,
      ),
    );

    try {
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
        try {
          final j = jsonDecode(body);
          if (j is Map && j['code'] is String) code = j['code'] as String;
        } catch (_) {}
        if (status == 416) {
          await part.delete(); // our partial file is bad: start over next time
        }
        if (code == 'feature_off') {
          // This request skips the usual error path, so tell the switches directly.
          ref.read(featureOffEventsProvider).add(null);
        }
        throw ApiException(code, status);
      }
      if (res.statusCode == 200 && have > 0) {
        // Server ignored the range: start again.
        await part.writeAsBytes(const [], flush: true);
        have = 0;
      }
      final sink = part.openWrite(mode: FileMode.append);
      var received = have;
      var lastTick = DateTime.now();
      try {
        await for (final chunk in res.data!.stream) {
          sink.add(chunk);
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
        await sink.close();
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
      if (err.status != null &&
          err.status! >= 400 &&
          err.status! < 500 &&
          err.code != 'feature_off' &&
          await part.exists()) {
        await part.delete();
      }
      if (CancelToken.isCancel(
        e is DioException ? e : DioException(requestOptions: RequestOptions()),
      )) {
        _set(key, const DownloadState(DownloadStatus.none));
      } else {
        _set(
          key,
          DownloadState(
            DownloadStatus.failed,
            error: err.code,
            total: item.size,
            item: item,
          ),
        );
      }
    } finally {
      _cancel.remove(key);
    }
  }

  void cancel(String key) {
    _cancel[key]?.cancel();
    if (state[key]?.status == DownloadStatus.queued) {
      _set(key, const DownloadState(DownloadStatus.none));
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
