import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Things that leave the app: links, the share sheet and the rating prompt.
/// Tests swap this for a fake that only records the calls.
abstract class ExternalActions {
  Future<bool> openUrl(Uri url);
  Future<void> share(String text);

  /// A picture with words beside it, for a Status or Story.
  Future<void> sharePicture(Uint8List bytes, String text);
  Future<void> requestReview();
}

class PluginExternalActions implements ExternalActions {
  @override
  Future<bool> openUrl(Uri url) async {
    try {
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> share(String text) async {
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {}
  }

  @override
  Future<void> sharePicture(Uint8List bytes, String text) async {
    try {
      final jpg = bytes.isNotEmpty && bytes.first == 0xFF;
      final name = 'dugsi-sare.${jpg ? 'jpg' : 'png'}';
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          files: [
            XFile.fromData(
              bytes,
              mimeType: jpg ? 'image/jpeg' : 'image/png',
              name: name,
            ),
          ],
          fileNameOverrides: [name],
        ),
      );
    } catch (_) {}
  }

  @override
  Future<void> requestReview() async {
    try {
      final r = InAppReview.instance;
      if (await r.isAvailable()) await r.requestReview();
    } catch (_) {}
  }
}

final externalActionsProvider = Provider<ExternalActions>(
  (_) => PluginExternalActions(),
);
