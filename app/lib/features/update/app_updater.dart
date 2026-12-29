import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_update/in_app_update.dart';

/// What Google Play says about a newer version of the app.
class PlayUpdate {
  const PlayUpdate({
    this.versionCode,
    this.canDownload = false,
    this.canUpdateNow = false,
    this.downloaded = false,
  });

  /// No newer version, or the app was not installed from Google Play.
  static const none = PlayUpdate();

  final int? versionCode;

  /// Google Play can download it while the student keeps using the app.
  final bool canDownload;

  /// Google Play can show its full-screen update page.
  final bool canUpdateNow;

  /// Already on the phone, only the restart is missing.
  final bool downloaded;
}

enum UpdateNowResult { started, refused, failed }

/// Google Play's own update popups. Tests use a fake.
abstract class AppUpdater {
  Future<PlayUpdate> check();

  /// Shows Google's popup. True once the new version is downloaded,
  /// false when the student said no or the download failed.
  Future<bool> download();

  /// Installs the downloaded version. Google Play restarts the app.
  void restart();

  /// Shows Google's full-screen update page.
  Future<UpdateNowResult> updateNow();
}

class PlayAppUpdater implements AppUpdater {
  @override
  Future<PlayUpdate> check() async {
    try {
      final i = await InAppUpdate.checkForUpdate().timeout(
        const Duration(seconds: 10),
      );
      final available =
          i.updateAvailability == UpdateAvailability.updateAvailable;
      final started =
          i.updateAvailability ==
          UpdateAvailability.developerTriggeredUpdateInProgress;
      return PlayUpdate(
        versionCode: i.availableVersionCode,
        canDownload: available && i.flexibleUpdateAllowed,
        canUpdateNow: started || available && i.immediateUpdateAllowed,
        downloaded: i.installStatus == InstallStatus.downloaded,
      );
    } catch (_) {
      return PlayUpdate.none; // offline, or not installed from Google Play
    }
  }

  @override
  Future<bool> download() async {
    try {
      return await InAppUpdate.startFlexibleUpdate() == AppUpdateResult.success;
    } catch (_) {
      return false;
    }
  }

  // Not a Future: the plugin never answers this call, the app just restarts.
  @override
  void restart() => InAppUpdate.completeFlexibleUpdate().ignore();

  @override
  Future<UpdateNowResult> updateNow() async {
    try {
      return switch (await InAppUpdate.performImmediateUpdate()) {
        AppUpdateResult.success => UpdateNowResult.started,
        AppUpdateResult.userDeniedUpdate => UpdateNowResult.refused,
        AppUpdateResult.inAppUpdateFailed => UpdateNowResult.failed,
      };
    } catch (_) {
      return UpdateNowResult.failed;
    }
  }
}

final appUpdaterProvider = Provider<AppUpdater>((_) => PlayAppUpdater());
