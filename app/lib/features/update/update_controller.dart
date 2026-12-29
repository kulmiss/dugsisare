import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/external/external_actions.dart';
import '../../core/storage/prefs.dart';
import '../../core/widgets/format.dart';
import 'app_updater.dart';

/// True when a new version is downloaded and only waits for a restart.
class UpdateController extends Notifier<bool> {
  static const _askedCodeKey = 'update_asked_code';
  static const _askedAtKey = 'update_asked_at';

  /// A student who said no is asked again after this time, or for a newer version.
  static const askAgainAfter = Duration(days: 7);

  bool _checked = false;

  @override
  bool build() => false;

  /// Runs once each time the app opens. [mayAsk] is read just before Google's popup
  /// would show, so it never covers a quiz or a payment.
  Future<void> checkOnce({required bool Function() mayAsk}) async {
    if (_checked) return;
    _checked = true;
    final updater = ref.read(appUpdaterProvider);
    final u = await updater.check();
    if (!ref.mounted) return;
    if (u.downloaded) {
      state = true;
      return;
    }
    if (!u.canDownload || _askedLately(u.versionCode) || !mayAsk()) return;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setInt(_askedCodeKey, u.versionCode ?? 0);
    await prefs.setInt(
      _askedAtKey,
      ref.read(clockProvider)().millisecondsSinceEpoch,
    );
    final done = await updater.download();
    if (done && ref.mounted) state = true;
  }

  bool _askedLately(int? versionCode) {
    final prefs = ref.read(sharedPreferencesProvider);
    final at = prefs.getInt(_askedAtKey);
    if (at == null || prefs.getInt(_askedCodeKey) != (versionCode ?? 0)) {
      return false;
    }
    final since = ref
        .read(clockProvider)()
        .difference(DateTime.fromMillisecondsSinceEpoch(at));
    // Negative when the phone's clock was moved back: ask again.
    return !since.isNegative && since < askAgainAfter;
  }

  void restart() => ref.read(appUpdaterProvider).restart();

  /// For the "update required" screen: update inside the app when Google Play can,
  /// otherwise open the store page.
  Future<void> updateNow() async {
    final updater = ref.read(appUpdaterProvider);
    final external = ref.read(externalActionsProvider);
    final u = await updater.check();
    if (u.downloaded) {
      updater.restart();
      return;
    }
    if (u.canUpdateNow && await updater.updateNow() != UpdateNowResult.failed) {
      return;
    }
    await external.openUrl(playStoreUrl);
  }
}

final updateControllerProvider = NotifierProvider<UpdateController, bool>(
  UpdateController.new,
);
