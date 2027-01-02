import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/router.dart';
import '../../l10n/gen/app_localizations.dart';
import '../invite/invites.dart';
import '../premium/premium_access.dart';
import '../progress/progress_repository.dart';
import 'notification_history.dart';
import 'notification_settings.dart';
import 'push_service.dart';

/// Shows messages that arrive while the app is open and phone notifications are off.
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Where a tapped notification should go.
String? pushRoute(Map<String, dynamic> data) {
  int? id(String k) => int.tryParse('${data[k] ?? ''}');
  return switch (data['type']) {
    'daily_reminder' || 'streak' => '/progress',
    'badge' => '/badges',
    'invite' => '/invite',
    // A new exam quiz opens the page of its exam.
    _ when id('exam_id') != null && id('subject_id') != null =>
      '/subject/${id('subject_id')}/exam/${id('exam_id')}',
    _ when id('quiz_id') != null => '/quiz/${id('quiz_id')}',
    _ when id('subject_id') != null => '/subject/${id('subject_id')}',
    _ => null,
  };
}

void openPushRoute(GoRouter router, String route) {
  if (route == '/progress') {
    // Going to a tab closes every page above it. A quiz in progress asks first.
    final nav = router.routerDelegate.navigatorKey.currentState;
    Route<dynamic>? top;
    nav?.popUntil((r) {
      top = r;
      return true;
    });
    if (top?.popDisposition == RoutePopDisposition.doNotPop) {
      nav!.maybePop();
      return;
    }
    // The question is already open.
    if (top is DialogRoute &&
        router.state.matchedLocation.startsWith('/quiz/')) {
      return;
    }
    router.go(route);
  } else {
    router.push(route);
  }
}

/// Starts push for signed-in students and handles taps on notifications.
class PushBridge extends ConsumerStatefulWidget {
  const PushBridge({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<PushBridge> createState() => _PushBridgeState();
}

class _PushBridgeState extends ConsumerState<PushBridge> {
  final _subs = <StreamSubscription<PushMessage>>[];

  @override
  void initState() {
    super.initState();
    final push = ref.read(pushServiceProvider);
    // Builds the settings controller, which registers this phone when signed in.
    // Listened to, not read: without a listener it sleeps and misses a changed grade.
    ref.listenManual(notificationSettingsProvider, (_, _) {});
    push.start().then((ready) {
      if (!ready || !mounted) return;
      _subs.add(push.onOpened.listen(_open));
      _subs.add(push.onForeground.listen(_show));
    });
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _open(PushMessage m) {
    final route = pushRoute(m.data);
    if (route == null) return;
    openPushRoute(ref.read(routerProvider), route);
  }

  Future<void> _show(PushMessage m) async {
    ref.invalidate(notificationHistoryProvider);
    // A friend joined: the free days show at once.
    if (m.data['type'] == 'invite') {
      unawaited(ref.read(premiumControllerProvider.notifier).refresh());
      ref.invalidate(inviteStatusProvider);
    }
    if (m.data['type'] == 'streak' || m.data['type'] == 'daily_reminder') {
      ref.invalidate(progressProvider);
    }
    final text = [m.title, m.body].whereType<String>().join(' · ');
    if (text.isEmpty) return;
    if (await ref.read(pushServiceProvider).show(m) || !mounted) return;
    final messenger = rootMessengerKey.currentState;
    final ctx = rootMessengerKey.currentContext;
    if (messenger == null || ctx == null || !ctx.mounted) return;
    final route = pushRoute(m.data);
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        action: route == null
            ? null
            : SnackBarAction(
                label: AppLocalizations.of(ctx).openNotification,
                onPressed: () => _open(m),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
