import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage/prefs.dart';

class LastRead {
  const LastRead(this.key, this.page);
  final String key;
  final int page;
}

/// Last opened file and the page per file. On this phone only.
class LastReadController extends Notifier<LastRead?> {
  Timer? _write;
  LastRead? _unsaved;

  @override
  LastRead? build() {
    ref.onDispose(() {
      _write?.cancel();
      _flush();
    });
    final raw = ref.watch(sharedPreferencesProvider).getString('last_read');
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return LastRead(j['key'] as String, j['page'] as int);
    } catch (_) {
      return null; // a damaged value must not stop the app from opening
    }
  }

  int pageFor(String key) {
    final u = _unsaved;
    if (u != null && u.key == key) return u.page;
    return ref.read(sharedPreferencesProvider).getInt('page:$key') ?? 1;
  }

  /// Turning pages fast writes to storage once, shortly after the last turn.
  Future<void> save(String key, int page) async {
    _unsaved = LastRead(key, page);
    _write?.cancel();
    _write = Timer(const Duration(milliseconds: 800), _flush);
  }

  /// Writes the last page now (the reader calls this when it closes).
  Future<void> _flush() async {
    final u = _unsaved;
    if (u == null) return;
    _unsaved = null;
    final p = ref.read(sharedPreferencesProvider);
    await p.setInt('page:${u.key}', u.page);
    await p.setString('last_read', jsonEncode({'key': u.key, 'page': u.page}));
    if (ref.mounted) state = u;
  }

  Future<void> flush() {
    _write?.cancel();
    return _flush();
  }

  Future<void> forget(String key) async {
    if (_unsaved?.key == key) _unsaved = null;
    final p = ref.read(sharedPreferencesProvider);
    await p.remove('page:$key');
    if (state?.key == key) {
      await p.remove('last_read');
      state = null;
    }
  }
}

final lastReadProvider = NotifierProvider<LastReadController, LastRead?>(
  LastReadController.new,
);
