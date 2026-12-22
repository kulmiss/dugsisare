import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content/content_repository.dart';
import '../../core/content/models.dart';
import '../../core/files/download_manager.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_controller.dart';
import '../premium/premium_access.dart';

/// One rule for every file tap:
/// not signed in -> sign in; premium without Premium -> Premium screen;
/// not downloaded -> download (unless the admin paused downloads); downloaded -> open reader.
Future<void> openOrDownload(
  BuildContext context,
  WidgetRef ref,
  ContentItem item,
) async {
  HapticFeedback.selectionClick();
  if (ref.read(authControllerProvider) is! SignedIn) {
    context.push('/sign-in');
    return;
  }
  if (item.isPremium && !ref.read(premiumActiveProvider)) {
    context.push('/premium');
    return;
  }
  final dm = ref.read(downloadManagerProvider.notifier);
  final s = ref.read(downloadManagerProvider)[item.key];
  switch (s?.status) {
    case DownloadStatus.done:
      // The admin replaced this file (for example a corrected paper): open the
      // copy on the phone now and fetch the new one in the background.
      final f = ref.read(featuresProvider);
      if (dm.isOutdated(item) && f.downloads && f.showsKind(item.kind)) {
        unawaited(dm.update(item));
      }
      context.push('/reader', extra: item);
    case DownloadStatus.downloading || DownloadStatus.queued:
      dm.cancel(item.key);
    default:
      if (!ref.read(featuresProvider).downloads) {
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context).downloadsPaused),
            ),
          );
        return;
      }
      await dm.download(item);
      // The student may have left the page meanwhile; "ref" stops working then.
      if (!context.mounted) return;
      final after = ref.read(downloadManagerProvider)[item.key];
      if (after?.error == 'premium_required') {
        context.push('/premium');
      }
  }
}

/// Quizzes follow the same sign-in and Premium rules.
bool canStartQuiz(
  BuildContext context,
  WidgetRef ref, {
  required bool isPremium,
}) {
  if (ref.read(authControllerProvider) is! SignedIn) {
    context.push('/sign-in');
    return false;
  }
  if (isPremium && !ref.read(premiumActiveProvider)) {
    context.push('/premium');
    return false;
  }
  return true;
}
