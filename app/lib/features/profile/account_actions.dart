import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/files/download_manager.dart';
import '../../core/storage/prefs.dart';
import '../auth/auth_controller.dart';
import '../premium/premium_access.dart';

/// Deletes the account on the server, then everything of it on this phone.
/// Throws [ApiException] if the server could not delete it; then nothing changes.
Future<void> deleteAccount(WidgetRef ref) async {
  try {
    await ref.read(dioProvider).delete<void>('/account');
  } on DioException catch (e) {
    throw toApiException(e);
  }
  final dm = ref.read(downloadManagerProvider.notifier);
  // Also files still waiting or on their way.
  for (final key in ref.read(downloadManagerProvider).keys.toList()) {
    await dm.delete(key);
  }
  await ref.read(premiumControllerProvider.notifier).clear();
  final prefs = ref.read(sharedPreferencesProvider);
  for (final k in prefs.getKeys().toList()) {
    if (k == 'last_read' ||
        k == 'notification_settings' ||
        k.startsWith('notifications_seen:') ||
        k.startsWith('badges_seen:') ||
        k.startsWith('page:') ||
        k.startsWith('quiz_') ||
        k.startsWith('progress:') ||
        k.startsWith('saved_questions:') ||
        k.startsWith('pending_saved:') ||
        k.startsWith('pending_attempts:')) {
      await prefs.remove(k);
    }
  }
  await ref.read(authControllerProvider.notifier).forceSignedOut();
}
