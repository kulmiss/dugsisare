import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// The last copy of every list from the server.
///
/// Small lists live in the preferences. A quiz is much bigger (55 questions with their
/// steps) and a student can keep dozens, so each has its own file: the preferences are
/// read in full every time the app starts.
class CacheStore {
  CacheStore(this._prefs, [this._dir]);
  final SharedPreferences _prefs;
  final Directory? _dir;

  File? _file(String path) {
    final dir = _dir;
    if (dir == null || !path.startsWith('/quizzes/')) return null;
    return File(
      '${dir.path}/quizzes/${path.substring(9).replaceAll('/', '_')}.json',
    );
  }

  String? read(String path) {
    final file = _file(path);
    if (file != null && file.existsSync()) {
      try {
        return file.readAsStringSync();
      } on FileSystemException {
        return null;
      }
    }
    // Also where app versions from before kept a quiz.
    return _prefs.getString('cache:$path');
  }

  bool has(String path) =>
      (_file(path)?.existsSync() ?? false) || _prefs.containsKey('cache:$path');

  Future<void> write(String path, String raw) async {
    final file = _file(path);
    if (file == null) {
      await _prefs.setString('cache:$path', raw);
      return;
    }
    try {
      file.parent.createSync(recursive: true);
      // Renamed at the end, so a full phone never leaves half a quiz.
      File('${file.path}.tmp')
        ..writeAsStringSync(raw)
        ..renameSync(file.path);
    } on FileSystemException {
      return; // The phone is full. The quiz still opens, only without a copy.
    }
    if (_prefs.containsKey('cache:$path')) await _prefs.remove('cache:$path');
  }

  Future<void> remove(String path) async {
    final file = _file(path);
    if (file != null && file.existsSync()) file.deleteSync();
    await _prefs.remove('cache:$path');
    await _prefs.remove('etag:$path');
  }

  String? etag(String path) => _prefs.getString('etag:$path');

  Future<void> setEtag(String path, String? tag) async {
    if (tag == null) {
      await _prefs.remove('etag:$path');
    } else if (tag != etag(path)) {
      await _prefs.setString('etag:$path', tag);
    }
  }
}
