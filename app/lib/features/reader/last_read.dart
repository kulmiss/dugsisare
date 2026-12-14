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
  @override
  LastRead? build() {
    final raw = ref.watch(sharedPreferencesProvider).getString('last_read');
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return LastRead(j['key'] as String, j['page'] as int);
  }

  int pageFor(String key) =>
      ref.read(sharedPreferencesProvider).getInt('page:$key') ?? 1;

  Future<void> save(String key, int page) async {
    final p = ref.read(sharedPreferencesProvider);
    await p.setInt('page:$key', page);
    await p.setString('last_read', jsonEncode({'key': key, 'page': page}));
    state = LastRead(key, page);
  }

  Future<void> forget(String key) async {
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
