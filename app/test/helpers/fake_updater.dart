import 'dart:async';

import 'package:dugsisare/features/update/app_updater.dart';

/// Plays the part of Google Play.
class FakeUpdater implements AppUpdater {
  FakeUpdater([this.update = PlayUpdate.none]);
  PlayUpdate update;
  UpdateNowResult nowResult = UpdateNowResult.started;

  /// Completed by the test: true = downloaded, false = the student said no.
  var downloading = Completer<bool>();

  /// With [gate] on, the answer waits until [open].
  var gate = false;
  final _gate = Completer<void>();
  void open() => _gate.complete();

  var checks = 0;
  var asked = 0;
  var restarts = 0;
  var updatedNow = 0;

  @override
  Future<PlayUpdate> check() async {
    checks++;
    if (gate) await _gate.future;
    return update;
  }

  @override
  Future<bool> download() {
    asked++;
    return downloading.future;
  }

  @override
  void restart() => restarts++;

  @override
  Future<UpdateNowResult> updateNow() async {
    updatedNow++;
    return nowResult;
  }
}
